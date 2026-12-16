// SPDX-License-Identifier: Apache-2.0
// X4.586SX - Integer-only i486/P5-class soft CPU wrapper (no x87 FPU)
// Derived from ao486 (c) 2014 Aleksander Osman (BSD-2-Clause). Licensed under Apache-2.0.
module x4586sx (
    input               clk,
    input               rst_n,

    input               a20_enable,
    input               cache_disable,

    input               interrupt_do,
    input       [7:0]   interrupt_vector,
    output              interrupt_done,

    // 32-bit Avalon-MM memory bus (word address [29:0] -> byte addr {avm_address, 2'b00})
    output      [29:0]  avm_address,
    output      [31:0]  avm_writedata,
    output      [3:0]   avm_byteenable,
    output      [3:0]   avm_burstcount,
    output              avm_write,
    output              avm_read,
    input               avm_waitrequest,
    input               avm_readdatavalid,
    input       [31:0]  avm_readdata,

    // I/O bus
    output              io_read_do,
    output      [15:0]  io_read_address,
    output      [2:0]   io_read_length,
    input       [31:0]  io_read_data,
    input               io_read_done,

    output              io_write_do,
    output      [15:0]  io_write_address,
    output      [2:0]   io_write_length,
    output      [31:0]  io_write_data,
    input               io_write_done
);

    ao486 u_core (
        .clk               (clk),
        .rst_n             (rst_n),
        .a20_enable        (a20_enable),
        .cache_disable     (cache_disable),

        .interrupt_do      (interrupt_do),
        .interrupt_vector  (interrupt_vector),
        .interrupt_done    (interrupt_done),

        .avm_address       (avm_address),
        .avm_writedata     (avm_writedata),
        .avm_byteenable    (avm_byteenable),
        .avm_burstcount    (avm_burstcount),
        .avm_write         (avm_write),
        .avm_read          (avm_read),
        .avm_waitrequest   (avm_waitrequest),
        .avm_readdatavalid (avm_readdatavalid),
        .avm_readdata      (avm_readdata),

        // Unused DMA snoop port
        .dma_address       (24'd0),
        .dma_16bit         (1'b0),
        .dma_write         (1'b0),
        .dma_writedata     (16'd0),
        .dma_read          (1'b0),
        .dma_readdata      (),
        .dma_readdatavalid (),
        .dma_waitrequest   (),

        .io_read_do        (io_read_do),
        .io_read_address   (io_read_address),
        .io_read_length    (io_read_length),
        .io_read_data      (io_read_data),
        .io_read_done      (io_read_done),

        .io_write_do       (io_write_do),
        .io_write_address  (io_write_address),
        .io_write_length   (io_write_length),
        .io_write_data     (io_write_data),
        .io_write_done     (io_write_done),

        // SX build: no hardware x87 FPU attached
        .fpu_slot_free     (1'b0),
        .fpu_status        (16'd0),
        .fpu_busy          (1'b0),
        .fpu_mem_active    (1'b0),
        .fpu_cmd_valid     (),
        .fpu_opcode        (),
        .fpu_modrm         (),
        .fpu_ea            (),
        .fpu_has_mem       ()
    );

endmodule
