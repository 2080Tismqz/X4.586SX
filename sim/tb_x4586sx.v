`timescale 1ns/1ps

module tb_x4586sx;
    reg clk = 1'b0;
    reg rst_n = 1'b0;
    always #6.25 clk = ~clk; // 80 MHz

    wire [29:0] avm_address;
    wire [31:0] avm_writedata;
    wire [3:0]  avm_byteenable;
    wire [3:0]  avm_burstcount;
    wire        avm_write;
    wire        avm_read;
    reg         avm_readdatavalid = 1'b0;
    reg  [31:0] avm_readdata = 32'd0;

    wire        io_read_do;
    wire [15:0] io_read_address;
    wire [2:0]  io_read_length;
    reg  [31:0] io_read_data = 32'd0;
    reg         io_read_done = 1'b0;

    wire        io_write_do;
    wire [15:0] io_write_address;
    wire [2:0]  io_write_length;
    wire [31:0] io_write_data;
    reg         io_write_done = 1'b0;

    // 1 MiB flat RAM (256K x 32-bit) + 64 KiB ROM loaded at 0xF0000..0xFFFFF
    reg [31:0] ram [0:262143];
    reg [15:0] rom_words [0:32767];

    integer i;
    initial begin
        for (i = 0; i < 262144; i = i + 1) ram[i] = 32'd0;
        $readmemh("p5.hex", rom_words);
        for (i = 0; i < 16384; i = i + 1)
            ram[18'h3C000 + i] = { rom_words[2*i + 1], rom_words[2*i] };
    end

    // Simple Avalon-MM burst read / single write responder
    reg        rd_active = 1'b0;
    reg [29:0] rd_addr = 30'd0;
    reg [3:0]  rd_rem  = 4'd0;
    wire       avm_waitrequest = rd_active;

    wire [17:0] wr_idx = (avm_address[29:14] == 16'hFFFF) ? { 4'hF, avm_address[13:0] } : avm_address[17:0];
    wire [17:0] rd_idx = (rd_addr[29:14]     == 16'hFFFF) ? { 4'hF, rd_addr[13:0]     } : rd_addr[17:0];
    wire        wr_is_rom = (avm_address[29:14] == 16'h000F) || (avm_address[29:14] == 16'hFFFF);

    always @(posedge clk) begin
        if (!rst_n) begin
            rd_active         <= 1'b0;
            avm_readdatavalid <= 1'b0;
            avm_readdata      <= 32'd0;
        end else begin
            avm_readdatavalid <= 1'b0;
            if (rd_active) begin
                avm_readdatavalid <= 1'b1;
                avm_readdata      <= ram[rd_idx];
                if (rd_rem <= 4'd1) begin
                    rd_active <= 1'b0;
                end else begin
                    rd_addr <= rd_addr + 30'd1;
                    rd_rem  <= rd_rem - 4'd1;
                end
            end else if (avm_read) begin
                rd_active <= 1'b1;
                rd_addr   <= avm_address;
                rd_rem    <= (avm_burstcount == 4'd0) ? 4'd1 : avm_burstcount;
            end else if (avm_write && !wr_is_rom) begin
                if (avm_byteenable[0]) ram[wr_idx][ 7: 0] <= avm_writedata[ 7: 0];
                if (avm_byteenable[1]) ram[wr_idx][15: 8] <= avm_writedata[15: 8];
                if (avm_byteenable[2]) ram[wr_idx][23:16] <= avm_writedata[23:16];
                if (avm_byteenable[3]) ram[wr_idx][31:24] <= avm_writedata[31:24];
            end
        end
    end

    // Simple I/O responder: port 0x80 = POST/test status, port 0x3F8 = console char
    always @(posedge clk) begin
        if (!rst_n) begin
            io_read_done  <= 1'b0;
            io_write_done <= 1'b0;
            io_read_data  <= 32'd0;
        end else begin
            io_read_done  <= io_read_do && !io_read_done;
            io_write_done <= io_write_do && !io_write_done;
            if (io_read_do) io_read_data <= 32'hFFFFFFFF;
            if (io_write_do && !io_write_done) begin
                if (io_write_address == 16'h03F8) begin
                    $write("%c", io_write_data[7:0]);
                end else if (io_write_address == 16'h0080) begin
                    if (io_write_data[7:0] == 8'hAA) begin
                        $display("[PASS] X4.586SX P5 ISA + PSE + #UD/#GP/#PF self-test passed (POST=0xAA)");
                        $finish;
                    end else if (io_write_data[7:0] == 8'hEE) begin
                        $display("[FAIL] X4.586SX self-test reported failure (POST=0xEE)");
                        $fatal(1);
                    end
                end
            end
        end
    end

    x4586sx dut (
        .clk               (clk),
        .rst_n             (rst_n),
        .a20_enable        (1'b1),
        .cache_disable     (1'b0),
        .interrupt_do      (1'b0),
        .interrupt_vector  (8'd0),
        .interrupt_done    (),
        .avm_address       (avm_address),
        .avm_writedata     (avm_writedata),
        .avm_byteenable    (avm_byteenable),
        .avm_burstcount    (avm_burstcount),
        .avm_write         (avm_write),
        .avm_read          (avm_read),
        .avm_waitrequest   (avm_waitrequest),
        .avm_readdatavalid (avm_readdatavalid),
        .avm_readdata      (avm_readdata),
        .io_read_do        (io_read_do),
        .io_read_address   (io_read_address),
        .io_read_length    (io_read_length),
        .io_read_data      (io_read_data),
        .io_read_done      (io_read_done),
        .io_write_do       (io_write_do),
        .io_write_address  (io_write_address),
        .io_write_length   (io_write_length),
        .io_write_data     (io_write_data),
        .io_write_done     (io_write_done)
    );

    initial begin
        repeat (16) @(negedge clk);
        rst_n = 1'b1;
        repeat (200000) @(posedge clk);
        $display("[FAIL] Simulation timeout");
        $fatal(1);
    end
endmodule
