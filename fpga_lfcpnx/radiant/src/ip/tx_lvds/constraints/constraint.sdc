set device "LFCPNX-100"
set device_int "jd5d80"
set package "LFG672"
set package_int "LFG672"
set speed "7_High-Performance_1.0V"
set speed_int "10"
set operation "Industrial"
set family "LFCPNX"
set architecture "jd5d00"
set partnumber "LFCPNX-100-7LFG672I"
set WRAPPER_INST "lscc_fpd_link_tx_inst"
set FAMILY "LFCPNX"
set DEVICE "LFCPNX-100"
set DATA_TYPE "RGB888"
set NUM_PIX_TOTAL 2
set AXI4S "OFF"
set AXI4_TDATA_WIDTH 48
set CPP 3
set BPC 8
set BPP 24
set TD_WD_IN 48
set NUM_TX_CH 2
set FORMAT "VESA"
set NUM_TX_LANE 4
set TX_GEAR 7
set TX_LINE_RATE 200.000000
set PXL_CLK_MHZ 28.571429
set PXL_CLK_PRD 35.000000
set LVDS_CLK_MHZ 28.571429
set LVDS_ECLK_MHZ 100.000000
set LVDS_ECLK_PRD 10.000000
set SYNC_CLK_MHZ 20.000000
set SYNC_CLK_PRD 50.000000
set AXI4L "OFF"
set MISC_ON "ON"
set DEBUG_ON "OFF"
set TEST_DATA "24'h0"
set ACT_WIDTH 1920
set ACT_HEIGHT 1080
set H_FPORCH 88
set H_SYNCWD 44
set H_BPORCH 148
set V_FPORCH 4
set V_SYNCWD 5
set V_BPORCH 36


if { $radiant(stage) == "presyn" } {

if {($FAMILY == "LAV-AT")} {
  set_false_path -from [get_ports rst_n_i]
}

#set_false_path -through [get_pins -hierarchical {*_FABRIC.u_fifo/wp_sync*/*}]

} elseif { $radiant(stage) == "premap" } {
#-------------------------------------------------------------------------------
# Timing Constraints
#----- 

if {($FAMILY == "LAV-AT")} {
  set_false_path -from [get_pins -hierarchical {*ddr_reset*/Q}]
} else {
  if {($radiant(synthesis) =="lse")} {
    set_false_path -from [get_pins -hierarchical {*ddr_reset_d_c.ff_inst/Q}]
  } else {
    set_false_path -from [get_pins -hierarchical {*ddr_reset_d_reg.ff_inst/Q}]
  }
}

if {($AXI4S == "UVSI")} {
  if {($FAMILY != "LAV-AT")} {
      set_false_path -through [get_pins -hierarchical {*_HARD_IP.u_fifo/*.u_fifo/_LIFCL.fifo16K.FIFO16K_MODE_inst/RPRST}]
      set_false_path -through [get_pins -hierarchical {*_HARD_IP.u_fifo/*.u_fifo/_LIFCL.fifo16K.FIFO16K_MODE_inst/RSTW}]
  } else {
      set_false_path -through [get_pins -hierarchical {*_HARD_IP.u_fifo/*/*.u_fifo.FIFO32K_MODE_inst/RPRST}]
      set_false_path -through [get_pins -hierarchical {*_HARD_IP.u_fifo/*/*.u_fifo.FIFO32K_MODE_inst/RSTW}]
  }
}

set_false_path -to [get_pins -hierarchical {*/sync_inst1/*/*dout_cc*/D*}]

if {($FAMILY != "LAV-AT")} {
  set_false_path -to [get_pins -hierarchical */FD1P3DX_preamble.ff_inst/LSR]
} else {
  set_false_path -to [get_pins -hierarchical {*/FD1P3DX_preamble/CD}]
}

if {($FAMILY == "LAV-AT")} {
  set_false_path -to [get_pins -hierarchical {*eclkdiva_inst/RST}]
  set_false_path -to [get_pins -hierarchical {*.oddr71a_inst/RST        \
					      *.oddr71a_data_inst/RST}]
} else {
  set_false_path -to [get_pins -hierarchical {*ECLKDIV_inst/DIVRST}]
  set_false_path -to [get_pins -hierarchical {*.oddr71_clk_inst/RST     \
					      *.oddr71_data_inst/RST}]
}
 
if {($FAMILY == "LAV-AT")} { 
  set_false_path -to [get_pins -hierarchical {*_FABRIC.u_fifo/wrst_rdclk_sync_inst/rst_sync*/PD}]
  if {($radiant(synthesis) == "synpro")} {
	set_false_path -to [get_pins -hierarchical {*_FABRIC.u_fifo/.wp_sync*/*}] 
  } else {
    set_false_path -to [get_pins -hierarchical {*_FABRIC.u_fifo/wp_sync*/*}]
  }
} else { 
  set_false_path -to [get_pins -hierarchical {*_FABRIC.u_fifo/wrst_rdclk_sync_inst/rst_sync*.ff_inst/LSR}]
  if {($radiant(synthesis) == "synpro")} {
    set_false_path -to [get_pins -hierarchical {*_FABRIC.u_fifo/.wp_sync*.ff_inst/LSR}]
  } else {
    set_false_path -to [get_pins -hierarchical {*_FABRIC.u_fifo/wp_sync*.ff_inst/LSR}]
  }
}
 
## Constraints when AXI4-Lite is used
if {($FAMILY != "LAV-AT")} {
  if {($radiant(synthesis) == "synpro" & $AXI4L == "ON")} {
    set_false_path -from [get_pins -hierarchical */_FABRIC.u_fifo/*distmem*.*/DO*] -to [get_pins -hierarchical */_FABRIC.u_fifo/DIST.out_raw*.ff_inst/DF]
  } else {
	set_false_path -from [get_pins -hierarchical */_FABRIC.u_fifo/wr_addr_r_*.ramw_inst/WDO*] -to [get_pins -hierarchical */_FABRIC.u_fifo/DIST.out_raw*.ff_inst/DF]
  }
} else {
  if {($radiant(synthesis) == "synpro" & $AXI4L == "ON")} {
    set_false_path -from [get_pins -hierarchical */_FABRIC.u_fifo/distmem_ram*/DO*]
  } else {
    set_false_path -from [get_pins -hierarchical {*/_FABRIC.u_fifo/*.dpram_inst/DO*}]
  }
}

## Constraints when Nexus HARD_IP is used 
set WR_CLK_PERIOD  [expr {(1000/$PXL_CLK_MHZ)}]
set RD_CLK_PERIOD  [expr {(1000/$PXL_CLK_MHZ)}]

set WR_MAXDLY [expr {$WR_CLK_PERIOD*0.8}]
set RD_MAXDLY [expr {$RD_CLK_PERIOD*0.8}]

if {($FAMILY != "LAV-AT")} {
  set_max_delay -datapath_only -from [get_cells -hierarchical */*.FIFO16K_MODE_inst] -to [get_cells -hierarchical */*.full_r*.*_inst]   $WR_MAXDLY 
  set_max_delay -datapath_only -from [get_cells -hierarchical */*.FIFO16K_MODE_inst] -to [get_cells -hierarchical */*.afull_r*.*_inst]  $WR_MAXDLY 
  set_max_delay -datapath_only -from [get_cells -hierarchical */*.FIFO16K_MODE_inst] -to [get_cells -hierarchical */*.empty_r*.*_inst]  $RD_MAXDLY 
  set_max_delay -datapath_only -from [get_cells -hierarchical */*.FIFO16K_MODE_inst] -to [get_cells -hierarchical */*.aempty_r*.*_inst] $RD_MAXDLY 
  set_false_path -from [get_pins -hierarchical */*.FIFO16K_MODE_inst/EMPTY] -to [get_pins -hierarchical */*.FIFO16K_MODE_inst/EMPTYI] 
  set_false_path -from [get_pins -hierarchical */*.FIFO16K_MODE_inst/FULL] -to [get_pins -hierarchical */*.FIFO16K_MODE_inst/FULLI] 
  
  ## Additional constraints when Output Register is Enabled 
  set_max_delay -datapath_only -from [get_cells -hierarchical */*.empty_r*.*_inst] -to [get_cells -hierarchical */*.empty_sync_r*.*_inst]   $RD_MAXDLY 
  set_max_delay -datapath_only -from [get_cells -hierarchical */*.aempty_r*.*_inst] -to [get_cells -hierarchical */*.aempty_sync_r*.*_inst] $RD_MAXDLY
}

#----- 
} 
