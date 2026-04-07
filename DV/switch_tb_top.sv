// =============================================================================
// switch_tb_top.sv  -  Top-level testbench module for the Ethernet switch
// =============================================================================
`timescale 1ns/1ps

module switch_tb_top;

    import uvm_pkg::*;
    `include "uvm_macros.svh"
    import switch_pkg::*;

    // -------------------------------------------------------------------------
    // Clock and reset
    // -------------------------------------------------------------------------
    logic clk;
    logic rst_n;

    // -------------------------------------------------------------------------
    // Interface instantiation
    // -------------------------------------------------------------------------
    switch_if sif (
        .clk   (clk),
        .rst_n (rst_n)
    );

    // -------------------------------------------------------------------------
    // DUT instantiation
    // -------------------------------------------------------------------------
    eth_switch dut (
        .clk        (clk),
        .rst_n      (rst_n),
        // Input port 0
        .in0_data   (sif.in0_data),
        .in0_valid  (sif.in0_valid),
        .in0_sof    (sif.in0_sof),
        .in0_eof    (sif.in0_eof),
        .in0_ready  (sif.in0_ready),
        // Input port 1
        .in1_data   (sif.in1_data),
        .in1_valid  (sif.in1_valid),
        .in1_sof    (sif.in1_sof),
        .in1_eof    (sif.in1_eof),
        .in1_ready  (sif.in1_ready),
        // Output port 0
        .out0_data  (sif.out0_data),
        .out0_valid (sif.out0_valid),
        .out0_sof   (sif.out0_sof),
        .out0_eof   (sif.out0_eof),
        .out0_ready (sif.out0_ready),
        // Output port 1
        .out1_data  (sif.out1_data),
        .out1_valid (sif.out1_valid),
        .out1_sof   (sif.out1_sof),
        .out1_eof   (sif.out1_eof),
        .out1_ready (sif.out1_ready)
    );

    // -------------------------------------------------------------------------
    // Clock generation: 10 ns period (100 MHz)
    // -------------------------------------------------------------------------
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // -------------------------------------------------------------------------
    // Reset generation: active-low, asserted for 8 negative clock edges
    // -------------------------------------------------------------------------
    initial begin
        rst_n = 1'b0;
        repeat (8) @(negedge clk);
        rst_n = 1'b1;
        `uvm_info("TB_TOP", "Reset de-asserted", UVM_NONE)
    end

    // -------------------------------------------------------------------------
    // Default output ready = 1 (no backpressure from TB side)
    // The output monitor can override this if needed.
    // -------------------------------------------------------------------------
    initial begin
        sif.out0_ready = 1'b1;
        sif.out1_ready = 1'b1;
    end

    // -------------------------------------------------------------------------
    // UVM configuration and test start
    // -------------------------------------------------------------------------
    initial begin
        // Make the interface available to all UVM components
        uvm_config_db #(virtual switch_if)::set(
            null,
            "uvm_test_top.*",
            "vif",
            sif
        );

        // Default inter-packet gap (can be overridden by sequences)
        uvm_config_db #(int)::set(null, "uvm_test_top.*", "inter_gap", 2);

        // Start the test (test name passed via +UVM_TESTNAME on command line)
        run_test();
    end

    // -------------------------------------------------------------------------
    // Timeout watchdog: abort simulation if it runs too long
    // -------------------------------------------------------------------------
    initial begin
        #50_000_000; // 50 ms timeout
        `uvm_fatal("TB_TOP", "SIMULATION TIMEOUT: testbench watchdog triggered")
    end

endmodule : switch_tb_top
