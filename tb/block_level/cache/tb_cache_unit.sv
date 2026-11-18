`timescale 1ns / 1ps
`default_nettype none

module tb_cache_unit #(
    parameter integer ITERATION_COUNT = 100,
    parameter integer REGISTER_WIDTH = 64,
    parameter integer REGISTER_COUNT = 64,
    parameter integer PORT_COUNT = 2
);
    // need to `include AFTER parameter declarations
    `include "cache_unit_driver.sv"

    localparam time TIMEOUT = 300000;
    localparam CLK_PERIOD = 10;
    localparam MAX_ERRORS = 10;

    int error_count = 0;

    logic clk = 1'b0;
    logic rst = 1'b0;
    logic [PORT_COUNT-1:0] dut_wr_en = 0;
    logic [PORT_COUNT-1:0] dut_rd_en = 0;
    
    logic [PORT_COUNT-1:0] [REGISTER_COUNT-1:0] dut_addr = '0;
    logic [PORT_COUNT-1:0] [REGISTER_WIDTH-1:0] dut_data_in = '0;
    wire [PORT_COUNT-1:0] [REGISTER_WIDTH-1:0] dut_data_out;

    logic [REGISTER_WIDTH-1:0] reference_mem [0:REGISTER_COUNT-1];
    cache_unit_driver cache_drv;

// File dump settings
`ifdef WAVE_DUMP
    initial begin
        $dumpfile("tb_cache_unit.vcd");
        $dumpvars(0, tb_cache_unit);
    end
`endif // WAVE_DUMP

    // End after timeout to prevent hangs
    initial begin
        #TIMEOUT;
        $fatal(1, "Cache test timed out");
    end

    // End if error count reached
    initial begin
        forever begin
            #1;
            if (error_count >= MAX_ERRORS) begin
                $fatal(1, "Max error count reached!");
            end
        end
    end

    // Clock logic
    always #(CLK_PERIOD / 2) begin
        clk = ~clk;
    end

    // Scenario
    initial begin
        if (ITERATION_COUNT <= 0) begin
            $fatal(1, "ITERATION_COUNT must be > 0");
        end
        if (REGISTER_WIDTH <= 0 || REGISTER_COUNT <= 0 || PORT_COUNT <= 0) begin
            $fatal(1, "REGISTER_WIDTH, REGISTER_COUNT, and PORT_COUNT must be > 0");
        end

        cache_drv = new();

        // Initialize reference cache
        for (int i = 0; i < REGISTER_COUNT; i++) begin
            reference_mem[i] = 0;
        end

        // Reset DUT cache
        rst = 1'b1;
        #10;
        rst = 1'b0;
        #1;

        // Check DUT cache all 0
        for (int i = 0; i < REGISTER_COUNT; i++) begin
            assert(dut.mem[i] == 0)
            else begin
                error_count = error_count + 1;
                $error("addr=%0b: expected %0b, got %0b", i, 1'b0, dut.mem[i]);
            end
        end

        repeat (ITERATION_COUNT) begin
            // Randomly reset memory
            if ($urandom_range(0, 20) == 0) begin
                $display("Resetting memory at time %0tns!", $time);
                rst = 1'b1;
                #5;
                rst = 1'b0;
                #1;

                for (int i = 0; i < REGISTER_COUNT; i++) begin
                    reference_mem[i] = 0;
                    assert(dut.mem[i] == 0)
                    else begin
                        error_count = error_count + 1;
                        $error("addr=%0b: expected %0b, got %0b", i, 1'b0, dut.mem[i]);
                    end
                end
            end

            // Choose random address + contents to WRITE to cache
            repeat(100) begin
                // Change values on negedge to guarantee dut values available at posedge
                wait(clk == 0);
                cache_drv.drive_values();
                dut_wr_en = cache_drv.wr_en;
                dut_rd_en = cache_drv.rd_en;
                dut_addr = cache_drv.addr;
                dut_data_in = cache_drv.data;

                for (int p = 0; p < PORT_COUNT; p++) begin
                    if (dut_wr_en[p] == 1 && dut_rd_en[p] == 0) begin
                        reference_mem[dut_addr[p]] = dut_data_in[p];
                    end
                end
                wait(clk == 1);
                #0.1;
                for (int p = 0; p < PORT_COUNT; p++) begin
                    if (dut_rd_en[p] == 1) begin
                        assert(reference_mem[dut_addr[p]] == dut_data_out[p])
                        else begin
                            error_count = error_count + 1;
                            $error("addr=%0h: expected %0h, got %0h", dut_addr[p], reference_mem[dut_addr[p]], dut_data_out[p]);
                        end
                    end
                    else if (dut_wr_en[p] == 1) begin
                        assert(reference_mem[dut_addr[p]] == dut.mem[dut_addr[p]])
                        else begin
                            error_count = error_count + 1;
                            $error("addr=%0h: expected %0h, got %0h", dut_addr[p], reference_mem[dut_addr[p]], dut.mem[dut_addr[p]]);
                        end
                    end
                end
            end
        end
        $finish(2);
    end

    // DUT instantiation
    cache_unit #(
        .REGISTER_WIDTH(REGISTER_WIDTH),
        .REGISTER_COUNT(REGISTER_COUNT),
        .PORT_COUNT(PORT_COUNT)
    ) dut (
        .clk(clk),
        .rst(rst),
        .wr_en(dut_wr_en),
        .rd_en(dut_rd_en),
        .addr(dut_addr),
        .data_in(dut_data_in),
        .data_out(dut_data_out)
    );
endmodule
`default_nettype wire
