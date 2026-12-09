`timescale 1ns / 1ps

// =============================================================================
// Module  : input_capture   (IMG-CAP)
// Spec    : docs/requirements/img_processing/input_capture.md
// Parent  : docs/requirements/img_processing/img_processing.md
//
// Purpose
//   Receives raw bytes from the camera's DVP bus (OV7670/OV5640 class),
//   pairs them up into RGB565 pixels, and presents them as a pixel stream
//   with start-of-frame / end-of-line flags. An RGB888 copy is also produced
//   for the Image Resizer.
//
// Status: FIRST-PASS SKELETON (bare minimum to start implementation)
//   Implemented here:
//     [REQ-1] Two camera bytes -> one RGB565 pixel (pclk = 2x pixel rate).
//     [REQ-2] Capture only starts at a frame boundary after cam_cfg_done.
//     [REQ-7] RGB565 out for the Frame Buffer, RGB888 out for the Resizer.
//     [RST]   Reset clears outputs and waits for the next start of frame.
//     x/y counters (needed for the flags, REQ-3, and the test pattern, REQ-9).
//
//   NOT implemented yet (see the TODO blocks at the bottom of this file):
//     [REQ-3] Discard frames that are not exactly WIDTH x HEIGHT.
//     [REQ-4] CDC pclk -> clk_sys through the Control Unit async FIFO.
//     [REQ-5] Never back-pressure the camera (true by construction now:
//             there is no ready/stall input at all).
//     [REQ-6] FIFO-full -> drop frame, flag it, count it, resume next frame.
//     [REQ-8] Frame ID and timestamp tagging.
//     [REQ-9] Colour-bar test-pattern generator.
//
//   Requirement numbering (REQ-n) is the order of the bullets in the
//   "Requirements" section of input_capture.md.
//
// Clock domain
//   Everything in this file currently runs on pclk (camera clock, ~24 MHz).
//   Once the async FIFO is added, the pixel outputs will move to clk_sys.
//
// Converted from input_capture.sv (SystemVerilog) to plain Verilog-2001:
//   logic -> wire/reg, "parameter int" -> plain parameter, and the trailing
//   comma after the last port in the .sv version (a syntax error) is removed.
// =============================================================================

module input_capture #(
    parameter WIDTH  = 640,   // expected active pixels per line  (REQ-3)
    parameter HEIGHT = 480    // expected active lines per frame  (REQ-3)
) (
    // ---------------- Camera DVP bus (pclk domain) ----------------
    input  wire        pclk,          // camera pixel clock, 2x pixel rate (REQ-1)
    input  wire        rst,           // active-high, synchronous to pclk for now (RST)
    input  wire        vsync,         // frame sync from camera; a pulse marks a new frame
    input  wire        href,          // high while a line's bytes are valid on d
    input  wire [7:0]  d,             // camera data byte

    // ---------------- From Camera Configuration ----------------
    input  wire        cam_cfg_done,  // camera registers written; safe to capture (REQ-2)

    // ---------------- Pixel output ----------------
    // pclk domain for now; will move behind the async FIFO into clk_sys (REQ-4).
    output reg         pix_valid,     // one-cycle strobe: pix_* below hold a new pixel
    output reg  [15:0] pix_rgb565,    // to Frame Buffer (REQ-7)
    output wire [23:0] pix_rgb888,    // to Image Resizer (REQ-7)
    output reg         pix_1st,       // first pixel of a frame (start-of-frame flag)
    output reg         pix_eol        // last pixel of a line (end-of-line flag)
);

    // -------------------------------------------------------------------------
    // Counter widths: ceil(log2(W)) + ceil(log2(H)) = 10 + 9 = 19 bits,
    // matching the "x, y counters" line of the resource budget.
    // -------------------------------------------------------------------------
    localparam XW = $clog2(WIDTH);
    localparam YW = $clog2(HEIGHT);

    // =========================================================================
    // 1. VSYNC / HREF edge detection
    // -------------------------------------------------------------------------
    // The camera signals are sampled on pclk. We keep last cycle's value so we
    // can detect edges:
    //   - vsync rising edge  -> a new frame is starting (frame boundary, REQ-2)
    //   - href falling edge  -> current line is over (resets byte pairing)
    // NOTE: OV7670 default VSYNC is active-high during vertical blanking. If the
    // camera is configured with inverted VSYNC, flip the edge used here.
    // =========================================================================
    reg vsync_q;
    reg href_q;

    wire frame_start = vsync & ~vsync_q;   // rising edge of vsync

    always @(posedge pclk) begin
        if (rst) begin
            vsync_q <= 1'b0;
            href_q  <= 1'b0;
        end else begin
            vsync_q <= vsync;
            href_q  <= href;
        end
    end

    // =========================================================================
    // 2. Capture enable ("armed") — REQ-2 and reset behaviour
    // -------------------------------------------------------------------------
    // Capture must not begin mid-frame. After reset, or before the camera is
    // configured, 'capturing' is 0. It only goes to 1 on a frame boundary
    // (vsync edge) while cam_cfg_done is high. This also satisfies:
    //   "After rst is released, the module shall wait for the next start of
    //    frame before capturing."
    //   "A reset during a frame shall drop that frame." (the partial frame is
    //    never output because capturing is held at 0 until the next vsync).
    // If cam_cfg_done drops (camera being reconfigured), stop capturing.
    // =========================================================================
    reg capturing;

    always @(posedge pclk) begin
        if (rst)
            capturing <= 1'b0;
        else if (!cam_cfg_done)
            capturing <= 1'b0;
        else if (frame_start)
            capturing <= 1'b1;
    end

    // =========================================================================
    // 3. Byte pairing / deserializer — REQ-1
    // -------------------------------------------------------------------------
    // In RGB565 mode the camera sends each pixel as two bytes while href is
    // high:
    //     byte 0 = { R[4:0], G[5:3] }
    //     byte 1 = { G[2:0], B[4:0] }
    // 'byte_phase' says which byte we are on. It is cleared whenever href is
    // low so every line starts on byte 0 and a glitch cannot leave us
    // permanently out of step.
    // 'hi_byte' stores byte 0 until byte 1 arrives.
    // =========================================================================
    reg       byte_phase;   // 0 = expecting first byte, 1 = expecting second
    reg [7:0] hi_byte;      // first byte of the current pixel

    always @(posedge pclk) begin
        if (rst || !href) begin
            byte_phase <= 1'b0;
        end else if (capturing) begin
            byte_phase <= ~byte_phase;
            if (!byte_phase)
                hi_byte <= d;                 // latch first byte
        end
    end

    // A full pixel is ready on the cycle the second byte is on the bus.
    wire pixel_done = capturing & href & byte_phase;

    // =========================================================================
    // 4. Pixel position counters (x, y)
    // -------------------------------------------------------------------------
    // x counts pixels within a line, y counts lines within a frame.
    // Used now for:   pix_1st (x==0,y==0) and pix_eol (x==WIDTH-1).
    // Will be used for: frame-size check (REQ-3) and test pattern (REQ-9).
    //   - x resets at the end of every line (href falling edge).
    //   - y increments at the end of every line, resets at frame start.
    // =========================================================================
    reg [XW-1:0] x_cnt;
    reg [YW-1:0] y_cnt;

    wire line_end = href_q & ~href;        // falling edge of href

    always @(posedge pclk) begin
        if (rst || frame_start) begin
            x_cnt <= {XW{1'b0}};
            y_cnt <= {YW{1'b0}};
        end else if (capturing) begin
            if (line_end) begin
                x_cnt <= {XW{1'b0}};
                y_cnt <= y_cnt + 1'b1;
            end else if (pixel_done) begin
                x_cnt <= x_cnt + 1'b1;
            end
        end
    end

    // =========================================================================
    // 5. Output pixel register — REQ-7 (RGB565 path) + flags
    // -------------------------------------------------------------------------
    // This is the "input pixel register" in the resource budget
    // (b + 2 = 16 pixel bits + SOF + EOL = 18 bits).
    // pix_valid is a one-cycle strobe per pixel (every second pclk during a
    // line). Reset forces the stream invalid, per the reset requirements.
    // Later, this register's contents become the FIFO write data (REQ-4).
    // =========================================================================
    always @(posedge pclk) begin
        if (rst) begin
            pix_valid  <= 1'b0;
            pix_rgb565 <= 16'd0;
            pix_1st    <= 1'b0;
            pix_eol    <= 1'b0;
        end else begin
            pix_valid <= pixel_done;
            if (pixel_done) begin
                pix_rgb565 <= {hi_byte, d};                         // {R5,G6,B5}
                pix_1st    <= (x_cnt == 0) && (y_cnt == 0);
                pix_eol    <= (x_cnt == WIDTH - 1);
            end
        end
    end

    // =========================================================================
    // 6. RGB565 -> RGB888 conversion — REQ-7 (Resizer path)
    // -------------------------------------------------------------------------
    // Each channel is widened to 8 bits by repeating its top bits into the new
    // low bits. This maps full-scale to full-scale (5'h1F -> 8'hFF, 0 -> 0),
    // which is better than zero-padding (5'h1F -> 8'hF8).
    //   R8 = {R5, R5[4:2]}   G8 = {G6, G6[5:4]}   B8 = {B5, B5[4:2]}
    // Pure wiring, no registers. The spec says this conversion should sit
    // AFTER the FIFO (so the FIFO stores 18 bits, not 26); it lives here only
    // until the FIFO is added, then it moves to the clk_sys side.
    // =========================================================================
    wire [4:0] r5 = pix_rgb565[15:11];
    wire [5:0] g6 = pix_rgb565[10:5];
    wire [4:0] b5 = pix_rgb565[4:0];

    assign pix_rgb888 = { r5, r5[4:2],     // R8
                          g6, g6[5:4],     // G8
                          b5, b5[4:2] };   // B8

    // =========================================================================
    // TODO — remaining requirements, in a suggested build order
    // -------------------------------------------------------------------------
    // [REQ-3] Frame size check:
    //   At frame end (next vsync edge), check y_cnt == HEIGHT and that every
    //   line had exactly WIDTH pixels (latch an error bit if x_cnt != WIDTH at
    //   any line_end). Bad frame -> mark dropped, same path as REQ-6.
    //
    // [REQ-4] Async FIFO (pclk -> clk_sys):
    //   Add clk_sys port. Instantiate the Control Unit's async FIFO,
    //   depth D = 1024, width 18 = {pix_1st, pix_eol, pix_rgb565}.
    //   wr_en = pix_valid. Move RGB888 conversion (section 6) to the read side.
    //
    // [REQ-5] No back-pressure:
    //   Do NOT connect FIFO full to anything that could stall the camera.
    //   Only use it for the drop logic below.
    //
    // [REQ-6] Overflow drop:
    //   If pix_valid && fifo_full: stop writing for the rest of the frame,
    //   assert a frame-drop flag on both output streams, increment an 8-bit
    //   dropped-frame counter, re-arm at the next frame_start.
    //
    // [REQ-8] Frame ID + timestamp:
    //   8-bit frame ID incremented each frame_start; timestamp from a free-
    //   running counter latched at frame_start (40 bits total per budget).
    //   Both cleared on rst.
    //
    // [REQ-9] Test pattern:
    //   Add a test_mode input. When set, replace {hi_byte, d} with colour bars
    //   chosen from x_cnt (e.g. 8 bars of WIDTH/8 pixels each).
    //
    // New ports needed: clk_sys, test_mode, frame-drop flag(s) for each
    // stream, frame_id, frame_ts, dropped_frame_cnt.
    // =========================================================================

endmodule
