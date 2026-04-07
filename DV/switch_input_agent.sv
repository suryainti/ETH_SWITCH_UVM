// =============================================================================
// switch_input_agent.sv  -  Active agent for one input port
// =============================================================================

class switch_input_agent extends uvm_agent;
    `uvm_component_utils(switch_input_agent)

    switch_input_driver                drv;
    switch_input_monitor               mon;
    uvm_sequencer #(switch_packet)     sequencer;
    uvm_analysis_port #(switch_packet) analysis_port;

    int port_id;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        port_id = 0;
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        // Get port_id from config_db (set by env)
        if (!uvm_config_db #(int)::get(this, "", "port_id", port_id))
            `uvm_fatal("IN_AGENT", "Cannot get 'port_id' from config_db")

        // Propagate port_id and vif to children
        uvm_config_db #(int)::set(this, "drv", "port_id", port_id);
        uvm_config_db #(int)::set(this, "mon", "port_id", port_id);

        // Create sub-components
        sequencer     = uvm_sequencer #(switch_packet)::type_id::create("sequencer", this);
        drv           = switch_input_driver::type_id::create("drv", this);
        mon           = switch_input_monitor::type_id::create("mon", this);
        analysis_port = new("analysis_port", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        // Connect driver to sequencer
        drv.seq_item_port.connect(sequencer.seq_item_export);
        // Connect monitor analysis port to agent analysis port
        mon.analysis_port.connect(analysis_port);
    endfunction

endclass : switch_input_agent
