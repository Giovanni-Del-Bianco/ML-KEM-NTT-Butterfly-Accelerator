# Clock di riferimento ottimizzato per chiusura su tutti i corner (85C e 0C)
create_clock -name clk -period 15.200 [get_ports {clk}]

derive_clock_uncertainty
set_false_path -from [get_ports {rst_n}]

set_input_delay  -clock clk 0.000 [remove_from_collection [all_inputs] [get_ports {clk rst_n}]]
set_output_delay -clock clk 0.000 [all_outputs]