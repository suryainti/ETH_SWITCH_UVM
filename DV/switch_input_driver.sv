// =============================================================================
// switch_input_driver.sv  -  UVM driver for one input port of the Ethernet switch
// =============================================================================

class switch_input_driver extends uvm_driver #(switch_packet);
    `uvm_component_utils(switch_input_driver)

    // Virtual interface handle
    virtual switch_if vif;

    // Port ID (0 or 1) obtained from config_db
    int port_id;

    // Inter-packet gap in clock cycles (default=2, overridable via config_db)
    int inter_gap;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        port_id   = 0;
        inter_gap = 2;
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual switch_if)::get(this, "", "vif", vif))
            `uvm_fatal("DRIVER", "Cannot get virtual interface 'vif' from config_db")
        if (!uvm_config_db #(int)::get(this, "", "port_id", port_id))
            `uvm_fatal("DRIVER", "Cannot get 'port_id' from config_db")
    endfunction

    task run_phase(uvm_phase phase);
        // Initialise all driven signals to idle
        init_signals();

        // Wait for reset de-assertion
        @(posedge vif.clk);
        while (!vif.rst_n) @(posedge vif.clk);

        forever begin
            switch_packet pkt;
            // Check for updated inter_gap (allows sequences to change it)
            void'(uvm_config_db #(int)::get(this, "", "inter_gap", inter_gap));
            seq_item_port.get_next_item(pkt);
            pkt.src_port = port_id;
            drive_packet(pkt);
            seq_item_port.item_done();
        end
    endtask

    // -------------------------------------------------------------------------
    // init_signals: drive all port signals to idle state
    // -------------------------------------------------------------------------
    task init_signals();
        @(vif.in_drv_cb);
        if (port_id == 0) begin
            vif.in_drv_cb.in0_data  <= 8'h00;
            vif.in_drv_cb.in0_valid <= 1'b0;
            vif.in_drv_cb.in0_sof   <= 1'b0;
            vif.in_drv_cb.in0_eof   <= 1'b0;
        end else begin
            vif.in_drv_cb.in1_data  <= 8'h00;
            vif.in_drv_cb.in1_valid <= 1'b0;
            vif.in_drv_cb.in1_sof   <= 1'b0;
            vif.in_drv_cb.in1_eof   <= 1'b0;
        end
        vif.in_drv_cb.out0_ready <= 1'b1;
        vif.in_drv_cb.out1_ready <= 1'b1;
    endtask

    // -------------------------------------------------------------------------
    // drive_packet: serialise one switch_packet onto the streaming interface
    // -------------------------------------------------------------------------
    task drive_packet(switch_packet pkt);
        byte unsigned stream[];
        int           total;
        int           last;

        // Build byte stream: SA(4) + DA(4) + payload + CRC(4), big-endian
        total  = 4 + 4 + pkt.payload.size() + 4;
        stream = new[total];

        // SA
        stream[0] = pkt.sa[31:24];
        stream[1] = pkt.sa[23:16];
        stream[2] = pkt.sa[15:8];
        stream[3] = pkt.sa[7:0];
        // DA
        stream[4] = pkt.da[31:24];
        stream[5] = pkt.da[23:16];
        stream[6] = pkt.da[15:8];
        stream[7] = pkt.da[7:0];
        // Payload
        foreach (pkt.payload[i])
            stream[8 + i] = pkt.payload[i];
        // CRC big-endian
        stream[total-4] = pkt.crc[31:24];
        stream[total-3] = pkt.crc[23:16];
        stream[total-2] = pkt.crc[15:8];
        stream[total-1] = pkt.crc[7:0];

        last = total - 1;

        `uvm_info("DRIVER",
            $sformatf("Driving port%0d: %s", port_id, pkt.convert2string()),
            UVM_HIGH)

        // ---- Drive each byte ----
        for (int i = 0; i <= last; i++) begin
            @(vif.in_drv_cb);

            // Honour backpressure: stall until DUT asserts ready
            if (port_id == 0) begin
                while (vif.in_drv_cb.in0_ready === 1'b0)
                    @(vif.in_drv_cb);
            end else begin
                while (vif.in_drv_cb.in1_ready === 1'b0)
                    @(vif.in_drv_cb);
            end

            // Drive the byte
            if (port_id == 0) begin
                vif.in_drv_cb.in0_data  <= stream[i];
                vif.in_drv_cb.in0_valid <= 1'b1;
                vif.in_drv_cb.in0_sof   <= (i == 0)    ? 1'b1 : 1'b0;
                vif.in_drv_cb.in0_eof   <= (i == last) ? 1'b1 : 1'b0;
            end else begin
                vif.in_drv_cb.in1_data  <= stream[i];
                vif.in_drv_cb.in1_valid <= 1'b1;
                vif.in_drv_cb.in1_sof   <= (i == 0)    ? 1'b1 : 1'b0;
                vif.in_drv_cb.in1_eof   <= (i == last) ? 1'b1 : 1'b0;
            end
        end

        // ---- De-assert valid after last byte ----
        @(vif.in_drv_cb);
        if (port_id == 0) begin
            vif.in_drv_cb.in0_data  <= 8'h00;
            vif.in_drv_cb.in0_valid <= 1'b0;
            vif.in_drv_cb.in0_sof   <= 1'b0;
            vif.in_drv_cb.in0_eof   <= 1'b0;
        end else begin
            vif.in_drv_cb.in1_data  <= 8'h00;
            vif.in_drv_cb.in1_valid <= 1'b0;
            vif.in_drv_cb.in1_sof   <= 1'b0;
            vif.in_drv_cb.in1_eof   <= 1'b0;
        end

        // ---- Inter-packet gap ----
        repeat (inter_gap) @(vif.in_drv_cb);
    endtask

endclass : switch_input_driver
