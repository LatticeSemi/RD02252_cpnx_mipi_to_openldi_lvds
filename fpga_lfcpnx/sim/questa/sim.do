### =================================================================
### QuestaSim run script - MIPI to OpenLDI/LVDS RD (Lattice Radiant 2026.1)
###
### Usage: open the Radiant-bundled QuestaSim GUI, then in the console:
###    cd <...>/fpga_lfcpnx/sim/questa
###    do sim.do
###
### No absolute install or machine paths are stored here. The Lattice
### simulation libraries are located relative to the running QuestaSim
### install via the MODEL_TECH variable that vsim exports at startup.
###
### The full session (compile, elaboration and testbench messages) is
### captured in simulation.log. The testbench prints
### "### SIMULATION_PASSED ###" or "### SIMULATION_FAILED ###" at the end
### of the run, and "### SIMULATION_FAILED ###" on any checker error; a
### compile or elaboration error also prints "### SIMULATION_FAILED ###".
### =================================================================

set sim_libs [file normalize $env(MODEL_TECH)/../../cae_library/simulation/libs]

transcript file "simulation.log"

### Local work library ###
if {![file exists work]} {
    vlib work
}
vmap work work
vmap ovi_lfcpnx $sim_libs/lfcpnx
vmap pmi_work   $sim_libs/pmi_work

### Compile in two passes:
###  (1) Verilog-2001 testbench + design, WITHOUT -sv. The CSI-2 model uses 'byte'
###      as an identifier, which is a reserved keyword in SystemVerilog, so -sv must
###      not be applied here. -mfcu keeps this pass in one compilation unit so the
###      `define macros in synthesis_directives.v / simulation_directives.v (listed
###      first) propagate to every file that follows.
###  (2) The Radiant 2026.1 upgraded IP, which now emit SystemVerilog (rx_dphy /
###      byte2pix / tx_lvds), compiled WITH -sv. The discontinued i2c_slave IP was
###      replaced by i2c_target (Verilog, uninstantiated in the default config).
if {[catch {
vlog -mfcu \
+incdir+../testbench \
+incdir+../../radiant/src/rtl \
+incdir+../../radiant/src/ip/int_gpll/rtl \
+incdir+../../radiant/src/ip/int_osc/rtl \
+incdir+../../radiant/src/ip/i2c_target/rtl \
../../radiant/src/rtl/synthesis_directives.v \
../testbench/simulation_directives.v \
../../radiant/src/rtl/raw2rgb.v \
../../radiant/src/rtl/rgb2rgb.v \
../../radiant/src/ip/int_gpll/rtl/int_gpll.v \
../../radiant/src/ip/int_osc/rtl/int_osc.v \
../../radiant/src/ip/i2c_target/rtl/i2c_target.v \
../testbench/mipi2lvds_LFCPNX_tb.v \
../../radiant/src/rtl/mipi2lvds_LFCPNX.v

vlog -mfcu -sv \
+incdir+../../radiant/src/ip/rx_dphy/rtl \
+incdir+../../radiant/src/ip/byte2pix/rtl \
+incdir+../../radiant/src/ip/tx_lvds/rtl \
../../radiant/src/ip/rx_dphy/rtl/rx_dphy.sv \
../../radiant/src/ip/byte2pix/rtl/byte2pix.sv \
../../radiant/src/ip/tx_lvds/rtl/tx_lvds.sv
}]} {
    echo "### SIMULATION_FAILED ###"
    return
}

### Elaborate and run (GUI: load waves, run to completion, stay open) ###
if {[catch {vsim -t 1ps -voptargs=+acc -L work -L pmi_work -L ovi_lfcpnx -suppress vsim-7033,vsim-8630,3009,3389 top}]} {
    echo "### SIMULATION_FAILED ###"
    return
}
add wave -r /top/*
run -all
