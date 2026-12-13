// ============================================================================
// File:    montgomery_multiplier.sv
// Module:  montgomery_multiplier
// Project: ML-KEM NTT Butterfly Accelerator (Course HW Security)
// Author:  Giovanni Del Bianco
// Description:
//   Moltiplicatore Modulare di Montgomery: T = B * W * R^(-1) mod Q
//   Parametri ML-KEM: Q = 3329, R = 2^16 = 65536.
//   Costante di riduzione: Q_PRIME = 3327 (derivata da 2^16 - 62209).
//
//   Supporta due modalità tramite parametro:
//   - PIPELINED = 0: datapath puramente combinatorio (latenza 0 cicli).
//   - PIPELINED = 1: 2 stadi di registri interni (Stage 1: t, Stage 2: T).
// ============================================================================

`timescale 1ns / 1ps

module montgomery_multiplier #(
    parameter bit          PIPELINED = 1'b0,
    parameter logic [11:0] Q         = 12'd3329,
    parameter logic [15:0] Q_PRIME   = 16'd3327  // -Q^(-1) mod 2^16
)(
    input  logic        clk,
    input  logic        rst_n,
    input  logic [11:0] b_in,
    input  logic [15:0] w_in,
    output logic [11:0] t_out
);

    // ========================================================================
    // Calcolo del Prodotto Intero: t = B * W
    // ========================================================================
    logic [31:0] t_mult;
    assign t_mult = 32'(b_in) * 32'(w_in);

    // ========================================================================
    // Struttura Condizionale: Combinatoria vs Pipelined
    // ========================================================================
    generate
        if (PIPELINED == 1'b0) begin : gen_combinational
            // ----------------------------------------------------------------
            // Modalità Combinatoria (per architettura ntt_butterfly_single)
            // ----------------------------------------------------------------
            logic [31:0] m_prod;
            logic [15:0] m_val;
            logic [31:0] mq_prod;
            logic [31:0] sum_tmq;
            logic [12:0] u_val;
            logic [11:0] t_reduced;

            // m = (t[15:0] * Q_PRIME) mod 2^16
            assign m_prod    = 32'(t_mult[15:0]) * 32'(Q_PRIME);
            assign m_val     = m_prod[15:0];

            // u = (t + m * Q) >> 16
            assign mq_prod   = 32'(m_val) * 32'(Q);
            assign sum_tmq   = t_mult + mq_prod;
            assign u_val     = sum_tmq[28:16]; // u < 3498, sta comodamente su 13 bit

            // Riduzione finale: T = (u >= Q) ? (u - Q) : u
            assign t_reduced = (u_val >= {1'b0, Q}) ? 12'(u_val - {1'b0, Q}) : u_val[11:0];
            assign t_out     = t_reduced;

        end else begin : gen_pipelined
            // ----------------------------------------------------------------
            // Modalità Pipelined (2 stadi interni per ntt_butterfly_pipeline)
            // ----------------------------------------------------------------
            
            // STAGE 1: Registro del prodotto intero t
            logic [31:0] t_stage1_reg;

            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    t_stage1_reg <= 32'd0;
                end else begin
                    t_stage1_reg <= t_mult;
                end
            end

            // Logica combinatoria intermedia di riduzione a partire da t_stage1_reg
            logic [31:0] m_prod_pipe;
            logic [15:0] m_val_pipe;
            logic [31:0] mq_prod_pipe;
            logic [31:0] sum_tmq_pipe;
            logic [12:0] u_val_pipe;
            logic [11:0] t_reduced_pipe;

            assign m_prod_pipe    = 32'(t_stage1_reg[15:0]) * 32'(Q_PRIME);
            assign m_val_pipe     = m_prod_pipe[15:0];

            assign mq_prod_pipe   = 32'(m_val_pipe) * 32'(Q);
            assign sum_tmq_pipe   = t_stage1_reg + mq_prod_pipe;
            assign u_val_pipe     = sum_tmq_pipe[28:16];

            assign t_reduced_pipe = (u_val_pipe >= {1'b0, Q}) ? 
                                    12'(u_val_pipe - {1'b0, Q}) : u_val_pipe[11:0];

            // STAGE 2: Registro del risultato T
            logic [11:0] t_stage2_reg;

            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    t_stage2_reg <= 12'd0;
                end else begin
                    t_stage2_reg <= t_reduced_pipe;
                end
            end

            assign t_out = t_stage2_reg;

        end
    endgenerate

endmodule