// =============================================================================
// switch_scoreboard.sv  -  Self-checking scoreboard with integrated ref model
//
// Receives packets from both input monitors (write_in0/write_in1) and both
// output monitors (write_out0/write_out1).
// For each input packet, the expected_port() determines where it should appear.
// For each output packet, it is matched against the expected queue for that port.
// =============================================================================

class switch_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(switch_scoreboard)

    // Analysis imports (macros declared in package)
    uvm_analysis_imp_in0  #(switch_packet, switch_scoreboard) in0_export;
    uvm_analysis_imp_in1  #(switch_packet, switch_scoreboard) in1_export;
    uvm_analysis_imp_out0 #(switch_packet, switch_scoreboard) out0_export;
    uvm_analysis_imp_out1 #(switch_packet, switch_scoreboard) out1_export;

    // Expected packet queues indexed by output port
    switch_packet exp_q[2][$];

    // Statistics counters
    int total_in;
    int total_dropped;
    int total_broadcast;
    int passed;
    int failed;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        total_in       = 0;
        total_dropped  = 0;
        total_broadcast = 0;
        passed         = 0;
        failed         = 0;
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        in0_export  = new("in0_export",  this);
        in1_export  = new("in1_export",  this);
        out0_export = new("out0_export", this);
        out1_export = new("out1_export", this);
    endfunction

    // -------------------------------------------------------------------------
    // write_in0 / write_in1 : process input packets, compute expected routing
    // -------------------------------------------------------------------------
    function void write_in0(switch_packet item);
        process_input(item, 0);
    endfunction

    function void write_in1(switch_packet item);
        process_input(item, 1);
    endfunction

    function void process_input(switch_packet item, int port);
        switch_packet txn;
        switch_packet clone0, clone1;
        int           ep;

        // Clone immediately
        $cast(txn, item.clone());
        txn.src_port = port;
        total_in++;

        ep = txn.expected_port();

        case (ep)
            -2: begin
                // Drop: bad CRC or invalid size
                total_dropped++;
                `uvm_info("SB",
                    $sformatf("EXPECT DROP  [in%0d] %s", port, txn.convert2string()),
                    UVM_MEDIUM)
            end
            -1: begin
                // Broadcast: expect on both output ports
                total_broadcast++;
                $cast(clone0, txn.clone());
                $cast(clone1, txn.clone());
                exp_q[0].push_back(clone0);
                exp_q[1].push_back(clone1);
                `uvm_info("SB",
                    $sformatf("EXPECT BCAST [in%0d] → out0 + out1  %s",
                              port, txn.convert2string()),
                    UVM_MEDIUM)
            end
            0, 1: begin
                exp_q[ep].push_back(txn);
                `uvm_info("SB",
                    $sformatf("EXPECT ROUTE [in%0d] → out%0d  %s",
                              port, ep, txn.convert2string()),
                    UVM_MEDIUM)
            end
            default: begin
                `uvm_error("SB",
                    $sformatf("Unknown expected_port value %0d for pkt: %s",
                              ep, txn.convert2string()))
            end
        endcase
    endfunction

    // -------------------------------------------------------------------------
    // write_out0 / write_out1 : check received output packets
    // -------------------------------------------------------------------------
    function void write_out0(switch_packet item);
        check_output(item, 0);
    endfunction

    function void write_out1(switch_packet item);
        check_output(item, 1);
    endfunction

    function void check_output(switch_packet item, int port);
        switch_packet rxn;
        switch_packet exp;

        // Clone immediately
        $cast(rxn, item.clone());

        if (exp_q[port].size() == 0) begin
            failed++;
            `uvm_error("SB",
                $sformatf("UNEXPECTED PKT on out%0d  (no expected packet): %s",
                          port, rxn.convert2string()))
            return;
        end

        exp = exp_q[port].pop_front();

        // Compare SA, DA, payload, CRC
        if (compare_packets(exp, rxn)) begin
            passed++;
            `uvm_info("SB",
                $sformatf("PASS  out%0d  SA=0x%08h DA=0x%08h size=%0d",
                          port, rxn.sa, rxn.da, rxn.total_size()),
                UVM_MEDIUM)
        end else begin
            failed++;
            `uvm_error("SB",
                $sformatf("FAIL  out%0d\n  EXP: %s\n  GOT: %s",
                          port, exp.convert2string(), rxn.convert2string()))
        end
    endfunction

    // -------------------------------------------------------------------------
    // compare_packets: field-by-field comparison
    // -------------------------------------------------------------------------
    function bit compare_packets(switch_packet exp, switch_packet got);
        if (exp.sa !== got.sa) begin
            `uvm_error("SB", $sformatf("SA mismatch: exp=0x%08h got=0x%08h", exp.sa, got.sa))
            return 0;
        end
        if (exp.da !== got.da) begin
            `uvm_error("SB", $sformatf("DA mismatch: exp=0x%08h got=0x%08h", exp.da, got.da))
            return 0;
        end
        if (exp.payload.size() !== got.payload.size()) begin
            `uvm_error("SB", $sformatf("Payload size mismatch: exp=%0d got=%0d",
                exp.payload.size(), got.payload.size()))
            return 0;
        end
        foreach (exp.payload[i]) begin
            if (exp.payload[i] !== got.payload[i]) begin
                `uvm_error("SB", $sformatf("Payload byte[%0d] mismatch: exp=0x%02h got=0x%02h",
                    i, exp.payload[i], got.payload[i]))
                return 0;
            end
        end
        if (exp.crc !== got.crc) begin
            `uvm_error("SB", $sformatf("CRC mismatch: exp=0x%08h got=0x%08h", exp.crc, got.crc))
            return 0;
        end
        return 1;
    endfunction

    // -------------------------------------------------------------------------
    // report_phase: print summary; flag leftover expected packets as FAILs
    // -------------------------------------------------------------------------
    function void report_phase(uvm_phase phase);
        int leftover;
        super.report_phase(phase);

        leftover = 0;
        foreach (exp_q[p]) begin
            if (exp_q[p].size() > 0) begin
                `uvm_error("SB",
                    $sformatf("LEFTOVER: %0d undelivered expected packet(s) on out%0d",
                              exp_q[p].size(), p))
                foreach (exp_q[p][i]) begin
                    `uvm_error("SB",
                        $sformatf("  Undelivered[%0d]: %s", i, exp_q[p][i].convert2string()))
                end
                leftover += exp_q[p].size();
                failed   += exp_q[p].size();
            end
        end

        `uvm_info("SB", $sformatf(
            "\n========== SCOREBOARD SUMMARY ==========\n" ,
            "  Total packets in     : %0d\n" , total_in      ,
            "  Expected drops       : %0d\n" , total_dropped ,
            "  Expected broadcasts  : %0d\n" , total_broadcast,
            "  Checks PASSED        : %0d\n" , passed        ,
            "  Checks FAILED        : %0d\n" , failed        ,
            "  Leftover expected    : %0d\n" , leftover      ,
            "========================================="),
            UVM_NONE)

        if (failed > 0)
            `uvm_error("SB", $sformatf("TESTBENCH FAIL: %0d error(s)", failed))
        else
            `uvm_info("SB", "TESTBENCH PASS: all checks passed", UVM_NONE)
    endfunction

endclass : switch_scoreboard
