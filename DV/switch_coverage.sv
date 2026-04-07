// =============================================================================
// switch_coverage.sv  -  Functional coverage collector
// Receives packets from both input monitors via separate analysis exports
// =============================================================================

class switch_coverage extends uvm_component;
    `uvm_component_utils(switch_coverage)

    // Two analysis imports (macros declared in package)
    uvm_analysis_imp_cov_in0 #(switch_packet, switch_coverage) in0_export;
    uvm_analysis_imp_cov_in1 #(switch_packet, switch_coverage) in1_export;

    // Current packet under sampling
    switch_packet pkt;
    int           src_port_obs;

    // -------------------------------------------------------------------------
    // Covergroup
    // -------------------------------------------------------------------------
    covergroup switch_cg;
        // Which input port originated the packet
        cp_src_port: coverpoint src_port_obs {
            bins p0 = {0};
            bins p1 = {1};
        }

        // Expected destination routing
        cp_exp_port: coverpoint pkt.expected_port() {
            bins port0     = {0};
            bins port1     = {1};
            bins broadcast = {-1};
            bins dropped   = {-2};
        }

        // Packet total size buckets
        cp_pkt_size: coverpoint (4 + 4 + pkt.payload.size() + 4) {
            bins runt     = {[1:63]};
            bins min_size = {64};
            bins small    = {[65:255]};
            bins medium   = {[256:1023]};
            bins large    = {[1024:1517]};
            bins max_size = {1518};
            bins giant    = {[1519:2000]};
        }

        // CRC error injection
        cp_bad_crc: coverpoint pkt.bad_crc_en {
            bins good = {0};
            bins bad  = {1};
        }

        // DA MSB (routing bit)
        cp_da_msb: coverpoint pkt.da[31] {
            bins zero = {0};
            bins one  = {1};
        }

        // Broadcast packet
        cp_bcast: coverpoint (pkt.da == 32'hFFFF_FFFF) {
            bins no  = {0};
            bins yes = {1};
        }

        // Runt flag
        cp_runt: coverpoint pkt.force_runt {
            bins normal = {0};
            bins runt   = {1};
        }

        // Giant flag
        cp_giant: coverpoint pkt.force_giant {
            bins normal = {0};
            bins giant  = {1};
        }

        // Cross: source port x expected destination port (contention)
        cx_src_dst: cross cp_src_port, cp_exp_port;

        // Cross: source port x packet size
        cx_src_size: cross cp_src_port, cp_pkt_size;

        // Cross: bad CRC x packet size
        cx_crc_size: cross cp_bad_crc, cp_pkt_size;

        // Cross: source port x broadcast
        cx_src_bcast: cross cp_src_port, cp_bcast;

        // Cross: da MSB x src port
        cx_da_src: cross cp_da_msb, cp_src_port;
    endgroup : switch_cg

    // -------------------------------------------------------------------------
    // Constructor
    // -------------------------------------------------------------------------
    function new(string name, uvm_component parent);
        super.new(name, parent);
        switch_cg = new();
    endfunction

    // -------------------------------------------------------------------------
    // build_phase
    // -------------------------------------------------------------------------
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        in0_export = new("in0_export", this);
        in1_export = new("in1_export", this);
    endfunction

    // -------------------------------------------------------------------------
    // write functions
    // -------------------------------------------------------------------------
    function void write_cov_in0(switch_packet t);
        switch_packet txn;
        $cast(txn, t.clone());
        src_port_obs = 0;
        pkt          = txn;
        switch_cg.sample();
        `uvm_info("COV", $sformatf("Sampled in0: exp_port=%0d size=%0d",
            pkt.expected_port(), pkt.total_size()), UVM_DEBUG)
    endfunction

    function void write_cov_in1(switch_packet t);
        switch_packet txn;
        $cast(txn, t.clone());
        src_port_obs = 1;
        pkt          = txn;
        switch_cg.sample();
        `uvm_info("COV", $sformatf("Sampled in1: exp_port=%0d size=%0d",
            pkt.expected_port(), pkt.total_size()), UVM_DEBUG)
    endfunction

    // -------------------------------------------------------------------------
    // report_phase: print coverage summary
    // -------------------------------------------------------------------------
    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("COV",
            $sformatf("switch_cg coverage = %.2f%%", switch_cg.get_coverage()),
            UVM_NONE)
    endfunction

endclass : switch_coverage
