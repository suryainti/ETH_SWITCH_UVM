// =============================================================================
// switch_if.sv  -  Single interface wrapping all DUT ports + clocking blocks + SVA
// =============================================================================
`timescale 1ns/1ps

interface switch_if (input logic clk, rst_n);

    // -------------------------------------------------------------------------
    // Port signals
    // -------------------------------------------------------------------------
    logic [7:0] in0_data;
    logic       in0_valid, in0_sof, in0_eof;
    logic       in0_ready;

    logic [7:0] in1_data;
    logic       in1_valid, in1_sof, in1_eof;
    logic       in1_ready;

    logic [7:0] out0_data;
    logic       out0_valid, out0_sof, out0_eof;
    logic       out0_ready;

    logic [7:0] out1_data;
    logic       out1_valid, out1_sof, out1_eof;
    logic       out1_ready;

    // -------------------------------------------------------------------------
    // Input driver clocking block
    // Outputs: what the driver drives (in0/in1 data+ctrl, out ready)
    // Inputs : in0/in1 ready (from DUT)
    // -------------------------------------------------------------------------
    clocking in_drv_cb @(posedge clk);
        // Input port 0 driven signals
        output #1 in0_data;
        output #1 in0_valid;
        output #1 in0_sof;
        output #1 in0_eof;
        input       in0_ready;
        // Input port 1 driven signals
        output #1 in1_data;
        output #1 in1_valid;
        output #1 in1_sof;
        output #1 in1_eof;
        input       in1_ready;
        // Output port ready (driven by TB / driver)
        output #1 out0_ready;
        output #1 out1_ready;
    endclocking

    // -------------------------------------------------------------------------
    // Input monitor clocking block (all inputs sampled)
    // -------------------------------------------------------------------------
    clocking in_mon_cb @(posedge clk);
        input in0_data, in0_valid, in0_sof, in0_eof, in0_ready;
        input in1_data, in1_valid, in1_sof, in1_eof, in1_ready;
    endclocking

    // -------------------------------------------------------------------------
    // Output monitor clocking block
    // -------------------------------------------------------------------------
    clocking out_mon_cb @(posedge clk);
        input out0_data, out0_valid, out0_sof, out0_eof, out0_ready;
        input out1_data, out1_valid, out1_sof, out1_eof, out1_ready;
    endclocking

    // =========================================================================
    // SVA Assertions
    // =========================================================================

    // 1. in0_sof must be accompanied by in0_valid
    property p_in0_sof_valid;
        @(posedge clk) disable iff (!rst_n)
        in0_sof |-> in0_valid;
    endproperty
    a_in0_sof_valid: assert property (p_in0_sof_valid)
        else $error("SVA FAIL: in0_sof asserted without in0_valid");

    // 2. in1_sof must be accompanied by in1_valid
    property p_in1_sof_valid;
        @(posedge clk) disable iff (!rst_n)
        in1_sof |-> in1_valid;
    endproperty
    a_in1_sof_valid: assert property (p_in1_sof_valid)
        else $error("SVA FAIL: in1_sof asserted without in1_valid");

    // 3. in0_eof must be accompanied by in0_valid
    property p_in0_eof_valid;
        @(posedge clk) disable iff (!rst_n)
        in0_eof |-> in0_valid;
    endproperty
    a_in0_eof_valid: assert property (p_in0_eof_valid)
        else $error("SVA FAIL: in0_eof asserted without in0_valid");

    // 4. in1_eof must be accompanied by in1_valid
    property p_in1_eof_valid;
        @(posedge clk) disable iff (!rst_n)
        in1_eof |-> in1_valid;
    endproperty
    a_in1_eof_valid: assert property (p_in1_eof_valid)
        else $error("SVA FAIL: in1_eof asserted without in1_valid");

    // 5. Output data must not be X/Z when out0_valid=1
    property p_out0_data_valid;
        @(posedge clk) disable iff (!rst_n)
        out0_valid |-> !$isunknown(out0_data);
    endproperty
    a_out0_data_valid: assert property (p_out0_data_valid)
        else $error("SVA FAIL: out0_data is X/Z when out0_valid=1");

    // 6. Output data must not be X/Z when out1_valid=1
    property p_out1_data_valid;
        @(posedge clk) disable iff (!rst_n)
        out1_valid |-> !$isunknown(out1_data);
    endproperty
    a_out1_data_valid: assert property (p_out1_data_valid)
        else $error("SVA FAIL: out1_data is X/Z when out1_valid=1");

    // 7. out0_sof and out0_eof must not both be high simultaneously
    //    (minimum packet size is 64 bytes, so single-byte packets cannot occur)
    property p_out0_sof_eof_exclusive;
        @(posedge clk) disable iff (!rst_n)
        !(out0_sof && out0_eof);
    endproperty
    a_out0_sof_eof_exclusive: assert property (p_out0_sof_eof_exclusive)
        else $error("SVA FAIL: out0_sof and out0_eof both asserted (impossible for min 64-byte packet)");

    // 8. out1_sof and out1_eof must not both be high simultaneously
    property p_out1_sof_eof_exclusive;
        @(posedge clk) disable iff (!rst_n)
        !(out1_sof && out1_eof);
    endproperty
    a_out1_sof_eof_exclusive: assert property (p_out1_sof_eof_exclusive)
        else $error("SVA FAIL: out1_sof and out1_eof both asserted (impossible for min 64-byte packet)");

    // 9. in0_valid must not be X/Z after reset is de-asserted
    property p_in0_valid_not_x;
        @(posedge clk) disable iff (!rst_n)
        !$isunknown(in0_valid);
    endproperty
    a_in0_valid_not_x: assert property (p_in0_valid_not_x)
        else $error("SVA FAIL: in0_valid is X/Z after reset");

    // 10. in1_valid must not be X/Z after reset
    property p_in1_valid_not_x;
        @(posedge clk) disable iff (!rst_n)
        !$isunknown(in1_valid);
    endproperty
    a_in1_valid_not_x: assert property (p_in1_valid_not_x)
        else $error("SVA FAIL: in1_valid is X/Z after reset");

    // 11. out0_sof must be accompanied by out0_valid
    property p_out0_sof_valid;
        @(posedge clk) disable iff (!rst_n)
        out0_sof |-> out0_valid;
    endproperty
    a_out0_sof_valid: assert property (p_out0_sof_valid)
        else $error("SVA FAIL: out0_sof without out0_valid");

    // 12. out1_sof must be accompanied by out1_valid
    property p_out1_sof_valid;
        @(posedge clk) disable iff (!rst_n)
        out1_sof |-> out1_valid;
    endproperty
    a_out1_sof_valid: assert property (p_out1_sof_valid)
        else $error("SVA FAIL: out1_sof without out1_valid");

    // 13. out0_eof must be accompanied by out0_valid
    property p_out0_eof_valid;
        @(posedge clk) disable iff (!rst_n)
        out0_eof |-> out0_valid;
    endproperty
    a_out0_eof_valid: assert property (p_out0_eof_valid)
        else $error("SVA FAIL: out0_eof without out0_valid");

    // 14. out1_eof must be accompanied by out1_valid
    property p_out1_eof_valid;
        @(posedge clk) disable iff (!rst_n)
        out1_eof |-> out1_valid;
    endproperty
    a_out1_eof_valid: assert property (p_out1_eof_valid)
        else $error("SVA FAIL: out1_eof without out1_valid");

    // 15. No starvation: if out0_valid asserted, out0_ready must follow within 32 cycles
    property p_out0_ready_follows;
        @(posedge clk) disable iff (!rst_n)
        out0_valid |-> ##[0:32] out0_ready;
    endproperty
    a_out0_ready_follows: assert property (p_out0_ready_follows)
        else $warning("SVA WARN: out0_ready not asserted within 32 cycles of out0_valid");

    // 16. No starvation: if out1_valid asserted, out1_ready must follow within 32 cycles
    property p_out1_ready_follows;
        @(posedge clk) disable iff (!rst_n)
        out1_valid |-> ##[0:32] out1_ready;
    endproperty
    a_out1_ready_follows: assert property (p_out1_ready_follows)
        else $warning("SVA WARN: out1_ready not asserted within 32 cycles of out1_valid");

endinterface : switch_if
