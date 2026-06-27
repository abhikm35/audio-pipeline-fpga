## ============================================================
## Basys 3 + Pmod I2S2 on JA Header
## Full ADC -> FPGA -> DAC DSP design
##
## Top-level ports expected:
##   clk
##   btnC
##   sw[4:0]
##   uart_rx
##
##   pmod_dac_mclk
##   pmod_dac_bclk
##   pmod_dac_lrclk
##   pmod_dac_sdin
##
##   pmod_adc_mclk
##   pmod_adc_bclk
##   pmod_adc_lrclk
##   pmod_adc_sdout
## ============================================================


## ============================================================
## Basys 3 100 MHz Clock
## ============================================================

set_property PACKAGE_PIN W5 [get_ports clk]
set_property IOSTANDARD LVCMOS33 [get_ports clk]
create_clock -period 10.000 -name sys_clk_pin -waveform {0.000 5.000} -add [get_ports clk]


## ============================================================
## Basys 3 Center Button
## btnC used as active-high reset
## ============================================================

set_property PACKAGE_PIN U18 [get_ports btnC]
set_property IOSTANDARD LVCMOS33 [get_ports btnC]


## ============================================================
## Basys 3 USB-UART RX
##
## PC sends serial data through the Basys 3 USB-UART bridge.
##
## Basys 3 UART directions:
##   B18 = RsRx = FPGA receives from PC
##   A18 = RsTx = FPGA transmits to PC
##
## Current design only receives UART data, so only B18 is used.
## ============================================================

set_property PACKAGE_PIN B18 [get_ports uart_rx]
set_property IOSTANDARD LVCMOS33 [get_ports uart_rx]


## ============================================================
## Basys 3 Switches
##
## DSP control layout:
##
##   sw[4:2] = DSP mode select
##   sw[1:0] = DSP parameter / strength
##
## DSP modes:
##   sw[4:2] = 000 -> bypass
##   sw[4:2] = 001 -> low-pass
##   sw[4:2] = 010 -> high-pass
##   sw[4:2] = 011 -> distortion
##   sw[4:2] = 100 -> tremolo
##   sw[4:2] = 101 -> coefficient FIR
##
## Distortion strength:
##   sw[1:0] = 00 -> light
##   sw[1:0] = 01 -> medium
##   sw[1:0] = 10 -> heavy
##   sw[1:0] = 11 -> extreme
##
## Tremolo speed:
##   sw[1:0] = 00 -> slow
##   sw[1:0] = 01 -> medium
##   sw[1:0] = 10 -> fast
##   sw[1:0] = 11 -> very fast
## ============================================================

## SW0
set_property PACKAGE_PIN V17 [get_ports {sw[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {sw[0]}]

## SW1
set_property PACKAGE_PIN V16 [get_ports {sw[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {sw[1]}]

## SW2
set_property PACKAGE_PIN W16 [get_ports {sw[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {sw[2]}]

## SW3
set_property PACKAGE_PIN W17 [get_ports {sw[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {sw[3]}]

## SW4
set_property PACKAGE_PIN W15 [get_ports {sw[4]}]
set_property IOSTANDARD LVCMOS33 [get_ports {sw[4]}]


## ============================================================
## Basys 3 JA header FPGA pin mapping
##
## JA1  -> J1
## JA2  -> L2
## JA3  -> J2
## JA4  -> G2
## JA7  -> H1
## JA8  -> K2
## JA9  -> H2
## JA10 -> G3
##
## Pmod I2S2 DAC side:
##   JA1  -> DAC MCLK
##   JA2  -> DAC LRCK
##   JA3  -> DAC SCLK/BCLK
##   JA4  -> DAC SDIN
##
## Pmod I2S2 ADC side:
##   JA7  -> ADC MCLK
##   JA8  -> ADC LRCK
##   JA9  -> ADC SCLK/BCLK
##   JA10 -> ADC SDOUT
## ============================================================


## ============================================================
## DAC side of Pmod I2S2
## ============================================================

## JA1 -> DAC MCLK
set_property PACKAGE_PIN J1 [get_ports pmod_dac_mclk]
set_property IOSTANDARD LVCMOS33 [get_ports pmod_dac_mclk]

## JA2 -> DAC LRCLK / LRCK
set_property PACKAGE_PIN L2 [get_ports pmod_dac_lrclk]
set_property IOSTANDARD LVCMOS33 [get_ports pmod_dac_lrclk]

## JA3 -> DAC BCLK / SCLK
set_property PACKAGE_PIN J2 [get_ports pmod_dac_bclk]
set_property IOSTANDARD LVCMOS33 [get_ports pmod_dac_bclk]

## JA4 -> DAC SDIN
set_property PACKAGE_PIN G2 [get_ports pmod_dac_sdin]
set_property IOSTANDARD LVCMOS33 [get_ports pmod_dac_sdin]


## ============================================================
## ADC side of Pmod I2S2
## ============================================================

## JA7 -> ADC MCLK
set_property PACKAGE_PIN H1 [get_ports pmod_adc_mclk]
set_property IOSTANDARD LVCMOS33 [get_ports pmod_adc_mclk]

## JA8 -> ADC LRCLK / LRCK
set_property PACKAGE_PIN K2 [get_ports pmod_adc_lrclk]
set_property IOSTANDARD LVCMOS33 [get_ports pmod_adc_lrclk]

## JA9 -> ADC BCLK / SCLK
set_property PACKAGE_PIN H2 [get_ports pmod_adc_bclk]
set_property IOSTANDARD LVCMOS33 [get_ports pmod_adc_bclk]

## JA10 -> ADC SDOUT
set_property PACKAGE_PIN G3 [get_ports pmod_adc_sdout]
set_property IOSTANDARD LVCMOS33 [get_ports pmod_adc_sdout]

create_debug_core u_ila_0 ila
set_property ALL_PROBE_SAME_MU true [get_debug_cores u_ila_0]
set_property ALL_PROBE_SAME_MU_CNT 1 [get_debug_cores u_ila_0]
set_property C_ADV_TRIGGER false [get_debug_cores u_ila_0]
set_property C_DATA_DEPTH 32768 [get_debug_cores u_ila_0]
set_property C_EN_STRG_QUAL false [get_debug_cores u_ila_0]
set_property C_INPUT_PIPE_STAGES 0 [get_debug_cores u_ila_0]
set_property C_TRIGIN_EN false [get_debug_cores u_ila_0]
set_property C_TRIGOUT_EN false [get_debug_cores u_ila_0]
set_property port_width 1 [get_debug_ports u_ila_0/clk]
connect_debug_port u_ila_0/clk [get_nets [list clk_IBUF_BUFG]]
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe0]
set_property port_width 8 [get_debug_ports u_ila_0/probe0]
connect_debug_port u_ila_0/probe0 [get_nets [list {uart_rx_data[0]} {uart_rx_data[1]} {uart_rx_data[2]} {uart_rx_data[3]} {uart_rx_data[4]} {uart_rx_data[5]} {uart_rx_data[6]} {uart_rx_data[7]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe1]
set_property port_width 1 [get_debug_ports u_ila_0/probe1]
connect_debug_port u_ila_0/probe1 [get_nets [list uart_rx_dbg]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe2]
set_property port_width 1 [get_debug_ports u_ila_0/probe2]
connect_debug_port u_ila_0/probe2 [get_nets [list uart_rx_valid]]
set_property C_CLK_INPUT_FREQ_HZ 300000000 [get_debug_cores dbg_hub]
set_property C_ENABLE_CLK_DIVIDER false [get_debug_cores dbg_hub]
set_property C_USER_SCAN_CHAIN 1 [get_debug_cores dbg_hub]
connect_debug_port dbg_hub/clk [get_nets clk_IBUF_BUFG]
