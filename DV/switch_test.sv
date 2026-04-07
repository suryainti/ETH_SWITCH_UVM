// =============================================================================
// switch_test.sv  -  All test classes for the Ethernet switch testbench
// =============================================================================

// -----------------------------------------------------------------------------
// Base test
// -----------------------------------------------------------------------------
class switch_base_test extends uvm_test;
    `uvm_component_utils(switch_base_test)

    switch_env        env;
    virtual switch_if vif;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = switch_env::type_id::create("env", this);
        if (!uvm_config_db #(virtual switch_if)::get(this, "", "vif", vif))
            `uvm_fatal("TEST", "Cannot get virtual interface 'vif' from config_db")
        // Propagate vif to all children under this test
        uvm_config_db #(virtual switch_if)::set(this, "*", "vif", vif);
    endfunction

    // Helper: run a sequence on a given sequencer and drain the DUT afterwards
    task run_seq_on(uvm_sequence_base seq, uvm_sequencer_base sqr);
        seq.start(sqr);
        // Allow time for DUT to process and output monitors to capture responses
        #5000;
    endtask

    // Default drain time in report phase
    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        `uvm_fatal("TEST", "switch_base_test::run_phase must be overridden")
        phase.drop_objection(this);
    endtask

endclass : switch_base_test

// -----------------------------------------------------------------------------
// Smoke test: valid unicast packets on both input ports
// -----------------------------------------------------------------------------
class switch_smoke_test extends switch_base_test;
    `uvm_component_utils(switch_smoke_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        switch_valid_unicast_seq seq0, seq1;
        phase.raise_objection(this);
        `uvm_info("TEST", "=== switch_smoke_test START ===", UVM_NONE)

        seq0 = switch_valid_unicast_seq::type_id::create("seq0");
        seq1 = switch_valid_unicast_seq::type_id::create("seq1");

        fork
            seq0.start(env.in_agent[0].sequencer);
            seq1.start(env.in_agent[1].sequencer);
        join

        #10000;
        `uvm_info("TEST", "=== switch_smoke_test END ===", UVM_NONE)
        phase.drop_objection(this);
    endtask

endclass : switch_smoke_test

// -----------------------------------------------------------------------------
// Port 0 routing test
// -----------------------------------------------------------------------------
class switch_port0_test extends switch_base_test;
    `uvm_component_utils(switch_port0_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        switch_to_port0_seq seq;
        phase.raise_objection(this);
        `uvm_info("TEST", "=== switch_port0_test START ===", UVM_NONE)
        seq = switch_to_port0_seq::type_id::create("seq");
        seq.start(env.in_agent[0].sequencer);
        #10000;
        `uvm_info("TEST", "=== switch_port0_test END ===", UVM_NONE)
        phase.drop_objection(this);
    endtask

endclass : switch_port0_test

// -----------------------------------------------------------------------------
// Port 1 routing test
// -----------------------------------------------------------------------------
class switch_port1_test extends switch_base_test;
    `uvm_component_utils(switch_port1_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        switch_to_port1_seq seq;
        phase.raise_objection(this);
        `uvm_info("TEST", "=== switch_port1_test START ===", UVM_NONE)
        seq = switch_to_port1_seq::type_id::create("seq");
        seq.start(env.in_agent[1].sequencer);
        #10000;
        `uvm_info("TEST", "=== switch_port1_test END ===", UVM_NONE)
        phase.drop_objection(this);
    endtask

endclass : switch_port1_test

// -----------------------------------------------------------------------------
// Broadcast test
// -----------------------------------------------------------------------------
class switch_broadcast_test extends switch_base_test;
    `uvm_component_utils(switch_broadcast_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        switch_broadcast_seq seq;
        phase.raise_objection(this);
        `uvm_info("TEST", "=== switch_broadcast_test START ===", UVM_NONE)
        seq = switch_broadcast_seq::type_id::create("seq");
        seq.start(env.in_agent[0].sequencer);
        #15000;
        `uvm_info("TEST", "=== switch_broadcast_test END ===", UVM_NONE)
        phase.drop_objection(this);
    endtask

endclass : switch_broadcast_test

// -----------------------------------------------------------------------------
// Bad CRC test
// -----------------------------------------------------------------------------
class switch_bad_crc_test extends switch_base_test;
    `uvm_component_utils(switch_bad_crc_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        switch_bad_crc_seq seq;
        phase.raise_objection(this);
        `uvm_info("TEST", "=== switch_bad_crc_test START ===", UVM_NONE)
        seq = switch_bad_crc_seq::type_id::create("seq");
        seq.start(env.in_agent[0].sequencer);
        #10000;
        `uvm_info("TEST", "=== switch_bad_crc_test END ===", UVM_NONE)
        phase.drop_objection(this);
    endtask

endclass : switch_bad_crc_test

// -----------------------------------------------------------------------------
// Runt packet test
// -----------------------------------------------------------------------------
class switch_runt_test extends switch_base_test;
    `uvm_component_utils(switch_runt_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        switch_runt_seq seq;
        phase.raise_objection(this);
        `uvm_info("TEST", "=== switch_runt_test START ===", UVM_NONE)
        seq = switch_runt_seq::type_id::create("seq");
        seq.start(env.in_agent[0].sequencer);
        #5000;
        `uvm_info("TEST", "=== switch_runt_test END ===", UVM_NONE)
        phase.drop_objection(this);
    endtask

endclass : switch_runt_test

// -----------------------------------------------------------------------------
// Giant packet test
// -----------------------------------------------------------------------------
class switch_giant_test extends switch_base_test;
    `uvm_component_utils(switch_giant_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        switch_giant_seq seq;
        phase.raise_objection(this);
        `uvm_info("TEST", "=== switch_giant_test START ===", UVM_NONE)
        seq = switch_giant_seq::type_id::create("seq");
        seq.start(env.in_agent[0].sequencer);
        #50000;
        `uvm_info("TEST", "=== switch_giant_test END ===", UVM_NONE)
        phase.drop_objection(this);
    endtask

endclass : switch_giant_test

// -----------------------------------------------------------------------------
// Minimum size packet test (total = 64 bytes)
// -----------------------------------------------------------------------------
class switch_min_size_test extends switch_base_test;
    `uvm_component_utils(switch_min_size_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        switch_min_size_seq seq;
        phase.raise_objection(this);
        `uvm_info("TEST", "=== switch_min_size_test START ===", UVM_NONE)
        seq = switch_min_size_seq::type_id::create("seq");
        seq.start(env.in_agent[0].sequencer);
        #5000;
        `uvm_info("TEST", "=== switch_min_size_test END ===", UVM_NONE)
        phase.drop_objection(this);
    endtask

endclass : switch_min_size_test

// -----------------------------------------------------------------------------
// Maximum size packet test (total = 1518 bytes)
// -----------------------------------------------------------------------------
class switch_max_size_test extends switch_base_test;
    `uvm_component_utils(switch_max_size_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        switch_max_size_seq seq;
        phase.raise_objection(this);
        `uvm_info("TEST", "=== switch_max_size_test START ===", UVM_NONE)
        seq = switch_max_size_seq::type_id::create("seq");
        seq.start(env.in_agent[0].sequencer);
        #100000;
        `uvm_info("TEST", "=== switch_max_size_test END ===", UVM_NONE)
        phase.drop_objection(this);
    endtask

endclass : switch_max_size_test

// -----------------------------------------------------------------------------
// Contention test: both input ports send to the same output port simultaneously
// -----------------------------------------------------------------------------
class switch_contention_test extends switch_base_test;
    `uvm_component_utils(switch_contention_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        switch_to_port0_seq seq0, seq1;
        phase.raise_objection(this);
        `uvm_info("TEST", "=== switch_contention_test START ===", UVM_NONE)

        seq0 = switch_to_port0_seq::type_id::create("seq0");
        seq1 = switch_to_port0_seq::type_id::create("seq1");

        // Both agents send to port 0 simultaneously – tests head-of-line blocking
        fork
            seq0.start(env.in_agent[0].sequencer);
            seq1.start(env.in_agent[1].sequencer);
        join

        #20000;
        `uvm_info("TEST", "=== switch_contention_test END ===", UVM_NONE)
        phase.drop_objection(this);
    endtask

endclass : switch_contention_test

// -----------------------------------------------------------------------------
// Stress test: mixed packet types on both agents
// -----------------------------------------------------------------------------
class switch_stress_test extends switch_base_test;
    `uvm_component_utils(switch_stress_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        switch_stress_seq seq0, seq1;
        phase.raise_objection(this);
        `uvm_info("TEST", "=== switch_stress_test START ===", UVM_NONE)

        seq0 = switch_stress_seq::type_id::create("seq0");
        seq1 = switch_stress_seq::type_id::create("seq1");

        fork
            seq0.start(env.in_agent[0].sequencer);
            seq1.start(env.in_agent[1].sequencer);
        join

        #200000;
        `uvm_info("TEST", "=== switch_stress_test END ===", UVM_NONE)
        phase.drop_objection(this);
    endtask

endclass : switch_stress_test

// -----------------------------------------------------------------------------
// Regression test: runs all sequences in order/parallel
// -----------------------------------------------------------------------------
class switch_regression_test extends switch_base_test;
    `uvm_component_utils(switch_regression_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        switch_valid_unicast_seq  unicast_seq0, unicast_seq1;
        switch_to_port0_seq       p0_seq;
        switch_to_port1_seq       p1_seq;
        switch_broadcast_seq      bcast_seq;
        switch_bad_crc_seq        bad_crc_seq;
        switch_runt_seq           runt_seq;
        switch_giant_seq          giant_seq;
        switch_min_size_seq       min_seq;
        switch_max_size_seq       max_seq;
        switch_back_to_back_seq   b2b_seq0, b2b_seq1;
        switch_stress_seq         stress_seq0, stress_seq1;
        switch_to_port0_seq       cont_seq0, cont_seq1;

        phase.raise_objection(this);
        `uvm_info("TEST", "=== switch_regression_test START ===", UVM_NONE)

        // 1. Smoke: unicast on both ports
        unicast_seq0 = switch_valid_unicast_seq::type_id::create("unicast_seq0");
        unicast_seq1 = switch_valid_unicast_seq::type_id::create("unicast_seq1");
        `uvm_info("TEST", "REGRESSION: unicast (both ports)", UVM_LOW)
        fork
            unicast_seq0.start(env.in_agent[0].sequencer);
            unicast_seq1.start(env.in_agent[1].sequencer);
        join
        #10000;

        // 2. Port 0 routing
        p0_seq = switch_to_port0_seq::type_id::create("p0_seq");
        `uvm_info("TEST", "REGRESSION: to_port0", UVM_LOW)
        p0_seq.start(env.in_agent[0].sequencer);
        #10000;

        // 3. Port 1 routing
        p1_seq = switch_to_port1_seq::type_id::create("p1_seq");
        `uvm_info("TEST", "REGRESSION: to_port1", UVM_LOW)
        p1_seq.start(env.in_agent[1].sequencer);
        #10000;

        // 4. Broadcast
        bcast_seq = switch_broadcast_seq::type_id::create("bcast_seq");
        `uvm_info("TEST", "REGRESSION: broadcast", UVM_LOW)
        bcast_seq.start(env.in_agent[0].sequencer);
        #15000;

        // 5. Bad CRC
        bad_crc_seq = switch_bad_crc_seq::type_id::create("bad_crc_seq");
        `uvm_info("TEST", "REGRESSION: bad_crc", UVM_LOW)
        bad_crc_seq.start(env.in_agent[0].sequencer);
        #10000;

        // 6. Runt
        runt_seq = switch_runt_seq::type_id::create("runt_seq");
        `uvm_info("TEST", "REGRESSION: runt", UVM_LOW)
        runt_seq.start(env.in_agent[0].sequencer);
        #5000;

        // 7. Giant
        giant_seq = switch_giant_seq::type_id::create("giant_seq");
        `uvm_info("TEST", "REGRESSION: giant", UVM_LOW)
        giant_seq.start(env.in_agent[0].sequencer);
        #50000;

        // 8. Min size
        min_seq = switch_min_size_seq::type_id::create("min_seq");
        `uvm_info("TEST", "REGRESSION: min_size", UVM_LOW)
        min_seq.start(env.in_agent[0].sequencer);
        #5000;

        // 9. Max size
        max_seq = switch_max_size_seq::type_id::create("max_seq");
        `uvm_info("TEST", "REGRESSION: max_size", UVM_LOW)
        max_seq.start(env.in_agent[0].sequencer);
        #100000;

        // 10. Back-to-back on both ports
        b2b_seq0 = switch_back_to_back_seq::type_id::create("b2b_seq0");
        b2b_seq1 = switch_back_to_back_seq::type_id::create("b2b_seq1");
        `uvm_info("TEST", "REGRESSION: back_to_back (both ports)", UVM_LOW)
        fork
            b2b_seq0.start(env.in_agent[0].sequencer);
            b2b_seq1.start(env.in_agent[1].sequencer);
        join
        #20000;

        // 11. Contention
        cont_seq0 = switch_to_port0_seq::type_id::create("cont_seq0");
        cont_seq1 = switch_to_port0_seq::type_id::create("cont_seq1");
        `uvm_info("TEST", "REGRESSION: contention", UVM_LOW)
        fork
            cont_seq0.start(env.in_agent[0].sequencer);
            cont_seq1.start(env.in_agent[1].sequencer);
        join
        #20000;

        // 12. Stress on both ports
        stress_seq0 = switch_stress_seq::type_id::create("stress_seq0");
        stress_seq1 = switch_stress_seq::type_id::create("stress_seq1");
        `uvm_info("TEST", "REGRESSION: stress (both ports)", UVM_LOW)
        fork
            stress_seq0.start(env.in_agent[0].sequencer);
            stress_seq1.start(env.in_agent[1].sequencer);
        join
        #200000;

        `uvm_info("TEST", "=== switch_regression_test END ===", UVM_NONE)
        phase.drop_objection(this);
    endtask

endclass : switch_regression_test
