// ============================================================================
// File:    ntt_butterfly_single.sv
// Module:  ntt_butterfly_single
// Project: ML-KEM NTT Butterfly Accelerator (Course HW Security)
// Author:  Giovanni Del Bianco
// Description:
//   Architettura Non-Pipelined (Single-Stage) dell'acceleratore NTT Butterfly.
//   - Latenza:    1 ciclo di clock
//   - Throughput: 1 risultato / ciclo
//   L'intero datapath (Moltiplicazione + Riduzione Montgomery + Add/Sub mod Q)
//   è eseguito in logica combinatoria e registrato sulle uscite.
// ============================================================================

`timescale 1ns / 1ps

module ntt_butterfly_single #(
    parameter logic [11:0] Q       = 12'd3329,
    parameter logic [15:0] Q_PRIME = 16'd3327
)(
    input  logic        clk,
    input  logic        rst_n,
    input  logic        valid_in,
    input  logic [11:0] A_in,
    input  logic [11:0] B_in,
    input  logic [15:0] W_in,
    output logic        valid_out,
    output logic [11:0] U_out,
    output logic [11:0] V_out
);

    // ------------------------------------------------------------------------
    // Segnali Interni Combinatori
    // ------------------------------------------------------------------------
    logic [11:0] t_comb;
    logic [11:0] u_comb;
    logic [11:0] v_comb;

    // ------------------------------------------------------------------------
    // Istanza 1: Moltiplicatore di Montgomery Combinatorio (PIPELINED = 0)
    // Calcola T = MontMul(B_in, W_in) = (B_in * W_std) mod 3329
    // ------------------------------------------------------------------------
    montgomery_multiplier #(
        .PIPELINED (1'b0),
        .Q         (Q),
        .Q_PRIME   (Q_PRIME)
    ) u_mont_mult (
        .clk   (clk),
        .rst_n (rst_n),
        .b_in  (B_in),
        .w_in  (W_in),
        .t_out (t_comb)
    );

    // ------------------------------------------------------------------------
    // Istanza 2: Addizione e Sottrazione Modulare Combinatoria
    // Calcola U = (A_in + T) mod 3329, V = (A_in - T) mod 3329
    // ------------------------------------------------------------------------
    modular_add_sub #(
        .Q (Q)
    ) u_mod_add_sub (
        .a_in  (A_in),
        .t_in  (t_comb),
        .u_out (u_comb),
        .v_out (v_comb)
    );

    // ------------------------------------------------------------------------
    // Registri di Uscita (Latenza = 1 ciclo di clock)
    // Reset asincrono attivo basso rst_n come da specifiche.
    // ------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            valid_out <= 1'b0;
            U_out     <= 12'd0;
            V_out     <= 12'd0;
        end else begin
            valid_out <= valid_in;
            U_out     <= u_comb;
            V_out     <= v_comb;
        end
    end

endmodule