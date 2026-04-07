// =============================================================================
// switch_output_monitor.sv  -  Monitors one output port, reconstructs packets
// Also drives out_ready=1 (consuming all output by default)
// =============================================================================

class switch_output_monitor extends uvm_monitor;
    `uvm_component_utils(switch_output_monitor)

    virtual switch_if                  vif;
    int                                port_id;
    uvm_analysis_port #(switch_packet) analysis_port;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        port_id = 0;
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        analysis_port = new("analysis_port", this);
        if (!uvm_config_db #(virtual switch_if)::get(this, "", "vif", vif))
            `uvm_fatal("OUTMON", "Cannot get virtual interface 'vif' from config_db")
        if (!uvm_config_db #(int)::get(this, "", "port_id", port_id))
            `uvm_fatal("OUTMON", "Cannot get 'port_id' from config_db")
    endfunction

    task run_phase(uvm_phase phase);
        // Drive ready = 1 (no backpressure) initially via clocking block
        @(vif.in_drv_cb);
        vif.in_drv_cb.out0_ready <= 1'b1;
        vif.in_drv_cb.out1_ready <= 1'b1;

        // Wait for reset de-assertion
        @(posedge vif.clk);
        while (!vif.rst_n) @(posedge vif.clk);

        forever begin
            capture_packet();
        end
    endtask

    // -------------------------------------------------------------------------
    // capture_packet: wait for sof on output, collect bytes until eof
    // -------------------------------------------------------------------------
    task capture_packet();
        byte unsigned stream[$];
        byte unsigned mon_data;
        bit           mon_valid, mon_sof, mon_eof, mon_ready;

        stream.delete();

        // Wait for SOF
        while (1) begin
            @(vif.out_mon_cb);
            sample_port(mon_data, mon_valid, mon_sof, mon_eof, mon_ready);
            if (mon_valid && mon_sof) begin
                stream.push_back(mon_data);
                if (mon_eof) break;
                break;
            end
        end

        // Collect until EOF
        while (1) begin
            @(vif.out_mon_cb);
            sample_port(mon_data, mon_valid, mon_sof, mon_eof, mon_ready);
            // Only sample accepted bytes (valid && ready)
            if (mon_valid) begin
                stream.push_back(mon_data);
                if (mon_eof) break;
            end
        end

        publish_packet(stream);
    endtask

    // -------------------------------------------------------------------------
    // sample_port: read signals for the configured output port
    // -------------------------------------------------------------------------
    function void sample_port(
        output byte unsigned data,
        output bit           valid,
        output bit           sof,
        output bit           eof,
        output bit           ready
    );
        if (port_id == 0) begin
            data  = vif.out_mon_cb.out0_data;
            valid = vif.out_mon_cb.out0_valid;
            sof   = vif.out_mon_cb.out0_sof;
            eof   = vif.out_mon_cb.out0_eof;
            ready = vif.out_mon_cb.out0_ready;
        end else begin
            data  = vif.out_mon_cb.out1_data;
            valid = vif.out_mon_cb.out1_valid;
            sof   = vif.out_mon_cb.out1_sof;
            eof   = vif.out_mon_cb.out1_eof;
            ready = vif.out_mon_cb.out1_ready;
        end
    endfunction

    // -------------------------------------------------------------------------
    // publish_packet: reconstruct switch_packet from byte stream
    // -------------------------------------------------------------------------
    function void publish_packet(byte unsigned stream[$]);
        switch_packet pkt;
        int           n;
        bit [31:0]    crc_rx, crc_exp;
        int           total;

        n = stream.size();
        if (n < 8) begin
            `uvm_warning("OUTMON",
                $sformatf("Out port%0d: stream too short (%0d bytes), discarding", port_id, n))
            return;
        end

        pkt          = switch_packet::type_id::create("pkt");
        pkt.src_port = port_id;  // here src_port holds the OUTPUT port index

        pkt.sa = {stream[0], stream[1], stream[2], stream[3]};
        pkt.da = {stream[4], stream[5], stream[6], stream[7]};

        total = n;
        if (n >= 12) begin
            pkt.payload = new[n - 12];
            for (int i = 0; i < n - 12; i++)
                pkt.payload[i] = stream[8 + i];
        end else begin
            pkt.payload = new[0];
        end

        if (n >= 4) begin
            crc_rx = {stream[n-4], stream[n-3], stream[n-2], stream[n-1]};
        end else begin
            crc_rx = 32'h0;
        end

        crc_exp       = pkt.compute_crc32(pkt.sa, pkt.da, pkt.payload);
        pkt.crc       = crc_rx;
        pkt.bad_crc_en  = (crc_rx !== crc_exp) ? 1'b1 : 1'b0;
        pkt.force_runt  = (total < 64)          ? 1'b1 : 1'b0;
        pkt.force_giant = (total > 1518)         ? 1'b1 : 1'b0;

        `uvm_info("OUTMON",
            $sformatf("Out port%0d captured: %s", port_id, pkt.convert2string()),
            UVM_MEDIUM)

        analysis_port.write(pkt);
    endfunction

endclass : switch_output_monitor
