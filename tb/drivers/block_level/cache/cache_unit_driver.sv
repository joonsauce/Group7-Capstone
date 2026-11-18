class cache_unit_driver;
    bit [1:0] wr_en;
    bit [1:0] rd_en;
    bit [2*$clog2(REGISTER_COUNT)-1:0] addr;
    bit [2*REGISTER_WIDTH-1:0] data;

    function void drive_values();
        bit [1:0] next_wr_en;
        bit [1:0] next_rd_en;
        bit [1:0] [$clog2(REGISTER_COUNT)-1:0] next_addr;
        bit [1:0] [REGISTER_WIDTH-1:0] next_data;

        for (int i = 0; i < 2; i++) begin
            next_addr[i] = $urandom_range(0, REGISTER_COUNT - 1);
            // Support up to 64-bit randomization
            next_data[i] = {$urandom_range(0, 32'hFFFFFFFF), $urandom_range(0, 32'hFFFFFFFF)};

            // if both wr_en & rd_en high, expected result is a READ
            next_wr_en[i] = $urandom_range(0, 1);
            next_rd_en[i] = $urandom_range(0, 1);
        end

        // if any two addr match, ensure BOTH wr_en should be 0 and set rd_en to 1
        for (int i = 0; i < 2; i++) begin
            for (int j = i + 1; j < 2; j++) begin
                if (next_addr[i] == next_addr[j]) begin
                    next_wr_en[i] = 0;
                    next_wr_en[j] = 0;
                    next_rd_en[i] = 1;
                    next_rd_en[j] = 1;
                end
            end
        end

        this.addr = next_addr;
        this.data = next_data;
        this.wr_en = next_wr_en;
        this.rd_en = next_rd_en;
    endfunction
endclass
