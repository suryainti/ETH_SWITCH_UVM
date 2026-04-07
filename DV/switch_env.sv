// =============================================================================
// switch_env.sv  -  UVM environment for the Ethernet switch testbench
// =============================================================================

class switch_env extends uvm_env;
    `uvm_component_utils(switch_env)

    switch_input_agent  in_agent[2];   // agents for input ports 0 and 1
    switch_output_agent out_agent[2];  // agents for output ports 0 and 1
    switch_scoreboard   scoreboard;
    switch_coverage     coverage;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // -------------------------------------------------------------------------
    // build_phase
    // -------------------------------------------------------------------------
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        // ---- Input agents ----
        for (int i = 0; i < 2; i++) begin
            string agent_name;
            agent_name = $sformatf("in_agent[%0d]", i);
            // Set port_id for this agent and its children
            uvm_config_db #(int)::set(this, $sformatf("in_agent[%0d].*", i), "port_id", i);
            uvm_config_db #(int)::set(this, $sformatf("in_agent[%0d]",   i), "port_id", i);
            in_agent[i] = switch_input_agent::type_id::create(agent_name, this);
        end

        // ---- Output agents ----
        for (int i = 0; i < 2; i++) begin
            string agent_name;
            agent_name = $sformatf("out_agent[%0d]", i);
            uvm_config_db #(int)::set(this, $sformatf("out_agent[%0d].*", i), "port_id", i);
            uvm_config_db #(int)::set(this, $sformatf("out_agent[%0d]",   i), "port_id", i);
            out_agent[i] = switch_output_agent::type_id::create(agent_name, this);
        end

        // ---- Scoreboard and coverage ----
        scoreboard = switch_scoreboard::type_id::create("scoreboard", this);
        coverage   = switch_coverage::type_id::create("coverage",    this);
    endfunction

    // -------------------------------------------------------------------------
    // connect_phase
    // -------------------------------------------------------------------------
    function void connect_phase(uvm_phase phase);
        // Input monitors → scoreboard
        in_agent[0].analysis_port.connect(scoreboard.in0_export);
        in_agent[1].analysis_port.connect(scoreboard.in1_export);

        // Output monitors → scoreboard
        out_agent[0].analysis_port.connect(scoreboard.out0_export);
        out_agent[1].analysis_port.connect(scoreboard.out1_export);

        // Input monitors → coverage
        in_agent[0].analysis_port.connect(coverage.in0_export);
        in_agent[1].analysis_port.connect(coverage.in1_export);
    endfunction

endclass : switch_env
