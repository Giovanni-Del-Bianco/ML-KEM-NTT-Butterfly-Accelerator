// ============================================================================
// File:    assertions.sv
// Module:  ntt_butterfly_assertions
// Project: ML-KEM NTT Butterfly Accelerator (Course HW Security)
// Author:  Giovanni Del Bianco
// Description:
//   Modulo di verifica basato su asserzioni per il controllo dei requisiti
//   di interfaccia, latenza deterministica e range degli operandi [0, 3328].
// ============================================================================

`timescale 1ns / 1ps

module ntt_butterfly_assertions #(
    parameter int          LATENCY = 1,
    parameter logic [11:0] Q       = 12'd3329
)(
    input logic        clk,
    input logic        rst_n,
    input logic        valid_in,
    input logic [11:0] A_in,
    input logic [11:0] B_in,
    input logic [15:0] W_in,
    input logic        valid_out,
    input logic [11:0] U_out,
    input logic [11:0] V_out
);

    // ------------------------------------------------------------------------
    // Shift Register di riferimento per tracciare la propagazione di valid_in
    // ------------------------------------------------------------------------
    logic [LATENCY-1:0] valid_pipe;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            valid_pipe <= '0;
        end else begin
            if (LATENCY == 1) begin
                valid_pipe[0] <= valid_in;
            end else begin
                valid_pipe <= {valid_pipe[LATENCY-2:0], valid_in};
            end
        end
    end

    // ------------------------------------------------------------------------
    // Controlli di Asserzione su ogni fronte di salita del clock
    // ------------------------------------------------------------------------
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            // Durante il reset attivo basso, valid_out deve essere 0
            assert (valid_out === 1'b0)
                else $error("[ASSERTION FAILED] valid_out non azzerato durante il reset!");
        end else begin
            // 1. Quando valid_in = 1, gli ingressi devono essere noti (non X/Z) e < Q
            if (valid_in === 1'b1) begin
                assert (!$isunknown({A_in, B_in, W_in}))
                    else $error("[ASSERTION FAILED] Ingressi X/Z con valid_in = 1!");

                assert (A_in < Q && B_in < Q && W_in < {4'd0, Q})
                    else $error("[ASSERTION FAILED] Operandi di ingresso fuori range [0, 3328]: A=%0d, B=%0d, W=%0d",
                                A_in, B_in, W_in);
            end

            // 2. Latenza deterministica: valid_out deve coincidere con valid_in ritardato di LATENCY cicli
            assert (valid_out === valid_pipe[LATENCY-1])
                else $error("[ASSERTION FAILED] Violazione di latenza! valid_out=%b, atteso=%b (LATENCY=%0d)",
                            valid_out, valid_pipe[LATENCY-1], LATENCY);

            // 3. Quando valid_out = 1, le uscite devono essere stabili/note e nel range [0, 3328]
            if (valid_out === 1'b1) begin
                assert (!$isunknown({U_out, V_out}))
                    else $error("[ASSERTION FAILED] Uscite U_out/V_out contengono X/Z con valid_out = 1!");

                assert (U_out < Q && V_out < Q)
                    else $error("[ASSERTION FAILED] Uscite fuori range [0, 3328]: U_out=%0d, V_out=%0d",
                                U_out, V_out);
            end
        end
    end

endmodule
