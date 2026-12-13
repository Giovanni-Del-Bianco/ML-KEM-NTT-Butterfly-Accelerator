onerror {resume}
quietly WaveActivateNextPane {} 0

add wave -noupdate -divider {CLOCK & RESET}
add wave -noupdate /tb_ntt_butterfly_single/clk
add wave -noupdate /tb_ntt_butterfly_single/rst_n

add wave -noupdate -divider {INPUT INTERFACE}
add wave -noupdate /tb_ntt_butterfly_single/valid_in
add wave -noupdate -radix unsigned /tb_ntt_butterfly_single/A_in
add wave -noupdate -radix unsigned /tb_ntt_butterfly_single/B_in
add wave -noupdate -radix unsigned /tb_ntt_butterfly_single/W_in

add wave -noupdate -divider {INTERNAL MONTGOMERY & REDUCTION}
add wave -noupdate -radix unsigned /tb_ntt_butterfly_single/dut/u_mont_mult/t_mult
add wave -noupdate -radix unsigned /tb_ntt_butterfly_single/dut/u_mont_mult/gen_combinational/m_val
add wave -noupdate -radix unsigned /tb_ntt_butterfly_single/dut/u_mont_mult/gen_combinational/u_val
add wave -noupdate -radix unsigned /tb_ntt_butterfly_single/dut/t_comb

add wave -noupdate -divider {OUTPUT INTERFACE (LATENCY = 1)}
add wave -noupdate /tb_ntt_butterfly_single/valid_out
add wave -noupdate -radix unsigned /tb_ntt_butterfly_single/U_out
add wave -noupdate -radix unsigned /tb_ntt_butterfly_single/V_out

TreeUpdate [SetDefaultTree]
configure wave -namecolwidth 300
configure wave -valuecolwidth 100
configure wave -justifyvalue left
configure wave -signalnamewidth 1
configure wave -timelineunits ns
update