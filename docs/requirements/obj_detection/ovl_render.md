# Overlay Renderer Requirements

## Input Pins
- clk_inf: inference clock, used for writing results. Comes from clock source.
- clk_pix: pixel clock of the video output (maximum 74.25 MHz). Comes from clock source.
- rst: active-high reset. Comes from control FSM.
- res_wr: result write enable. Comes from NMS unit.
- res_idx\[3:0]: result entry index, 4 bits wide (16 entries). Comes from NMS unit.
- res_data\[57:0]: result entry {valid, class, confidence, box}, 58 bits wide (1 + 7 + 8 + 42). Comes from NMS unit.
- res_commit: all results for this tensor have been written. Comes from NMS unit.
- cfg_wr: configuration write enable, HI for one clk_inf cycle per value. Comes from configuration loader.
- cfg_addr\[11:0]: configuration address, 12 bits wide (see the configuration map in [Model Compiler Requirements](model_compiler.md)). Comes from configuration loader.
- cfg_data\[15:0]: configuration value, 16 bits wide. Comes from configuration loader.
- cfg_done: HI once every setting has been loaded. Comes from configuration loader.
- vid_in_rgb\[23:0]: input pixel, 24 bits wide. Comes from video input.
- vid_in_hs: input horizontal sync. Comes from video input.
- vid_in_vs: input vertical sync. Comes from video input.
- vid_in_de: input data enable, HI during visible pixels. Comes from video input.

## Output Pins
- res_free: ready for new results. Connects to NMS unit.
- vid_out_rgb\[23:0]: output pixel, 24 bits wide. Connects to video output.
- vid_out_hs: output horizontal sync. Connects to video output.
- vid_out_vs: output vertical sync. Connects to video output.
- vid_out_de: output data enable. Connects to video output.

## Reset Behavior
- The rst shall be asynchronous from both clocks.
- When rst asserts, res_free shall be 1.
- When rst asserts, vid_out_rgb shall be 0.
- When rst asserts, vid_out_hs, vid_out_vs and vid_out_de shall be 0.
- When rst asserts, all stored results shall be cleared, so no boxes are drawn.

## Details
- The overlay renderer shall store two sets of results: one being drawn and one being written.
- New results shall only be shown starting at the next frame, so a frame never mixes old and new results.
- The overlay renderer shall draw a box outline around each detection, in a colour based on its class.
- The overlay renderer shall draw a label above each box showing the class name and confidence score.
- Character shapes shall be stored in a ROM in block RAM, since the font does not change between models.
- Class names shall be stored in a RAM in block RAM, written through the configuration interface on clk_inf and read on clk_pix.
- Configuration writes to addresses outside the class-name range shall be ignored.
- Configuration shall only be written before video output starts, so the class-name RAM is never written while it is being drawn.
- The overlay renderer shall draw directly on the incoming video, with no frame buffer.
- The overlay renderer shall use the incoming sync signals for timing, so it works with any video resolution.
- All video signals shall be delayed by a fixed 4 clk_pix cycles.
- Pixels outside the visible area (vid_in_de = 0) shall pass through unchanged.
- In classification mode, the single result covers the whole frame, so its label shall be drawn inside the top-left corner of the frame.