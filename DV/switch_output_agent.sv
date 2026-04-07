// =============================================================================
// switch_output_agent.sv  -  Passive agent for one output port
// =============================================================================

class switch_output_agent extends uvm_agent;
    `uvm_component_utils(switch_output_agent)

    switch_output_monitor              mon;
    uvm_analysis_port #(switch_packet) analysis_port;

    int port_id;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        port_id = 0;
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        if (!uvm_config_db #(int)::get(this, "", "port_id", port_id))
            `uvm_fatal("OUT_AGENT", "Cannot get 'port_id' from config_db")

        // Propagate port_id to child monitor
        uvm_config_db #(int)::set(this, "mon", "port_id", port_id);

        // Passive agent: monitor only (no driver, no sequencer)
        is_active = UVM_PASSIVE;

        mon           = switch_output_monitor::type_id::create("mon", this);
        analysis_port = new("analysis_port", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        mon.analysis_port.connect(analysis_port);
    endfunction

endclass : switch_output_agent
