// ============================================================================
// File:    ntt_butterfly_pipeline.sv
// Module:  ntt_butterfly_pipeline
// Project: ML-KEM NTT Butterfly Accelerator (Course HW Security)
// Author:  Giovanni Del Bianco
// Description:
//   Architettura Pipelined a 3 Stadi dell'acceleratore NTT Butterfly.
//   - Stage 1: Prodotto intero t = B * W + registrazione A e valid
//   - Stage 2: Riduzione di Montgomery T = MontRed(t) + registrazione A e valid
//   - Stage 3: Addizione e Sottrazione Modulare U, V + registrazione Output
//   - Latenza:    3 cicli di clock
//   - Throughput: 1 risultato / ciclo (a pipeline piena)
// ============================================================================

`timescale 1ns / 1ps

module ntt_butterfly_pipeline #(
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
    // Registri di Pipeline per il segnale di controllo valid (3 stadi)
    // ------------------------------------------------------------------------
    logic valid_stage1_reg;
    logic valid_stage2_reg;

    // ------------------------------------------------------------------------
    // Registri di Deskewing (allineamento temporale) per il coefficiente A
    // Ritardano A_in di 2 cicli di clock mentre B_in e W_in attraversano
    // gli Stadi 1 e 2 dentro il moltiplicatore di Montgomery.
    // ------------------------------------------------------------------------
    logic [11:0] a_stage1_reg;
    logic [11:0] a_stage2_reg;

    // ------------------------------------------------------------------------
    // Segnali Datapath Stadio 2 e Stadio 3
    // ------------------------------------------------------------------------
    logic [11:0] t_stage2;       // Uscita registrata (Stage 2) da montgomery_multiplier
    logic [11:0] u_stage3_comb;  // Somma modulare combinatoria nello Stage 3
    logic [11:0] v_stage3_comb;  // Differenza modulare combinatoria nello Stage 3

    // ------------------------------------------------------------------------
    // Istanza 1: Moltiplicatore di Montgomery Pipelined (PIPELINED = 1)
    // Contiene internamente:
    // - Stage 1 Register: t_stage1_reg <= B_in * W_in
    // - Stage 2 Register: t_stage2_reg <= MontReduce(t_stage1_reg)
    // ------------------------------------------------------------------------
    montgomery_multiplier #(
        .PIPELINED (1'b1),
        .Q         (Q),
        .Q_PRIME   (Q_PRIME)
    ) u_mont_mult (
        .clk   (clk),
        .rst_n (rst_n),
        .b_in  (B_in),
        .w_in  (W_in),
        .t_out (t_stage2)
    );

    // ------------------------------------------------------------------------
    // Istanza 2: Addizione e Sottrazione Modulare (Stage 3 Combinational Logic)
    // Opera su a_stage2_reg e t_stage2, entrambi allineati al ciclo 2.
    // ------------------------------------------------------------------------
    modular_add_sub #(
        .Q (Q)
    ) u_mod_add_sub (
        .a_in  (a_stage2_reg),
        .t_in  (t_stage2),
        .u_out (u_stage3_comb),
        .v_out (v_stage3_comb)
    );

    // ------------------------------------------------------------------------
    // Pipeline Sequenziale: Stadio 1 -> Stadio 2 -> Stadio 3 (Uscita)
    // ------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // Reset Stage 1
            valid_stage1_reg <= 1'b0;
            a_stage1_reg     <= 12'd0;

            // Reset Stage 2
            valid_stage2_reg <= 1'b0;
            a_stage2_reg     <= 12'd0;

            // Reset Stage 3 (Output)
            valid_out        <= 1'b0;
            U_out            <= 12'd0;
            V_out            <= 12'd0;
        end else begin
            // Stage 1: campionamento ingressi
            valid_stage1_reg <= valid_in;
            a_stage1_reg     <= A_in;

            // Stage 2: propagazione allineata con la riduzione di Montgomery
            valid_stage2_reg <= valid_stage1_reg;
            a_stage2_reg     <= a_stage1_reg;

            // Stage 3: registrazione finale dei risultati U e V
            valid_out        <= valid_stage2_reg;
            U_out            <= u_stage3_comb;
            V_out            <= v_stage3_comb;
        end
    end

endmodule