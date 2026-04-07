// =============================================================================
// switch_pkg.sv  -  UVM package for the Ethernet switch testbench
//
// All analysis_imp_decl macros must appear BEFORE class definitions.
// All class files are included in dependency order.
// =============================================================================
package switch_pkg;

    import uvm_pkg::*;
    `include "uvm_macros.svh"

    // -------------------------------------------------------------------------
    // Analysis imp suffix declarations (must precede class definitions)
    // -------------------------------------------------------------------------
    `uvm_analysis_imp_decl(_in0)
    `uvm_analysis_imp_decl(_in1)
    `uvm_analysis_imp_decl(_out0)
    `uvm_analysis_imp_decl(_out1)
    `uvm_analysis_imp_decl(_cov_in0)
    `uvm_analysis_imp_decl(_cov_in1)

    // -------------------------------------------------------------------------
    // Class includes  (order matters – base classes before derived)
    // -------------------------------------------------------------------------
    `include "switch_packet.sv"
    `include "switch_seqs.sv"
    `include "switch_input_driver.sv"
    `include "switch_input_monitor.sv"
    `include "switch_output_monitor.sv"
    `include "switch_input_agent.sv"
    `include "switch_output_agent.sv"
    `include "switch_ref_model.sv"
    `include "switch_scoreboard.sv"
    `include "switch_coverage.sv"
    `include "switch_env.sv"
    `include "switch_test.sv"

endpackage : switch_pkg
