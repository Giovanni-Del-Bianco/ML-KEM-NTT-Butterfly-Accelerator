// ============================================================================
// File:    tb_ntt_butterfly_pipeline.sv
// Module:  tb_ntt_butterfly_pipeline
// Project: ML-KEM NTT Butterfly Accelerator (Course HW Security)
// Author:  Giovanni Del Bianco
// Description:
//   Self-checking testbench per l'architettura Pipelined a 3 Stadi.
//   Verifica latenza di 3 cicli, allineamento deskew di A, throughput
//   di 1 risultato/ciclo a pipeline piena e gestione di bolle (valid_in = 0).
// ============================================================================

`timescale 1ns / 1ps

module tb_ntt_butterfly_pipeline;

    // Parametri di simulazione
    localparam time         CLK_PERIOD = 10ns; // Clock a 100 MHz
    localparam int          LATENCY    = 3;
    localparam logic [11:0] Q          = 12'd3329;

    // Segnali DUT
    logic        clk;
    logic        rst_n;
    logic        valid_in;
    logic [11:0] A_in;
    logic [11:0] B_in;
    logic [15:0] W_in;
    logic        valid_out;
    logic [11:0] U_out;
    logic [11:0] V_out;

    // Contatori di verifica
    int cycle_cnt   = 0;
    int total_tests = 0;
    int error_cnt   = 0;

    // Struttura per lo Scoreboard FIFO
    typedef struct {
        logic [11:0] a;
        logic [11:0] b;
        logic [15:0] w;
        logic [11:0] t_exp;
        logic [11:0] u_exp;
        logic [11:0] v_exp;
        int          exp_cycle;
    } transaction_t;

    transaction_t scoreboard_q[$];
    transaction_t tr_out;

    // ------------------------------------------------------------------------
    // Istanza del DUT (Architettura 3-Stage Pipelined)
    // ------------------------------------------------------------------------
    ntt_butterfly_pipeline #(
        .Q (Q)
    ) dut (
        .clk       (clk),
        .rst_n     (rst_n),
        .valid_in  (valid_in),
        .A_in      (A_in),
        .B_in      (B_in),
        .W_in      (W_in),
        .valid_out (valid_out),
        .U_out     (U_out),
        .V_out     (V_out)
    );

    // ------------------------------------------------------------------------
    // Istanza del Modulo di Asserzioni (LATENCY = 3)
    // ------------------------------------------------------------------------
    ntt_butterfly_assertions #(
        .LATENCY (LATENCY),
        .Q       (Q)
    ) u_assertions (
        .clk       (clk),
        .rst_n     (rst_n),
        .valid_in  (valid_in),
        .A_in      (A_in),
        .B_in      (B_in),
        .W_in      (W_in),
        .valid_out (valid_out),
        .U_out     (U_out),
        .V_out     (V_out)
    );

    // ------------------------------------------------------------------------
    // Generatore di Clock e Contatore di Cicli
    // ------------------------------------------------------------------------
    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD / 2) clk = ~clk;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) cycle_cnt <= 0;
        else        cycle_cnt <= cycle_cnt + 1;
    end

    // ------------------------------------------------------------------------
    // Monitor & Checker: verifica l'uscita ad ogni ciclo in cui valid_out == 1
    // ------------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst_n && valid_out) begin
            if (scoreboard_q.size() == 0) begin
                $error("[Pipeline TB] valid_out asserito ma nessuna transazione attesa in coda!");
                error_cnt = error_cnt + 1;
            end else begin
                tr_out = scoreboard_q.pop_front();
                total_tests = total_tests + 1;

                // Verifica esatta della latenza di 3 cicli di clock
                if (cycle_cnt !== tr_out.exp_cycle) begin
                    $error("[Pipeline TB] Errore di Latenza al ciclo %0d (atteso ciclo %0d)",
                           cycle_cnt, tr_out.exp_cycle);
                    error_cnt = error_cnt + 1;
                end

                // Confronto dei risultati U_out e V_out col Golden Model Python
                if (U_out !== tr_out.u_exp || V_out !== tr_out.v_exp) begin
                    $error("[Pipeline TB] MISMATCH! A=%03x B=%03x W=%04x | HW: U=%03x V=%03x | EXP: U=%03x V=%03x",
                           tr_out.a, tr_out.b, tr_out.w, U_out, V_out, tr_out.u_exp, tr_out.v_exp);
                    error_cnt = error_cnt + 1;
                end
            end
        end
    end

    // ------------------------------------------------------------------------
    // Task per leggere un file .tv e iniettare i vettori nella Pipeline
    // ------------------------------------------------------------------------
    task automatic run_vector_suite(input string tv_name, input bit insert_gaps);
        int fd, status;
        string path1, path2;
        logic [11:0] a_val, b_val, t_val, u_val, v_val;
        logic [15:0] w_val;
        int gap_counter;
        transaction_t tr_in;

        gap_counter = 0;

        path1 = {"tv/", tv_name};
        path2 = {"../modelsim/tv/", tv_name};
        fd = $fopen(path1, "r");
        if (fd == 0) fd = $fopen(path2, "r");
        if (fd == 0) begin
            $fatal(1, "[Pipeline TB] Impossibile aprire il file di test vector: %s", tv_name);
        end

        $display("[Pipeline TB] Avvio suite %-12s (insert_gaps = %0b)...", tv_name, insert_gaps);

        while (!$feof(fd)) begin
            status = $fscanf(fd, "%h %h %h %h %h %h\n", a_val, b_val, w_val, t_val, u_val, v_val);
            if (status == 6) begin
                @(posedge clk);
                valid_in <= 1'b1;
                A_in     <= a_val;
                B_in     <= b_val;
                W_in     <= w_val;

                // Popola la struct e la inserisce nella coda dello scoreboard
                tr_in.a         = a_val;
                tr_in.b         = b_val;
                tr_in.w         = w_val;
                tr_in.t_exp     = t_val;
                tr_in.u_exp     = u_val;
                tr_in.v_exp     = v_val;
                tr_in.exp_cycle = cycle_cnt + 1 + LATENCY;
                scoreboard_q.push_back(tr_in);

                // Se insert_gaps == 1, inserisce bolle di 1 o 2 cicli nella pipeline
                gap_counter = gap_counter + 1;
                if (insert_gaps) begin
                    if (gap_counter % 3 == 0) begin
                        @(posedge clk);
                        valid_in <= 1'b0;
                        A_in     <= 12'd0;
                        B_in     <= 12'd0;
                        W_in     <= 16'd0;
                    end else if (gap_counter % 5 == 0) begin
                        repeat (2) begin
                            @(posedge clk);
                            valid_in <= 1'b0;
                            A_in     <= 12'd0;
                            B_in     <= 12'd0;
                            W_in     <= 16'd0;
                        end
                    end
                end
            end
        end

        @(posedge clk);
        valid_in <= 1'b0;
        A_in     <= 12'd0;
        B_in     <= 12'd0;
        W_in     <= 16'd0;

        $fclose(fd);
        // Attende che gli ultimi 3 stadi della pipeline vengano svuotati
        repeat (LATENCY + 4) @(posedge clk);
    endtask

    // ------------------------------------------------------------------------
    // Sequenza Principale di Test
    // ------------------------------------------------------------------------
    initial begin
        $display("================================================================");
        $display(" AVVIO SIMULAZIONE: NTT BUTTERFLY 3-STAGE PIPELINED");
        $display("================================================================");

        rst_n    = 1'b0;
        valid_in = 1'b0;
        A_in     = 12'd0;
        B_in     = 12'd0;
        W_in     = 16'd0;

        repeat (5) @(posedge clk);
        rst_n = 1'b1;
        repeat (2) @(posedge clk);

        // Fase 1: Stream continuo back-to-back (Pipeline piena, 1 risultato/ciclo)
        run_vector_suite("basic.tv",    1'b0);
        run_vector_suite("boundary.tv", 1'b0);
        run_vector_suite("random.tv",   1'b0);

        // Fase 2: Stream intermittente con bolle di 1 e 2 cicli (verifica valid_stage1/2)
        run_vector_suite("basic.tv",    1'b1);
        run_vector_suite("boundary.tv", 1'b1);

        // Verifica finale
        $display("================================================================");
        $display(" RISULTATO FINALE 3-STAGE PIPELINE:");
        $display("   Transazioni verificate : %0d", total_tests);
        $display("   Errori rilevati        : %0d", error_cnt);
        if (error_cnt == 0 && scoreboard_q.size() == 0)
            $display("   STATUS                 : PASS (100%% Equivalenza col Golden Model)");
        else
            $display("   STATUS                 : FAIL");
        $display("================================================================");

        $stop;
    end

endmodule