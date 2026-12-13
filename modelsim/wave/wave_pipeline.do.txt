onerror {resume}
quietly WaveActivateNextPane {} 0

add wave -noupdate -divider {CLOCK & RESET}
add wave -noupdate /tb_ntt_butterfly_pipeline/clk
add wave -noupdate /tb_ntt_butterfly_pipeline/rst_n

add wave -noupdate -divider {INPUT INTERFACE (STAGE 0)}
add wave -noupdate /tb_ntt_butterfly_pipeline/valid_in
add wave -noupdate -radix unsigned /tb_ntt_butterfly_pipeline/A_in
add wave -noupdate -radix unsigned /tb_ntt_butterfly_pipeline/B_in
add wave -noupdate -radix unsigned /tb_ntt_butterfly_pipeline/W_in

add wave -noupdate -divider {STAGE 1: MULTIPLICATION & DESKEW}
add wave -noupdate /tb_ntt_butterfly_pipeline/dut/valid_stage1_reg
add wave -noupdate -radix unsigned /tb_ntt_butterfly_pipeline/dut/a_stage1_reg
add wave -noupdate -radix unsigned /tb_ntt_butterfly_pipeline/dut/u_mont_mult/gen_pipelined/t_stage1_reg

add wave -noupdate -divider {STAGE 2: MONTGOMERY REDUCTION}
add wave -noupdate /tb_ntt_butterfly_pipeline/dut/valid_stage2_reg
add wave -noupdate -radix unsigned /tb_ntt_butterfly_pipeline/dut/a_stage2_reg
add wave -noupdate -radix unsigned /tb_ntt_butterfly_pipeline/dut/u_mont_mult/gen_pipelined/m_val_pipe
add wave -noupdate -radix unsigned /tb_ntt_butterfly_pipeline/dut/u_mont_mult/gen_pipelined/u_val_pipe
add wave -noupdate -radix unsigned /tb_ntt_butterfly_pipeline/dut/t_stage2

add wave -noupdate -divider {STAGE 3: OUTPUT INTERFACE (LATENCY = 3)}
add wave -noupdate /tb_ntt_butterfly_pipeline/valid_out
add wave -noupdate -radix unsigned /tb_ntt_butterfly_pipeline/U_out
add wave -noupdate -radix unsigned /tb_ntt_butterfly_pipeline/V_out

TreeUpdate [SetDefaultTree]
configure wave -namecolwidth 310
configure wave -valuecolwidth 100
configure wave -justifyvalue left
configure wave -signalnamewidth 1
configure wave -timelineunits ns
update