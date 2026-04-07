// =============================================================================
// switch_input_monitor.sv  -  Monitors one input port, reconstructs packets
// =============================================================================

class switch_input_monitor extends uvm_monitor;
    `uvm_component_utils(switch_input_monitor)

    virtual switch_if                         vif;
    int                                       port_id;
    uvm_analysis_port #(switch_packet)        analysis_port;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        port_id = 0;
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        analysis_port = new("analysis_port", this);
        if (!uvm_config_db #(virtual switch_if)::get(this, "", "vif", vif))
            `uvm_fatal("INMON", "Cannot get virtual interface 'vif' from config_db")
        if (!uvm_config_db #(int)::get(this, "", "port_id", port_id))
            `uvm_fatal("INMON", "Cannot get 'port_id' from config_db")
    endfunction

    task run_phase(uvm_phase phase);
        // Wait for reset
        @(posedge vif.clk);
        while (!vif.rst_n) @(posedge vif.clk);

        forever begin
            capture_packet();
        end
    endtask

    // -------------------------------------------------------------------------
    // capture_packet: wait for sof, collect bytes until eof, reconstruct packet
    // -------------------------------------------------------------------------
    task capture_packet();
        byte unsigned stream[$];
        byte unsigned b;
        bit           sof_seen, eof_seen;
        bit           mon_valid, mon_sof, mon_eof, mon_ready;
        byte unsigned mon_data;

        stream.delete();
        sof_seen = 0;
        eof_seen = 0;

        // Wait for SOF on the correct port
        while (1) begin
            @(vif.in_mon_cb);
            sample_port(mon_data, mon_valid, mon_sof, mon_eof, mon_ready);
            if (mon_valid && mon_sof && mon_ready) begin
                stream.push_back(mon_data);
                sof_seen = 1;
                if (mon_eof) begin eof_seen = 1; break; end
                break;
            end
        end

        if (!sof_seen) return;

        // Collect remaining bytes until eof
        while (!eof_seen) begin
            @(vif.in_mon_cb);
            sample_port(mon_data, mon_valid, mon_sof, mon_eof, mon_ready);
            if (mon_valid && mon_ready) begin
                stream.push_back(mon_data);
                if (mon_eof) eof_seen = 1;
            end
        end

        // Reconstruct and publish packet
        publish_packet(stream);
    endtask

    // -------------------------------------------------------------------------
    // sample_port: read the signals for the configured port
    // -------------------------------------------------------------------------
    function void sample_port(
        output byte unsigned data,
        output bit           valid,
        output bit           sof,
        output bit           eof,
        output bit           ready
    );
        if (port_id == 0) begin
            data  = vif.in_mon_cb.in0_data;
            valid = vif.in_mon_cb.in0_valid;
            sof   = vif.in_mon_cb.in0_sof;
            eof   = vif.in_mon_cb.in0_eof;
            ready = vif.in_mon_cb.in0_ready;
        end else begin
            data  = vif.in_mon_cb.in1_data;
            valid = vif.in_mon_cb.in1_valid;
            sof   = vif.in_mon_cb.in1_sof;
            eof   = vif.in_mon_cb.in1_eof;
            ready = vif.in_mon_cb.in1_ready;
        end
    endfunction

    // -------------------------------------------------------------------------
    // publish_packet: parse byte stream into switch_packet and write to AP
    // -------------------------------------------------------------------------
    function void publish_packet(byte unsigned stream[$]);
        switch_packet pkt;
        int           n;
        bit [31:0]    crc_rx, crc_exp;
        int           total;

        n = stream.size();
        if (n < 8) begin
            `uvm_warning("INMON", $sformatf("Port%0d: stream too short (%0d bytes), discarding", port_id, n))
            return;
        end

        pkt           = switch_packet::type_id::create("pkt");
        pkt.src_port  = port_id;

        // Parse SA (bytes 0-3, big-endian)
        pkt.sa = {stream[0], stream[1], stream[2], stream[3]};
        // Parse DA (bytes 4-7, big-endian)
        pkt.da = {stream[4], stream[5], stream[6], stream[7]};

        // Payload: bytes 8 .. n-5
        total = n;
        if (n >= 12) begin
            pkt.payload = new[n - 12];
            for (int i = 0; i < n - 12; i++)
                pkt.payload[i] = stream[8 + i];
        end else begin
            pkt.payload = new[0];
        end

        // CRC field: last 4 bytes
        if (n >= 4) begin
            crc_rx = {stream[n-4], stream[n-3], stream[n-2], stream[n-1]};
        end else begin
            crc_rx = 32'h0;
        end

        // Compute expected CRC over SA+DA+payload
        crc_exp = pkt.compute_crc32(pkt.sa, pkt.da, pkt.payload);
        pkt.crc = crc_rx;

        // Flag anomalies
        pkt.bad_crc_en  = (crc_rx !== crc_exp) ? 1'b1 : 1'b0;
        pkt.force_runt  = (total < 64)          ? 1'b1 : 1'b0;
        pkt.force_giant = (total > 1518)         ? 1'b1 : 1'b0;

        `uvm_info("INMON",
            $sformatf("Port%0d captured: %s", port_id, pkt.convert2string()),
            UVM_HIGH)

        analysis_port.write(pkt);
    endfunction

endclass : switch_input_monitor
