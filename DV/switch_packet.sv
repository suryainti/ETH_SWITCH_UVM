// =============================================================================
// switch_packet.sv  -  UVM sequence item for Ethernet switch
// =============================================================================

class switch_packet extends uvm_sequence_item;
    `uvm_object_utils_begin(switch_packet)
        `uvm_field_int      (sa,          UVM_ALL_ON)
        `uvm_field_int      (da,          UVM_ALL_ON)
        `uvm_field_array_int(payload,     UVM_ALL_ON)
        `uvm_field_int      (bad_crc_en,  UVM_ALL_ON)
        `uvm_field_int      (force_runt,  UVM_ALL_ON)
        `uvm_field_int      (force_giant, UVM_ALL_ON)
        `uvm_field_int      (crc,         UVM_ALL_ON)
        `uvm_field_int      (src_port,    UVM_ALL_ON)
    `uvm_object_utils_end

    // -------------------------------------------------------------------------
    // Randomizable fields
    // -------------------------------------------------------------------------
    rand bit [31:0] sa;
    rand bit [31:0] da;
    rand bit [7:0]  payload[];
    rand bit        bad_crc_en;
    rand bit        force_runt;
    rand bit        force_giant;

    // -------------------------------------------------------------------------
    // Computed / informational fields
    // -------------------------------------------------------------------------
    bit [31:0] crc;
    int        src_port;

    // -------------------------------------------------------------------------
    // Constraints
    // -------------------------------------------------------------------------
    // Default: valid unicast packet
    constraint c_valid_da   { da != 32'hFFFF_FFFF; }
    constraint c_valid_size { payload.size() inside {[52:1506]}; }
    constraint c_no_inject  { bad_crc_en == 1'b0; force_runt == 1'b0; force_giant == 1'b0; }
    constraint c_sa_nonzero { sa != 32'h0; }

    // -------------------------------------------------------------------------
    // Constructor
    // -------------------------------------------------------------------------
    function new(string name = "switch_packet");
        super.new(name);
    endfunction

    // -------------------------------------------------------------------------
    // post_randomize: fix up payload for runt/giant; compute CRC
    // -------------------------------------------------------------------------
    function void post_randomize();
        if (force_runt) begin
            // Make total = 40 bytes (4+4+28+4=40, well under 64)
            payload = new[28];
            foreach (payload[i]) payload[i] = $urandom & 8'hFF;
        end else if (force_giant) begin
            // Make total = 1522 bytes (4+4+1510+4=1522, over 1518)
            payload = new[1510];
            foreach (payload[i]) payload[i] = $urandom & 8'hFF;
        end
        crc = compute_crc32(sa, da, payload);
        if (bad_crc_en) crc = crc ^ 32'hDEAD_BEEF;
    endfunction

    // -------------------------------------------------------------------------
    // CRC32: poly=0x04C11DB7, init=0xFFFFFFFF, finalXOR=0xFFFFFFFF, MSB-first
    // -------------------------------------------------------------------------
    function automatic bit [31:0] compute_crc32(
        input bit [31:0] sa_in,
        input bit [31:0] da_in,
        input bit [7:0]  payload_in[]
    );
        bit [31:0] crc_val;
        bit [7:0]  bytes[];
        int        total;
        int        idx;

        crc_val = 32'hFFFF_FFFF;
        total   = 8 + payload_in.size();
        bytes   = new[total];

        // SA big-endian
        bytes[0] = sa_in[31:24];
        bytes[1] = sa_in[23:16];
        bytes[2] = sa_in[15:8];
        bytes[3] = sa_in[7:0];
        // DA big-endian
        bytes[4] = da_in[31:24];
        bytes[5] = da_in[23:16];
        bytes[6] = da_in[15:8];
        bytes[7] = da_in[7:0];
        // Payload
        foreach (payload_in[i]) bytes[8 + i] = payload_in[i];

        // CRC32 computation (MSB-first, poly 0x04C11DB7)
        foreach (bytes[i]) begin
            crc_val = crc_val ^ (32'(bytes[i]) << 24);
            repeat (8) begin
                if (crc_val[31])
                    crc_val = (crc_val << 1) ^ 32'h04C11DB7;
                else
                    crc_val = crc_val << 1;
            end
        end
        return crc_val ^ 32'hFFFF_FFFF;
    endfunction

    // -------------------------------------------------------------------------
    // expected_port(): returns where the DUT should send this packet
    //   -2 = drop (bad CRC, runt, or giant)
    //   -1 = broadcast (both ports)
    //    0 = output port 0
    //    1 = output port 1
    // -------------------------------------------------------------------------
    function int expected_port();
        int total;
        total = 4 + 4 + payload.size() + 4;
        if (bad_crc_en)                    return -2;
        if (total < 64 || total > 1518)    return -2;
        if (da == 32'hFFFF_FFFF)           return -1;
        return (da[31] == 1'b1) ? 1 : 0;
    endfunction

    // -------------------------------------------------------------------------
    // Convenience: total packet size in bytes
    // -------------------------------------------------------------------------
    function int total_size();
        return 4 + 4 + payload.size() + 4;
    endfunction

    // -------------------------------------------------------------------------
    // convert2string
    // -------------------------------------------------------------------------
    function string convert2string();
        return $sformatf(
            "PKT src_port=%0d SA=0x%08h DA=0x%08h size=%0d CRC=0x%08h bad_crc=%0b runt=%0b giant=%0b exp_port=%0d",
            src_port, sa, da, total_size(), crc,
            bad_crc_en, force_runt, force_giant, expected_port());
    endfunction

endclass : switch_packet
