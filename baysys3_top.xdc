# ----------------------------------------------------------------------------
# 1. System Clock
# ----------------------------------------------------------------------------
# Mapped to the 100 MHz oscillator on the Basys 3 board
set_property PACKAGE_PIN W5 [get_ports clk_in1_0]
set_property IOSTANDARD LVCMOS33 [get_ports clk_in1_0]
create_clock -add -name sys_clk_pin -period 10.00 -waveform {0 5} [get_ports clk_in1_0]

# ----------------------------------------------------------------------------
# 2. System Reset
# ----------------------------------------------------------------------------
# Mapped to the Center Push Button (BTN C) to resolve [DRC NSTD-1] and [DRC UCIO-1]
set_property PACKAGE_PIN U18 [get_ports reset_rtl_0]
set_property IOSTANDARD LVCMOS33 [get_ports reset_rtl_0]

# ----------------------------------------------------------------------------
# 3. PWM External Outputs (PMOD Header JC)
# ----------------------------------------------------------------------------
# EPWMxA mapped to PMOD JC Pin 1
set_property PACKAGE_PIN K17 [get_ports EPWMxA_0]
set_property IOSTANDARD LVCMOS33 [get_ports EPWMxA_0]

# EPWMxB mapped to PMOD JC Pin 2
set_property PACKAGE_PIN M18 [get_ports EPWMxB_0]
set_property IOSTANDARD LVCMOS33 [get_ports EPWMxB_0]