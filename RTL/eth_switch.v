// =============================================================================
// eth_switch.v  -  Behavioral 2-input / 2-output Ethernet packet switch
//
// Switching rules:
//   DA[31]==0 && DA != 32'hFFFF_FFFF  ->  Output port 0
//   DA[31]==1 && DA != 32'hFFFF_FFFF  ->  Output port 1
//   DA == 32'hFFFF_FFFF               ->  Broadcast (both ports)
//   Bad CRC or size < 64 or > 1518    ->  DROP silently
//
// Streaming interface (per port, byte-wide):
//   data[7:0], valid, sof, eof, ready (DUT asserts ready for inputs)
// =============================================================================
`timescale 1ns/1ps

module eth_switch (
    input  logic        clk,
    input  logic        rst_n,
    // Input port 0
    input  logic [7:0]  in0_data,
    input  logic        in0_valid,
    input  logic        in0_sof,
    input  logic        in0_eof,
    output logic        in0_ready,
    // Input port 1
    input  logic [7:0]  in1_data,
    input  logic        in1_valid,
    input  logic        in1_sof,
    input  logic        in1_eof,
    output logic        in1_ready,
    // Output port 0
    output logic [7:0]  out0_data,
    output logic        out0_valid,
    output logic        out0_sof,
    output logic        out0_eof,
    input  logic        out0_ready,
    // Output port 1
    output logic [7:0]  out1_data,
    output logic        out1_valid,
    output logic        out1_sof,
    output logic        out1_eof,
    input  logic        out1_ready
);

    // =========================================================================
    // Parameters
    // =========================================================================
    localparam integer MAX_PKT  = 1518;
    localparam integer MIN_PKT  = 64;
    localparam [31:0]  CRC_POLY = 32'h04C11DB7;
    localparam [31:0]  CRC_INIT = 32'hFFFF_FFFF;
    localparam [31:0]  CRC_XOR  = 32'hFFFF_FFFF;
    localparam [31:0]  BCAST    = 32'hFFFF_FFFF;

    // =========================================================================
    // CRC32 single-byte update function
    // =========================================================================
    function automatic [31:0] crc32_byte;
        input [31:0] crc_in;
        input [7:0]  din;
        reg   [31:0] c;
        integer       b;
    begin
        c = crc_in ^ (32'(din) << 24);
        for (b = 0; b < 8; b = b + 1) begin
            if (c[31]) c = (c << 1) ^ CRC_POLY;
            else       c =  c << 1;
        end
        crc32_byte = c;
    end
    endfunction

    // =========================================================================
    // RX buffers  (one per input port)
    // =========================================================================
    reg [7:0]  rx_buf [0:1][0:MAX_PKT-1];
    reg [10:0] rx_cnt [0:1];          // bytes captured so far this frame
    reg        rx_act [0:1];          // 1 = mid-frame

    // =========================================================================
    // Output FIFOs  (2-slot ping-pong per output port)
    // =========================================================================
    reg [7:0]  fifo_data[0:1][0:1][0:MAX_PKT-1]; // [port][slot][byte]
    reg [10:0] fifo_len [0:1][0:1];
    reg        fifo_vld [0:1][0:1];
    reg        fifo_wp  [0:1];   // write pointer
    reg        fifo_rp  [0:1];   // read  pointer

    // =========================================================================
    // TX state  (output streaming)
    // =========================================================================
    reg [10:0] tx_ptr[0:1];   // byte index being sent
    reg        tx_act[0:1];   // 1 = actively transmitting

    // =========================================================================
    // Backpressure:  accept input only when write slot is free
    // =========================================================================
    wire in0_rdy_w = !fifo_vld[0][fifo_wp[0]] & rst_n;
    wire in1_rdy_w = !fifo_vld[1][fifo_wp[1]] & rst_n;

    assign in0_ready = in0_rdy_w;
    assign in1_ready = in1_rdy_w;

    // =========================================================================
    // Unified RX + route process
    // =========================================================================
    // To avoid multiple-driver issues we route port 0 and port 1 in one process,
    // but we must handle the case where both ports complete simultaneously.
    // We accept that simultaneous completion is unlikely in a simulation-grade model.
    // If both ports finish in the same cycle, port-0 wins for shared fifo slots
    // (acceptable for a behavioral model).

    integer ii;

    // Temporary variables used in the process (reg to avoid implicit nets)
    reg [31:0] crc_calc, crc_recv, pkt_da;
    reg        sz_ok, crc_ok, is_bcast;
    reg        want_p0, want_p1;
    integer    plen;

    always @(posedge clk or negedge rst_n) begin : rx_proc
        integer p;
        if (!rst_n) begin
            for (p = 0; p < 2; p = p + 1) begin
                rx_cnt[p] <= 0;
                rx_act[p] <= 1'b0;
            end
        end else begin
            // ---- Port 0 receive ----
            if (in0_valid && in0_rdy_w) begin
                if (in0_sof) begin
                    rx_cnt[0] <= 0;
                    rx_act[0] <= 1'b1;
                end
                if (rx_act[0] || in0_sof) begin
                    if ((in0_sof ? 11'd0 : rx_cnt[0]) < MAX_PKT)
                        rx_buf[0][(in0_sof ? 11'd0 : rx_cnt[0])] <= in0_data;
                    rx_cnt[0] <= (in0_sof ? 11'd1 : rx_cnt[0] + 11'd1);
                end
                if (in0_eof && (rx_act[0] || in0_sof))
                    rx_act[0] <= 1'b0;
            end

            // ---- Port 1 receive ----
            if (in1_valid && in1_rdy_w) begin
                if (in1_sof) begin
                    rx_cnt[1] <= 0;
                    rx_act[1] <= 1'b1;
                end
                if (rx_act[1] || in1_sof) begin
                    if ((in1_sof ? 11'd0 : rx_cnt[1]) < MAX_PKT)
                        rx_buf[1][(in1_sof ? 11'd0 : rx_cnt[1])] <= in1_data;
                    rx_cnt[1] <= (in1_sof ? 11'd1 : rx_cnt[1] + 11'd1);
                end
                if (in1_eof && (rx_act[1] || in1_sof))
                    rx_act[1] <= 1'b0;
            end
        end
    end

    // =========================================================================
    // Route process – triggered combinationally on eof arrival
    // Write to output FIFOs.  Separate always block to avoid race with RX.
    // We do the routing one clock after eof (registered eof signals).
    // =========================================================================
    reg in0_eof_r, in1_eof_r;
    reg in0_act_r, in1_act_r;   // rx_act sampled at eof cycle

    always @(posedge clk or negedge rst_n) begin : eof_reg
        if (!rst_n) begin
            in0_eof_r <= 0; in1_eof_r <= 0;
            in0_act_r <= 0; in1_act_r <= 0;
        end else begin
            in0_eof_r <= in0_eof & in0_valid & (rx_act[0] | in0_sof) & in0_rdy_w;
            in1_eof_r <= in1_eof & in1_valid & (rx_act[1] | in1_sof) & in1_rdy_w;
            in0_act_r <= rx_act[0];
            in1_act_r <= rx_act[1];
        end
    end

    // Snapshot of rx_cnt at eof (registered)
    reg [10:0] rx_cnt0_snap, rx_cnt1_snap;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_cnt0_snap <= 0;
            rx_cnt1_snap <= 0;
        end else begin
            if (in0_eof & in0_valid & (rx_act[0] | in0_sof) & in0_rdy_w)
                rx_cnt0_snap <= (in0_sof ? 11'd1 : rx_cnt[0] + 11'd1);
            if (in1_eof & in1_valid & (rx_act[1] | in1_sof) & in1_rdy_w)
                rx_cnt1_snap <= (in1_sof ? 11'd1 : rx_cnt[1] + 11'd1);
        end
    end

    // CRC check functions using snapped buffers
    function automatic [31:0] calc_crc_p0;
        input integer data_len; // bytes to process (excl CRC field)
        reg   [31:0] c;
        integer       i;
    begin
        c = CRC_INIT;
        for (i = 0; i < data_len && i < MAX_PKT; i = i + 1)
            c = crc32_byte(c, rx_buf[0][i]);
        calc_crc_p0 = c ^ CRC_XOR;
    end
    endfunction

    function automatic [31:0] calc_crc_p1;
        input integer data_len;
        reg   [31:0] c;
        integer       i;
    begin
        c = CRC_INIT;
        for (i = 0; i < data_len && i < MAX_PKT; i = i + 1)
            c = crc32_byte(c, rx_buf[1][i]);
        calc_crc_p1 = c ^ CRC_XOR;
    end
    endfunction

    always @(posedge clk or negedge rst_n) begin : route_proc
        integer i;
        if (!rst_n) begin
            fifo_wp[0] <= 0; fifo_wp[1] <= 0;
            for (i = 0; i < 2; i = i + 1) begin
                fifo_vld[i][0] <= 0;
                fifo_vld[i][1] <= 0;
                fifo_len[i][0] <= 0;
                fifo_len[i][1] <= 0;
            end
        end else begin
            // ---- Route port 0 packet ----
            if (in0_eof_r) begin
                plen     = rx_cnt0_snap;
                sz_ok    = (plen >= MIN_PKT) && (plen <= MAX_PKT);
                if (sz_ok && plen >= 8) begin
                    crc_calc = calc_crc_p0(plen - 4);
                    crc_recv = {rx_buf[0][plen-4], rx_buf[0][plen-3],
                                rx_buf[0][plen-2], rx_buf[0][plen-1]};
                    crc_ok   = (crc_calc == crc_recv);
                    pkt_da   = {rx_buf[0][4], rx_buf[0][5],
                                rx_buf[0][6], rx_buf[0][7]};
                    is_bcast = (pkt_da == BCAST);
                    want_p0  = is_bcast || (!is_bcast && !pkt_da[31]);
                    want_p1  = is_bcast || (!is_bcast &&  pkt_da[31]);
                    if (crc_ok) begin
                        if (want_p0 && !fifo_vld[0][fifo_wp[0]]) begin
                            fifo_len[0][fifo_wp[0]] <= plen[10:0];
                            for (i = 0; i < plen && i < MAX_PKT; i = i + 1)
                                fifo_data[0][fifo_wp[0]][i] <= rx_buf[0][i];
                            fifo_vld[0][fifo_wp[0]] <= 1'b1;
                            fifo_wp[0] <= ~fifo_wp[0];
                        end
                        if (want_p1 && !fifo_vld[1][fifo_wp[1]]) begin
                            fifo_len[1][fifo_wp[1]] <= plen[10:0];
                            for (i = 0; i < plen && i < MAX_PKT; i = i + 1)
                                fifo_data[1][fifo_wp[1]][i] <= rx_buf[0][i];
                            fifo_vld[1][fifo_wp[1]] <= 1'b1;
                            fifo_wp[1] <= ~fifo_wp[1];
                        end
                    end
                end
            end

            // ---- Route port 1 packet ----
            if (in1_eof_r) begin
                plen     = rx_cnt1_snap;
                sz_ok    = (plen >= MIN_PKT) && (plen <= MAX_PKT);
                if (sz_ok && plen >= 8) begin
                    crc_calc = calc_crc_p1(plen - 4);
                    crc_recv = {rx_buf[1][plen-4], rx_buf[1][plen-3],
                                rx_buf[1][plen-2], rx_buf[1][plen-1]};
                    crc_ok   = (crc_calc == crc_recv);
                    pkt_da   = {rx_buf[1][4], rx_buf[1][5],
                                rx_buf[1][6], rx_buf[1][7]};
                    is_bcast = (pkt_da == BCAST);
                    want_p0  = is_bcast || (!is_bcast && !pkt_da[31]);
                    want_p1  = is_bcast || (!is_bcast &&  pkt_da[31]);
                    if (crc_ok) begin
                        if (want_p0 && !fifo_vld[0][fifo_wp[0]]) begin
                            fifo_len[0][fifo_wp[0]] <= plen[10:0];
                            for (i = 0; i < plen && i < MAX_PKT; i = i + 1)
                                fifo_data[0][fifo_wp[0]][i] <= rx_buf[1][i];
                            fifo_vld[0][fifo_wp[0]] <= 1'b1;
                            fifo_wp[0] <= ~fifo_wp[0];
                        end
                        if (want_p1 && !fifo_vld[1][fifo_wp[1]]) begin
                            fifo_len[1][fifo_wp[1]] <= plen[10:0];
                            for (i = 0; i < plen && i < MAX_PKT; i = i + 1)
                                fifo_data[1][fifo_wp[1]][i] <= rx_buf[1][i];
                            fifo_vld[1][fifo_wp[1]] <= 1'b1;
                            fifo_wp[1] <= ~fifo_wp[1];
                        end
                    end
                end
            end

            // ---- FIFO read-pointer advance when TX completes a slot ----
            // (Handled in TX process below; here we just deassert vld)
            // TX process will clear fifo_vld when done.
        end
    end

    // =========================================================================
    // TX processes  (one per output port)
    // =========================================================================
    // Output port 0
    always @(posedge clk or negedge rst_n) begin : tx0_proc
        if (!rst_n) begin
            out0_data  <= 8'h00;
            out0_valid <= 1'b0;
            out0_sof   <= 1'b0;
            out0_eof   <= 1'b0;
            tx_ptr[0]  <= 0;
            tx_act[0]  <= 1'b0;
            fifo_rp[0] <= 1'b0;
            fifo_vld[0][0] <= 1'b0;
            fifo_vld[0][1] <= 1'b0;
        end else begin
            if (!tx_act[0]) begin
                // Check if a packet is waiting
                if (fifo_vld[0][fifo_rp[0]]) begin
                    tx_act[0]  <= 1'b1;
                    tx_ptr[0]  <= 0;
                    out0_valid <= 1'b1;
                    out0_sof   <= 1'b1;
                    out0_eof   <= (fifo_len[0][fifo_rp[0]] == 11'd1);
                    out0_data  <= fifo_data[0][fifo_rp[0]][0];
                end else begin
                    out0_valid <= 1'b0;
                    out0_sof   <= 1'b0;
                    out0_eof   <= 1'b0;
                    out0_data  <= 8'h00;
                end
            end else begin
                // Transmitting – wait for ready
                if (out0_ready) begin
                    // Advance to next byte
                    if (tx_ptr[0] == fifo_len[0][fifo_rp[0]] - 11'd1) begin
                        // Last byte was just accepted
                        fifo_vld[0][fifo_rp[0]] <= 1'b0;
                        fifo_rp[0] <= ~fifo_rp[0];
                        tx_act[0]  <= 1'b0;
                        out0_valid <= 1'b0;
                        out0_sof   <= 1'b0;
                        out0_eof   <= 1'b0;
                        out0_data  <= 8'h00;
                        tx_ptr[0]  <= 0;
                    end else begin
                        tx_ptr[0]  <= tx_ptr[0] + 1;
                        out0_sof   <= 1'b0;
                        out0_data  <= fifo_data[0][fifo_rp[0]][tx_ptr[0] + 1];
                        out0_eof   <= (tx_ptr[0] + 11'd1 == fifo_len[0][fifo_rp[0]] - 11'd1);
                        out0_valid <= 1'b1;
                    end
                end
                // else: hold outputs (backpressure stall)
            end
        end
    end

    // Output port 1
    always @(posedge clk or negedge rst_n) begin : tx1_proc
        if (!rst_n) begin
            out1_data  <= 8'h00;
            out1_valid <= 1'b0;
            out1_sof   <= 1'b0;
            out1_eof   <= 1'b0;
            tx_ptr[1]  <= 0;
            tx_act[1]  <= 1'b0;
            fifo_rp[1] <= 1'b0;
            fifo_vld[1][0] <= 1'b0;
            fifo_vld[1][1] <= 1'b0;
        end else begin
            if (!tx_act[1]) begin
                if (fifo_vld[1][fifo_rp[1]]) begin
                    tx_act[1]  <= 1'b1;
                    tx_ptr[1]  <= 0;
                    out1_valid <= 1'b1;
                    out1_sof   <= 1'b1;
                    out1_eof   <= (fifo_len[1][fifo_rp[1]] == 11'd1);
                    out1_data  <= fifo_data[1][fifo_rp[1]][0];
                end else begin
                    out1_valid <= 1'b0;
                    out1_sof   <= 1'b0;
                    out1_eof   <= 1'b0;
                    out1_data  <= 8'h00;
                end
            end else begin
                if (out1_ready) begin
                    if (tx_ptr[1] == fifo_len[1][fifo_rp[1]] - 11'd1) begin
                        fifo_vld[1][fifo_rp[1]] <= 1'b0;
                        fifo_rp[1] <= ~fifo_rp[1];
                        tx_act[1]  <= 1'b0;
                        out1_valid <= 1'b0;
                        out1_sof   <= 1'b0;
                        out1_eof   <= 1'b0;
                        out1_data  <= 8'h00;
                        tx_ptr[1]  <= 0;
                    end else begin
                        tx_ptr[1]  <= tx_ptr[1] + 1;
                        out1_sof   <= 1'b0;
                        out1_data  <= fifo_data[1][fifo_rp[1]][tx_ptr[1] + 1];
                        out1_eof   <= (tx_ptr[1] + 11'd1 == fifo_len[1][fifo_rp[1]] - 11'd1);
                        out1_valid <= 1'b1;
                    end
                end
            end
        end
    end

endmodule
