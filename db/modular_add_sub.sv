// ============================================================================
// File:    modular_add_sub.sv
// Module:  modular_add_sub
// Project: ML-KEM NTT Butterfly Accelerator (Course HW Security)
// Author:  Giovanni Del Bianco
// Description:
//   Calcolo deterministico a tempo costante di:
//     U = (A + T) mod 3329
//     V = (A - T) mod 3329
//   Operandi di ingresso e uscita a 12 bit unsigned nell'intervallo [0, 3328].
// ============================================================================

`timescale 1ns / 1ps

module modular_add_sub #(
    parameter logic [11:0] Q = 12'd3329
)(
    input  logic [11:0] a_in,
    input  logic [11:0] t_in,
    output logic [11:0] u_out,
    output logic [11:0] v_out
);

    // ------------------------------------------------------------------------
    // Logica di Addizione Modulare: U = (A + T) mod Q
    // ------------------------------------------------------------------------
    // a_in e t_in sono <= 3328, quindi sum_raw <= 6656 (richiede 13 bit).
    logic [12:0] sum_raw;
    logic [12:0] sum_sub;

    assign sum_raw = a_in + t_in;
    assign sum_sub = sum_raw - {1'b0, Q};

    // Se sum_raw >= Q, prendiamo sum_sub, altrimenti sum_raw
    assign u_out   = (sum_raw >= {1'b0, Q}) ? sum_sub[11:0] : sum_raw[11:0];

    // ------------------------------------------------------------------------
    // Logica di Sottrazione Modulare: V = (A - T) mod Q
    // ------------------------------------------------------------------------
    // Se a_in < t_in, la differenza diretta andrebbe in underflow.
    // Calcoliamo a_in + Q - t_in che è sempre strettamente positivo e < 2*Q.
    logic [11:0] diff_direct;
    logic [12:0] diff_corrected;

    assign diff_direct    = a_in - t_in;
    assign diff_corrected = (a_in + {1'b0, Q}) - t_in;

    // Se a_in >= t_in non c'è underflow; altrimenti sommiamo Q
    assign v_out          = (a_in >= t_in) ? diff_direct : diff_corrected[11:0];

endmodule