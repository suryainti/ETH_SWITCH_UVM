// =============================================================================
// switch_ref_model.sv  -  Standalone reference model component
//
// This component mirrors the DUT switching logic and can be used as a
// standalone prediction engine. For this testbench the reference model
// logic is integrated into the scoreboard (switch_scoreboard.sv).
// This file provides the reference model as a separate, reusable component
// that can be connected in parallel with the scoreboard if desired.
// =============================================================================

class switch_ref_model extends uvm_component;
    `uvm_component_utils(switch_ref_model)

    // Analysis imports: receive packets from both input monitors
    uvm_analysis_imp_in0 #(switch_packet, switch_ref_model) in0_export;
    uvm_analysis_imp_in1 #(switch_packet, switch_ref_model) in1_export;

    // Analysis ports: emit predicted packets to scoreboard or checker
    uvm_analysis_port #(switch_packet) exp_port0;  // predicted packets for out0
    uvm_analysis_port #(switch_packet) exp_port1;  // predicted packets for out1
    uvm_analysis_port #(switch_packet) drop_port;  // dropped packets (for logging)

    // Statistics
    int total_in;
    int total_dropped;
    int total_broadcast;
    int total_unicast;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        total_in        = 0;
        total_dropped   = 0;
        total_broadcast = 0;
        total_unicast   = 0;
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        in0_export = new("in0_export", this);
        in1_export = new("in1_export", this);
        exp_port0  = new("exp_port0",  this);
        exp_port1  = new("exp_port1",  this);
        drop_port  = new("drop_port",  this);
    endfunction

    // -------------------------------------------------------------------------
    // write_in0 / write_in1: receive from input monitors
    // -------------------------------------------------------------------------
    function void write_in0(switch_packet item);
        predict(item, 0);
    endfunction

    function void write_in1(switch_packet item);
        predict(item, 1);
    endfunction

    // -------------------------------------------------------------------------
    // predict: apply switching rules and emit expected packets
    // -------------------------------------------------------------------------
    function void predict(switch_packet item, int src);
        switch_packet txn;
        switch_packet clone0, clone1;
        int           ep;

        $cast(txn, item.clone());
        txn.src_port = src;
        total_in++;

        ep = txn.expected_port();

        case (ep)
            -2: begin
                total_dropped++;
                drop_port.write(txn);
                `uvm_info("REFMODEL",
                    $sformatf("DROP [in%0d] %s", src, txn.convert2string()),
                    UVM_HIGH)
            end
            -1: begin
                total_broadcast++;
                $cast(clone0, txn.clone());
                $cast(clone1, txn.clone());
                exp_port0.write(clone0);
                exp_port1.write(clone1);
                `uvm_info("REFMODEL",
                    $sformatf("BCAST [in%0d] → out0 + out1  %s", src, txn.convert2string()),
                    UVM_HIGH)
            end
            0: begin
                total_unicast++;
                exp_port0.write(txn);
                `uvm_info("REFMODEL",
                    $sformatf("ROUTE [in%0d] → out0  %s", src, txn.convert2string()),
                    UVM_HIGH)
            end
            1: begin
                total_unicast++;
                exp_port1.write(txn);
                `uvm_info("REFMODEL",
                    $sformatf("ROUTE [in%0d] → out1  %s", src, txn.convert2string()),
                    UVM_HIGH)
            end
            default: begin
                `uvm_error("REFMODEL",
                    $sformatf("Unknown expected_port %0d for: %s", ep, txn.convert2string()))
            end
        endcase
    endfunction

    // -------------------------------------------------------------------------
    // report_phase
    // -------------------------------------------------------------------------
    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("REFMODEL", $sformatf(
            "\n===== REF MODEL SUMMARY =====\n"                ,
            "  Total input packets : %0d\n" , total_in        ,
            "  Unicast routed      : %0d\n" , total_unicast   ,
            "  Broadcast           : %0d\n" , total_broadcast ,
            "  Dropped             : %0d\n" , total_dropped   ,
            "============================="),
            UVM_NONE)
    endfunction

endclass : switch_ref_model
