// =============================================================================
// switch_seqs.sv  -  All sequence classes for the Ethernet switch testbench
// =============================================================================

// -----------------------------------------------------------------------------
// Base sequence
// -----------------------------------------------------------------------------
class switch_base_seq extends uvm_sequence #(switch_packet);
    `uvm_object_utils(switch_base_seq)

    int unsigned num_pkts = 10;

    function new(string name = "switch_base_seq");
        super.new(name);
    endfunction

    // Helper: create, randomize with inline constraints, start item
    task send_pkt(switch_packet pkt);
        start_item(pkt);
        if (!pkt.randomize()) begin
            `uvm_fatal("SEQ", "Randomization failed in send_pkt")
        end
        finish_item(pkt);
    endtask

endclass : switch_base_seq

// -----------------------------------------------------------------------------
// Valid unicast sequence (random DA, no errors)
// -----------------------------------------------------------------------------
class switch_valid_unicast_seq extends switch_base_seq;
    `uvm_object_utils(switch_valid_unicast_seq)

    function new(string name = "switch_valid_unicast_seq");
        super.new(name);
        num_pkts = 10;
    endfunction

    task body();
        switch_packet pkt;
        repeat (num_pkts) begin
            pkt = switch_packet::type_id::create("pkt");
            start_item(pkt);
            if (!pkt.randomize() with {
                da != 32'hFFFF_FFFF;
                bad_crc_en == 1'b0;
                force_runt == 1'b0;
                force_giant == 1'b0;
                payload.size() inside {[52:1506]};
            }) `uvm_fatal("SEQ", "Randomization failed in switch_valid_unicast_seq")
            finish_item(pkt);
        end
    endtask

endclass : switch_valid_unicast_seq

// -----------------------------------------------------------------------------
// Route-to-port-0 sequence (DA[31]=0, not broadcast)
// -----------------------------------------------------------------------------
class switch_to_port0_seq extends switch_base_seq;
    `uvm_object_utils(switch_to_port0_seq)

    function new(string name = "switch_to_port0_seq");
        super.new(name);
        num_pkts = 8;
    endfunction

    task body();
        switch_packet pkt;
        repeat (num_pkts) begin
            pkt = switch_packet::type_id::create("pkt");
            start_item(pkt);
            if (!pkt.randomize() with {
                da[31]     == 1'b0;
                da         != 32'hFFFF_FFFF;
                bad_crc_en == 1'b0;
                force_runt == 1'b0;
                force_giant == 1'b0;
                payload.size() inside {[52:1506]};
            }) `uvm_fatal("SEQ", "Randomization failed in switch_to_port0_seq")
            finish_item(pkt);
        end
    endtask

endclass : switch_to_port0_seq

// -----------------------------------------------------------------------------
// Route-to-port-1 sequence (DA[31]=1, not broadcast)
// -----------------------------------------------------------------------------
class switch_to_port1_seq extends switch_base_seq;
    `uvm_object_utils(switch_to_port1_seq)

    function new(string name = "switch_to_port1_seq");
        super.new(name);
        num_pkts = 8;
    endfunction

    task body();
        switch_packet pkt;
        repeat (num_pkts) begin
            pkt = switch_packet::type_id::create("pkt");
            start_item(pkt);
            if (!pkt.randomize() with {
                da[31]     == 1'b1;
                da         != 32'hFFFF_FFFF;
                bad_crc_en == 1'b0;
                force_runt == 1'b0;
                force_giant == 1'b0;
                payload.size() inside {[52:1506]};
            }) `uvm_fatal("SEQ", "Randomization failed in switch_to_port1_seq")
            finish_item(pkt);
        end
    endtask

endclass : switch_to_port1_seq

// -----------------------------------------------------------------------------
// Broadcast sequence (DA == 32'hFFFF_FFFF)
// -----------------------------------------------------------------------------
class switch_broadcast_seq extends switch_base_seq;
    `uvm_object_utils(switch_broadcast_seq)

    function new(string name = "switch_broadcast_seq");
        super.new(name);
        num_pkts = 5;
    endfunction

    task body();
        switch_packet pkt;
        repeat (num_pkts) begin
            pkt = switch_packet::type_id::create("pkt");
            start_item(pkt);
            if (!pkt.randomize() with {
                da          == 32'hFFFF_FFFF;
                bad_crc_en  == 1'b0;
                force_runt  == 1'b0;
                force_giant == 1'b0;
                payload.size() inside {[52:1506]};
            }) `uvm_fatal("SEQ", "Randomization failed in switch_broadcast_seq")
            finish_item(pkt);
        end
    endtask

endclass : switch_broadcast_seq

// -----------------------------------------------------------------------------
// Bad CRC sequence
// -----------------------------------------------------------------------------
class switch_bad_crc_seq extends switch_base_seq;
    `uvm_object_utils(switch_bad_crc_seq)

    function new(string name = "switch_bad_crc_seq");
        super.new(name);
        num_pkts = 5;
    endfunction

    task body();
        switch_packet pkt;
        repeat (num_pkts) begin
            pkt = switch_packet::type_id::create("pkt");
            start_item(pkt);
            if (!pkt.randomize() with {
                bad_crc_en  == 1'b1;
                force_runt  == 1'b0;
                force_giant == 1'b0;
                payload.size() inside {[52:1506]};
            }) `uvm_fatal("SEQ", "Randomization failed in switch_bad_crc_seq")
            finish_item(pkt);
        end
    endtask

endclass : switch_bad_crc_seq

// -----------------------------------------------------------------------------
// Runt packet sequence (total < 64 bytes)
// -----------------------------------------------------------------------------
class switch_runt_seq extends switch_base_seq;
    `uvm_object_utils(switch_runt_seq)

    function new(string name = "switch_runt_seq");
        super.new(name);
        num_pkts = 5;
    endfunction

    task body();
        switch_packet pkt;
        repeat (num_pkts) begin
            pkt = switch_packet::type_id::create("pkt");
            start_item(pkt);
            if (!pkt.randomize() with {
                force_runt  == 1'b1;
                force_giant == 1'b0;
                bad_crc_en  == 1'b0;
            }) `uvm_fatal("SEQ", "Randomization failed in switch_runt_seq")
            finish_item(pkt);
        end
    endtask

endclass : switch_runt_seq

// -----------------------------------------------------------------------------
// Giant packet sequence (total > 1518 bytes)
// -----------------------------------------------------------------------------
class switch_giant_seq extends switch_base_seq;
    `uvm_object_utils(switch_giant_seq)

    function new(string name = "switch_giant_seq");
        super.new(name);
        num_pkts = 5;
    endfunction

    task body();
        switch_packet pkt;
        repeat (num_pkts) begin
            pkt = switch_packet::type_id::create("pkt");
            start_item(pkt);
            if (!pkt.randomize() with {
                force_giant == 1'b1;
                force_runt  == 1'b0;
                bad_crc_en  == 1'b0;
            }) `uvm_fatal("SEQ", "Randomization failed in switch_giant_seq")
            finish_item(pkt);
        end
    endtask

endclass : switch_giant_seq

// -----------------------------------------------------------------------------
// Minimum size sequence (payload=52 → total=64 bytes)
// -----------------------------------------------------------------------------
class switch_min_size_seq extends switch_base_seq;
    `uvm_object_utils(switch_min_size_seq)

    function new(string name = "switch_min_size_seq");
        super.new(name);
        num_pkts = 5;
    endfunction

    task body();
        switch_packet pkt;
        repeat (num_pkts) begin
            pkt = switch_packet::type_id::create("pkt");
            start_item(pkt);
            if (!pkt.randomize() with {
                payload.size() == 52;
                bad_crc_en     == 1'b0;
                force_runt     == 1'b0;
                force_giant    == 1'b0;
                da             != 32'hFFFF_FFFF;
            }) `uvm_fatal("SEQ", "Randomization failed in switch_min_size_seq")
            finish_item(pkt);
        end
    endtask

endclass : switch_min_size_seq

// -----------------------------------------------------------------------------
// Maximum size sequence (payload=1506 → total=1518 bytes)
// -----------------------------------------------------------------------------
class switch_max_size_seq extends switch_base_seq;
    `uvm_object_utils(switch_max_size_seq)

    function new(string name = "switch_max_size_seq");
        super.new(name);
        num_pkts = 5;
    endfunction

    task body();
        switch_packet pkt;
        repeat (num_pkts) begin
            pkt = switch_packet::type_id::create("pkt");
            start_item(pkt);
            if (!pkt.randomize() with {
                payload.size() == 1506;
                bad_crc_en     == 1'b0;
                force_runt     == 1'b0;
                force_giant    == 1'b0;
                da             != 32'hFFFF_FFFF;
            }) `uvm_fatal("SEQ", "Randomization failed in switch_max_size_seq")
            finish_item(pkt);
        end
    endtask

endclass : switch_max_size_seq

// -----------------------------------------------------------------------------
// Back-to-back sequence (20 packets, no inter-packet gap)
// Driver reads inter_gap field from config_db; here we set IPG=0 via config_db
// -----------------------------------------------------------------------------
class switch_back_to_back_seq extends switch_base_seq;
    `uvm_object_utils(switch_back_to_back_seq)

    function new(string name = "switch_back_to_back_seq");
        super.new(name);
        num_pkts = 20;
    endfunction

    task body();
        switch_packet pkt;
        // Set inter-packet gap to 0 for driver
        uvm_config_db #(int)::set(null, "uvm_test_top.*", "inter_gap", 0);
        repeat (num_pkts) begin
            pkt = switch_packet::type_id::create("pkt");
            start_item(pkt);
            if (!pkt.randomize() with {
                bad_crc_en  == 1'b0;
                force_runt  == 1'b0;
                force_giant == 1'b0;
                payload.size() inside {[52:1506]};
            }) `uvm_fatal("SEQ", "Randomization failed in switch_back_to_back_seq")
            finish_item(pkt);
        end
        // Restore default gap
        uvm_config_db #(int)::set(null, "uvm_test_top.*", "inter_gap", 2);
    endtask

endclass : switch_back_to_back_seq

// -----------------------------------------------------------------------------
// Stress sequence (100 packets, mixed types)
// Distribution: valid(40%), bcast(10%), bad_crc(10%), runt(10%), giant(10%),
//               to_port0(10%), to_port1(10%)
// -----------------------------------------------------------------------------
class switch_stress_seq extends switch_base_seq;
    `uvm_object_utils(switch_stress_seq)

    function new(string name = "switch_stress_seq");
        super.new(name);
        num_pkts = 100;
    endfunction

    task body();
        switch_packet pkt;
        int pkt_type;
        repeat (num_pkts) begin
            pkt      = switch_packet::type_id::create("pkt");
            pkt_type = $urandom_range(0, 9);
            start_item(pkt);
            case (pkt_type)
                0, 1, 2, 3: begin // 40% valid unicast
                    if (!pkt.randomize() with {
                        da != 32'hFFFF_FFFF;
                        bad_crc_en  == 1'b0;
                        force_runt  == 1'b0;
                        force_giant == 1'b0;
                        payload.size() inside {[52:1506]};
                    }) `uvm_fatal("SEQ", "Stress rand fail: valid")
                end
                4: begin // 10% broadcast
                    if (!pkt.randomize() with {
                        da          == 32'hFFFF_FFFF;
                        bad_crc_en  == 1'b0;
                        force_runt  == 1'b0;
                        force_giant == 1'b0;
                        payload.size() inside {[52:1506]};
                    }) `uvm_fatal("SEQ", "Stress rand fail: bcast")
                end
                5: begin // 10% bad CRC
                    if (!pkt.randomize() with {
                        bad_crc_en  == 1'b1;
                        force_runt  == 1'b0;
                        force_giant == 1'b0;
                        payload.size() inside {[52:1506]};
                    }) `uvm_fatal("SEQ", "Stress rand fail: bad_crc")
                end
                6: begin // 10% runt
                    if (!pkt.randomize() with {
                        force_runt  == 1'b1;
                        force_giant == 1'b0;
                        bad_crc_en  == 1'b0;
                    }) `uvm_fatal("SEQ", "Stress rand fail: runt")
                end
                7: begin // 10% giant
                    if (!pkt.randomize() with {
                        force_giant == 1'b1;
                        force_runt  == 1'b0;
                        bad_crc_en  == 1'b0;
                    }) `uvm_fatal("SEQ", "Stress rand fail: giant")
                end
                8: begin // 10% port 0
                    if (!pkt.randomize() with {
                        da[31]      == 1'b0;
                        da          != 32'hFFFF_FFFF;
                        bad_crc_en  == 1'b0;
                        force_runt  == 1'b0;
                        force_giant == 1'b0;
                        payload.size() inside {[52:1506]};
                    }) `uvm_fatal("SEQ", "Stress rand fail: port0")
                end
                9: begin // 10% port 1
                    if (!pkt.randomize() with {
                        da[31]      == 1'b1;
                        da          != 32'hFFFF_FFFF;
                        bad_crc_en  == 1'b0;
                        force_runt  == 1'b0;
                        force_giant == 1'b0;
                        payload.size() inside {[52:1506]};
                    }) `uvm_fatal("SEQ", "Stress rand fail: port1")
                end
                default: begin
                    if (!pkt.randomize() with {
                        bad_crc_en  == 1'b0;
                        force_runt  == 1'b0;
                        force_giant == 1'b0;
                        payload.size() inside {[52:1506]};
                    }) `uvm_fatal("SEQ", "Stress rand fail: default")
                end
            endcase
            finish_item(pkt);
        end
    endtask

endclass : switch_stress_seq

// -----------------------------------------------------------------------------
// Regression sequence: runs all sub-sequences in order
// -----------------------------------------------------------------------------
class switch_regression_seq extends switch_base_seq;
    `uvm_object_utils(switch_regression_seq)

    function new(string name = "switch_regression_seq");
        super.new(name);
    endfunction

    task body();
        switch_valid_unicast_seq  unicast_seq;
        switch_to_port0_seq       p0_seq;
        switch_to_port1_seq       p1_seq;
        switch_broadcast_seq      bcast_seq;
        switch_bad_crc_seq        bad_crc_seq;
        switch_runt_seq           runt_seq;
        switch_giant_seq          giant_seq;
        switch_min_size_seq       min_seq;
        switch_max_size_seq       max_seq;
        switch_back_to_back_seq   b2b_seq;
        switch_stress_seq         stress_seq;

        unicast_seq  = switch_valid_unicast_seq::type_id::create("unicast_seq");
        p0_seq       = switch_to_port0_seq::type_id::create("p0_seq");
        p1_seq       = switch_to_port1_seq::type_id::create("p1_seq");
        bcast_seq    = switch_broadcast_seq::type_id::create("bcast_seq");
        bad_crc_seq  = switch_bad_crc_seq::type_id::create("bad_crc_seq");
        runt_seq     = switch_runt_seq::type_id::create("runt_seq");
        giant_seq    = switch_giant_seq::type_id::create("giant_seq");
        min_seq      = switch_min_size_seq::type_id::create("min_seq");
        max_seq      = switch_max_size_seq::type_id::create("max_seq");
        b2b_seq      = switch_back_to_back_seq::type_id::create("b2b_seq");
        stress_seq   = switch_stress_seq::type_id::create("stress_seq");

        `uvm_info("REGRESSION", "Starting regression: unicast", UVM_LOW)
        unicast_seq.start(m_sequencer);
        `uvm_info("REGRESSION", "Starting regression: to_port0", UVM_LOW)
        p0_seq.start(m_sequencer);
        `uvm_info("REGRESSION", "Starting regression: to_port1", UVM_LOW)
        p1_seq.start(m_sequencer);
        `uvm_info("REGRESSION", "Starting regression: broadcast", UVM_LOW)
        bcast_seq.start(m_sequencer);
        `uvm_info("REGRESSION", "Starting regression: bad_crc", UVM_LOW)
        bad_crc_seq.start(m_sequencer);
        `uvm_info("REGRESSION", "Starting regression: runt", UVM_LOW)
        runt_seq.start(m_sequencer);
        `uvm_info("REGRESSION", "Starting regression: giant", UVM_LOW)
        giant_seq.start(m_sequencer);
        `uvm_info("REGRESSION", "Starting regression: min_size", UVM_LOW)
        min_seq.start(m_sequencer);
        `uvm_info("REGRESSION", "Starting regression: max_size", UVM_LOW)
        max_seq.start(m_sequencer);
        `uvm_info("REGRESSION", "Starting regression: back_to_back", UVM_LOW)
        b2b_seq.start(m_sequencer);
        `uvm_info("REGRESSION", "Starting regression: stress", UVM_LOW)
        stress_seq.start(m_sequencer);
        `uvm_info("REGRESSION", "Regression sequence complete", UVM_LOW)
    endtask

endclass : switch_regression_seq
