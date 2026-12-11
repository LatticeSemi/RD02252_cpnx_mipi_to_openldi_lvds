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
set WRAPPER_INST "lscc_byte2pixel_inst"
set FAMILY "LFCPNX"
set RX_TYPE "CSI-2"
set DSI_MODE "NONBURST_PULSES"
set NUM_RX_LANE 4
set RX_GEAR 8
set BYTE_CLK_FREQ 25.000000
set AXI4_RX "OFF"
set SLAVE_DATA_W 56
set NUM_TX_CH_INPUT 2
set NUM_TX_CH 1
set DT "6'h2D"
set DT_OLD "6'h2D"
set PD_BUS_WIDTH 28
set CTRL_POL "POSITIVE"
set VSA 5
set HSA 8
set SYNC_DELAY 5
set SYNC_DELAY_CNTR_W 3
set PIX_CLK_FREQ 28.571700
set AXI4_TX "NATIVE"
set MASTER_ACTDATA_W 30
set MASTER_DATA_W 32
set BYTE_SWAP "OFF"
set BYTE_SWAP_UVSI "OFF"
set UVSI_DATA_TYPE "RAW14"
set CPP 1
set BPC 14
set BPC_RED 1
set BPC_GREEN 1
set BPC_BLUE 1
set TD_WD_OUT 16
set THRESHOLD 4
set PIX_FIFO_DEPTH 16
set PIX_FIFO_ADDR_WIDTH 4
set FIFO_IMPL "HARD_IP"
set WORD_CNT 3360
set DEBUG_EN "OFF"
set REG_INT "OFF"
set NUM_PIXELS 2
set FRAMES_CNT 1
set LINES_CNT 1


if { $radiant(stage) == "presyn" } {

} elseif { $radiant(stage) == "premap" } {
#-------------------------------------------------------------------------------
# Timing Constraints

## Constraints when Nexus HARD_IP is used 
set WR_CLK_PERIOD  [expr {(1000/$BYTE_CLK_FREQ)}]
set RD_CLK_PERIOD  [expr {(1000/$PIX_CLK_FREQ)}]

set WR_MAXDLY [expr {$WR_CLK_PERIOD*0.8}]
set RD_MAXDLY [expr {$RD_CLK_PERIOD*0.8}]

#constraints for lscc_reset_async
set BYTE_CLK_PERIOD  $WR_CLK_PERIOD
set PIX_CLK_PERIOD   $RD_CLK_PERIOD

if {($FAMILY != "LAV-AT" && $FIFO_IMPL == "HARD_IP")} {
  set_max_delay -datapath_only -from [get_cells -hierarchical */*.FIFO16K_MODE_inst] -to [get_cells -hierarchical */*.full_r*.*_inst]   $WR_MAXDLY 
  set_max_delay -datapath_only -from [get_cells -hierarchical */*.FIFO16K_MODE_inst] -to [get_cells -hierarchical */*.afull_r*.*_inst]  $WR_MAXDLY 
  set_max_delay -datapath_only -from [get_cells -hierarchical */*.FIFO16K_MODE_inst] -to [get_cells -hierarchical */*.empty_r*.*_inst]  $RD_MAXDLY 
  set_max_delay -datapath_only -from [get_cells -hierarchical */*.FIFO16K_MODE_inst] -to [get_cells -hierarchical */*.aempty_r*.*_inst] $RD_MAXDLY 
  set_false_path -from [get_pins -hierarchical */*.FIFO16K_MODE_inst/EMPTY] -to [get_pins -hierarchical */*.FIFO16K_MODE_inst/EMPTYI] 
  set_false_path -from [get_pins -hierarchical */*.FIFO16K_MODE_inst/FULL] -to [get_pins -hierarchical */*.FIFO16K_MODE_inst/FULLI] 
}

#constraints for lscc_reset_async
set_max_delay -from [get_pins -hierarchical {*rst_byte_inst/*u_lscc_reset_async/rstn_sync*/Q}] \
              -to   [get_pins -hierarchical {*rst_byte_inst/*u_lscc_reset_async/rstn_sync*/D*}] -datapath_only $BYTE_CLK_PERIOD
set_max_delay -from [get_pins -hierarchical {*rst_pix_inst/*u_lscc_reset_async/rstn_sync*/Q}] \
              -to   [get_pins -hierarchical {*rst_pix_inst/*u_lscc_reset_async/rstn_sync*/D*}] -datapath_only $PIX_CLK_PERIOD

if {($FIFO_IMPL!="HARD_IP")} {
  set_false_path -from [get_pins -hierarchical {*rst_byte_inst/async_reset_mode.u_lscc_reset_async/rstn_sync*/Q}] \
                 -to   [get_pins -hierarchical {*lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*rd_grey_sync_r*/D* \
                                                *lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*rd_addr_r*/D*}]
#--end of soft EBR
}

#----- 
if {($FAMILY != "LAV-AT")} {
  set_false_path -to [get_pins -hierarchical {*rst_byte_inst/*u_lscc_reset_async/rstn_sync*/LSR}]
  set_false_path -to [get_pins -hierarchical {*rst_pix_inst/*u_lscc_reset_async/rstn_sync*/LSR}]

  if {($FIFO_IMPL!="HARD_IP")} {
    set_false_path -from [get_pins -hierarchical {*rst_byte_inst/async_reset_mode.u_lscc_reset_async/rstn_sync*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*wp_sync*_r*/LSR \
                                                  *lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*wrst_rdclk_sync_inst/rst_sync*/LSR}]

    if {($FIFO_IMPL=="LUT")} {
      set_false_path -from [get_pins -hierarchical {*lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*.ramw_inst/WDO*}] \
                     -to   [get_pins -hierarchical {*lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/DIST.out_raw*/DF}]
    }
  #--end of soft EBR
  } else {
    set_false_path -from [get_pins -hierarchical {*rst_byte_inst/async_reset_mode.u_lscc_reset_async/rstn_sync*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_dataconvert/pmi_fifo_dc_inst/*/*/_HARD_IP*/*/*.FIFO16K_MODE_inst/RSTW \
                                                  *lscc_dataconvert/pmi_fifo_dc_inst/*/*/_HARD_IP*/*/*.FIFO16K_MODE_inst/RPRST}]

    if {($AXI4_TX == "UVSI_TX")} {
      set_false_path -from [get_pins -hierarchical {*rst_pix_inst/async_reset_mode.u_lscc_reset_async/rstn_sync*/Q}] \
                     -to   [get_pins -hierarchical {*lscc_uvsi_tx/u_uvsi_fifo/*/*/*/_HARD_IP*/*/*.FIFO16K_MODE_inst/RPRST \
                                                    *lscc_uvsi_tx/u_uvsi_fifo/*/*/*/_HARD_IP*/*/*.FIFO16K_MODE_inst/RSTW}]
    }
  #--end of hard EBR
  }
#--end of Nexus
} else {
  #constraints for lscc_reset_async
  set_false_path -to [get_pins -hierarchical {*rst_byte_inst/*u_lscc_reset_async/rstn_sync*/CD}]
  set_false_path -to [get_pins -hierarchical {*rst_pix_inst/*u_lscc_reset_async/rstn_sync*/CD}]

  if {($FIFO_IMPL!="HARD_IP")} {
    set_false_path -from [get_pins -hierarchical {*rst_byte_inst/async_reset_mode.u_lscc_reset_async/rstn_sync*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*wp_sync*_r*/CD \
                                                  *lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*wrst_rdclk_sync_inst/rst_sync*/PD}]

    if {($FIFO_IMPL=="LUT")} {
      set_false_path -from [get_pins -hierarchical {*lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*.dpram_inst/DO*}] \
                     -to   [get_pins -hierarchical {*lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/DIST.out_raw*/D}]
    } elseif {($FIFO_IMPL=="EBR")} {
      set_false_path -from [get_pins -hierarchical {*rst_byte_inst/async_reset_mode.u_lscc_reset_async/rstn_sync*/Q}] \
                     -to   [get_pins -hierarchical {*lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*/*/*/*_MODE_inst/RST}]

    }
  #--end of soft EBR
  }
#--end of Avant
}


if {(($DT !="6'h2C") && ($DT !="6'h2E") || ($RX_TYPE != "CSI-2")) && ($DT !="6'h2D")} { 
  # multicycle path from wc_pix_sync* to pixcnt_c* and pix_out_cntr* #
  set_multicycle_path -setup -from [get_pins -hierarchical {wc_pix_sync*/Q}] -to [get_pins -hierarchical {pix_out_cntr*/D*}] 7
  set_multicycle_path -hold  -from [get_pins -hierarchical {wc_pix_sync*/Q}] -to [get_pins -hierarchical {pix_out_cntr*/D*}] 6

  # wc_*_r value is already stable when evaluated (read_bgn_c) in pixel clock domain
  set_false_path -from [get_pins -hierarchical {*lscc_activevideo/*wc_a_r*/Q}] \
                 -to   [get_pins -hierarchical {*lscc_activevideo/*wc_rd_a_r*/D*}]
  set_false_path -from [get_pins -hierarchical {*lscc_activevideo/*wc_b_r*/Q}] \
                 -to   [get_pins -hierarchical {*lscc_activevideo/*wc_rd_b_r*/D*}]
  if {($NUM_RX_LANE == 4) && ($RX_GEAR == 16)} {
    set_false_path -from [get_pins -hierarchical {*lscc_activevideo/*wc_c_r*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_activevideo/*wc_rd_c_r*/D*}]
    set_false_path -from [get_pins -hierarchical {*lscc_activevideo/*wc_d_r*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_activevideo/*wc_rd_d_r*/D*}]
  }

  # CDC handled already in the design
  set_false_path -from [get_pins -hierarchical {*lscc_dataconvert/lp_av_stretch*/Q}] \
                 -to   [get_pins -hierarchical {*lscc_dataconvert/active_lp_pix_meta*/D*}]
  set_false_path -from [get_pins -hierarchical {*lscc_dataconvert/payload_en_done*/Q}] \
                 -to   [get_pins -hierarchical {*lscc_dataconvert/payload_done_pix_meta*/D*}]
  
  #--updated for R25.2, due to net not scored in SDC constraints
  if {($FAMILY != "LAV-AT")} {
    set_false_path -from    [get_pins -hierarchical {*lscc_dataconvert/*wc_byte*/Q}] \
                   -to      [get_pins -hierarchical {*lscc_pixcntr/wc_pix_sync*.ff_inst/DF}]
  } else {
    set_false_path -from    [get_pins -hierarchical {*lscc_dataconvert/*wc_byte*/Q}] \
                   -to      [get_pins -hierarchical {*lscc_pixcntr/wc_pix_sync*/D*}]
  }
  
#    set_false_path -through [get_nets -hierarchical {*lscc_pixcntr/wc_byte_w*}] \
#                   -to      [get_pins -hierarchical {*lscc_pixcntr/wc_pix_sync*/D*}]

  if {($RX_TYPE == "CSI-2")} {
    set_false_path -to   [get_pins -hierarchical {*lscc_driver/fifo_almost_full_meta*/D*}]

    set_false_path -from [get_pins -hierarchical {*lscc_dataconvert/active_lp_pix_sync*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_driver/lp_av_fdbk_meta*/D*}]
    set_false_path -from [get_pins -hierarchical {*lscc_dataconvert/payload_done_pix_sync*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_driver/payload_done_fdbk_meta*/D*}]

    set_false_path -from [get_pins -hierarchical {*lscc_byte2pixel_sync/*fv_r*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_byte2pixel_sync/fv_meta*/D*}]

    if {($AXI4_TX == "UVSI_TX")} {
      set_false_path -from [get_pins -hierarchical {*lscc_byte_checker/*fv_byte*/Q}] \
                     -to   [get_pins -hierarchical {*lscc_byte2pixel_sync/fv_meta*/D*}]
    }

  #--end of CSI-2
  } else {
    # DSI
    set_false_path -to   [get_pins -hierarchical {*lscc_dataconvert/fifo_almost_full_meta*/D*}]

    set_false_path -from [get_pins -hierarchical {*lscc_dataconvert/active_lp_pix_sync*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_dataconvert/lp_av_fdbk_meta*/D*}]
    set_false_path -from [get_pins -hierarchical {*lscc_dataconvert/payload_done_pix_sync*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_dataconvert/payload_done_fdbk_meta*/D*}]

    set_false_path -from [get_pins -hierarchical {*lscc_byte2pixel_sync/vsync_start_sync*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_byte2pixel_sync/*p_vsync_start_meta*/D*}]
    set_false_path -from [get_pins -hierarchical {*lscc_byte2pixel_sync/hsync_start_sync*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_byte2pixel_sync/*p_hsync_start_meta*/D*}]

    set_false_path -from [get_pins -hierarchical {*lscc_byte2pixel_sync/*vsync_end_r*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_byte2pixel_sync/*vsync_end_meta*/D*}]
    set_false_path -from [get_pins -hierarchical {*lscc_byte2pixel_sync/*hsync_end_r*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_byte2pixel_sync/*hsync_end_meta*/D*}]

    if {($FAMILY != "LAV-AT")} {
      set_false_path -from [get_pins -hierarchical {*lscc_byte2pixel_sync/*vsync_end_meta*/Q}] \
                     -to   [get_pins -hierarchical {*lscc_byte2pixel_sync/*vsync_end_r*/CE}]
    } else {
      set_false_path -from [get_pins -hierarchical {*lscc_byte2pixel_sync/*vsync_end_meta*/Q}] \
                     -to   [get_pins -hierarchical {*lscc_byte2pixel_sync/*vsync_end_r*/SP}]
    }
	
    #-- included for DSI data types
    if {($FAMILY != "LAV-AT")} {
    set_false_path -from    [get_pins -hierarchical {*lscc_dataconvert/*wc_byte*/Q}] \
                   -to      [get_pins -hierarchical {*lscc_pixcntr/wc_pix_sync*.ff_inst/DF}]
    } else {
    set_false_path -from    [get_pins -hierarchical {*lscc_dataconvert/*wc_byte*/Q}] \
                   -to      [get_pins -hierarchical {*lscc_pixcntr/wc_pix_sync*/D*}]
    }

    # wc_*_r value is already stable when evaluated (read_bgn_c) in pixel clock domain
    set_false_path -from [get_pins -hierarchical {*lscc_dataconvert/*wc_a_r*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_dataconvert/*wc_rd_a_r*/D*}]
    set_false_path -from [get_pins -hierarchical {*lscc_dataconvert/*wc_b_r*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_dataconvert/*wc_rd_b_r*/D*}]
    if {($NUM_RX_LANE == 4) && ($RX_GEAR == 16)} {
      set_false_path -from [get_pins -hierarchical {*lscc_dataconvert/*wc_c_r*/Q}] \
                     -to   [get_pins -hierarchical {*lscc_dataconvert/*wc_rd_c_r*/D*}]
      set_false_path -from [get_pins -hierarchical {*lscc_dataconvert/*wc_d_r*/Q}] \
                     -to   [get_pins -hierarchical {*lscc_dataconvert/*wc_rd_d_r*/D*}]
    }


    if {($DSI_MODE != "BURST")} {
      set_false_path -from [get_pins -hierarchical {*lscc_byte2pixel_sync/*vsync_start_r*/Q}] \
                     -to   [get_pins -hierarchical {*lscc_byte2pixel_sync/*vsync_start_meta*/D*}]

      set_false_path -from [get_pins -hierarchical {*lscc_byte2pixel_sync/*hsync_start_r*/Q}] \
                     -to   [get_pins -hierarchical {*lscc_byte2pixel_sync/*hsync_start_meta*/D*}]
    }

    if {($DSI_MODE == "NONBURST_PULSES")} {
      set_false_path -from [get_pins -hierarchical {*lscc_byte2pixel_sync/vsync_end_sync*/Q}] \
                     -to   [get_pins -hierarchical {*lscc_byte2pixel_sync/*p_vsync_end_meta*/D*}]

      set_false_path -from [get_pins -hierarchical {*lscc_byte2pixel_sync/hsync_end_sync*/Q}] \
                     -to   [get_pins -hierarchical {*lscc_byte2pixel_sync/*p_hsync_end_meta*/D*}]
    }
  #--end of DSI
  }
#--end of if {(($DT !="6'h2C") && ($DT !="6'h2E") || ($RX_TYPE != "CSI-2")) && ($DT !="6'h2D")}
}


# RAW12, RAW16, RAW14
if {((($DT =="6'h2C" )||($DT =="6'h2E")) && ($RX_TYPE == "CSI-2")) || ($DT =="6'h2D")} { 

  set_false_path -to [get_pins -hierarchical {*lscc_dataconvert/almost_full_meta*/D*}]

  set_false_path -from [get_pins -hierarchical {*lscc_dataconvert/lv_stretch*/Q}] \
                 -to   [get_pins -hierarchical {*lscc_dataconvert/lv_meta*/D*}]

  set_false_path -from [get_pins -hierarchical {*lscc_dataconvert/lv_sync*/Q}] \
                 -to   [get_pins -hierarchical {*lscc_dataconvert/lv_fb_meta*/D*}]

  #wc_q already stable when evaluated (lv_sync_p) in pixel clock domain
  set_false_path -from [get_pins -hierarchical {*lscc_dataconvert/wc_q*/Q}] \
                 -to   [get_pins -hierarchical {*lscc_dataconvert/wc_sync*/D*}]

  set_false_path -from [get_pins -hierarchical {*lscc_byte2pixel_sync/*fv_r*/Q}] \
                 -to   [get_pins -hierarchical {*lscc_byte2pixel_sync/fv_meta*/D*}]

  if {($AXI4_TX == "UVSI_TX")} {
    set_false_path -from [get_pins -hierarchical {*lscc_byte_checker/*fv_byte*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_byte2pixel_sync/fv_meta*/D*}]
  }

  if {($FAMILY != "LAV-AT")} {
    if {($FIFO_IMPL!="HARD_IP")} {
      set_false_path -from [get_pins -hierarchical {*lscc_dataconvert/reset_fifo*/Q}] \
                     -to [get_pins -hierarchical {*lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*af_flag_ext_r*/LSR \
                                                  *lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*af_flag_r*/LSR \
                                                  *lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*full_ext_r*/LSR \
                                                  *lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*full_r*/LSR \
                                                  *lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*wr_addr_r*/LSR \
                                                  *lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*wr_addr_arith_r*/LSR \
                                                  *lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*wr_grey_sync_r*/LSR \
                                                  *lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*rp_sync*_r*/LSR}]
    #--end of soft EBR
    } else {
      set_false_path -from [get_pins -hierarchical {*lscc_dataconvert/reset_fifo*/Q}] \
                     -to   [get_pins -hierarchical {*lscc_dataconvert/pmi_fifo_dc_inst/*/*/_HARD_IP*/*/*.FIFO16K_MODE_inst/RSTW}]
    #--end of hard EBR
    }
  #--end of Nexus
  } else {
    if {($FIFO_IMPL!="HARD_IP")} {
      set_false_path -from [get_pins -hierarchical {*lscc_dataconvert/reset_fifo*/Q}] \
                     -to   [get_pins -hierarchical {*lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*af_flag_ext_r*/CD \
                                                    *lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*af_flag_r*/CD \
                                                    *lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*full_ext_r*/CD \
                                                    *lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*full_r*/CD \
                                                    *lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*wr_addr_r*/CD \
                                                    *lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*wr_addr_arith_r*/CD \
                                                    *lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*wr_grey_sync_r*/CD \
                                                    *lscc_dataconvert/pmi_fifo_dc_inst/u_fifo*/fifo_dc*/_FABRIC.u_fifo/*rp_sync*_r*/CD}]
    #--end of soft EBR
    }
  #--end of Avant
  }
#--end of {((($DT =="6'h2C" )||($DT =="6'h2E")) && ($RX_TYPE == "CSI-2")) || ($DT =="6'h2D")}
} 

##-------------------------------------------------------------------------------
## AXI4-Lite Interface constraints
##-------------------------------------------------------------------------------
#--DNG-29853 workaround: issue is gen_pmi string is encrypted, making path unrecognized by Synplify Pro.
#-- using wildcard fixes this, while making sure no other timing path is affected by the wildcard usage.
if {$REG_INT == "AXI4_LITE"} {
  set_false_path -from [get_pins -hierarchical {*rst_csr_inst/async_reset_mode.u_lscc_reset_async/rstn_sync*/Q}] \
                 -to   [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_rdatq/*/*/*/_FABRIC.u_fifo/*rd_prev_r*/D* \
                                                *lscc_axi4lite_inst/gen_axiq.u_axil_wrspq/*/*/*/_FABRIC.u_fifo/*rd_prev_r*/D*}]

  set_false_path -from [get_pins -hierarchical {*rst_axil_inst/async_reset_mode.u_lscc_reset_async/rstn_sync*/Q}] \
                 -to   [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_wdatq/*/*/*/_FABRIC.u_fifo/*rd_prev_r*/D* \
                                                *lscc_axi4lite_inst/gen_axiq.u_axil_awreq/*/*/*/_FABRIC.u_fifo/*rd_prev_r*/D* \
                                                *lscc_axi4lite_inst/gen_axiq.u_axil_arreq/*/*/*/_FABRIC.u_fifo/*rd_prev_r*/D*}]

  if {($FAMILY != "LAV-AT")} {
    set_false_path -from [get_pins -hierarchical {*rst_csr_inst/async_reset_mode.u_lscc_reset_async/rstn_sync*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_rdatq/*/*/*/_FABRIC.u_fifo/*wp_sync*_r*/LSR \
                                                  *lscc_axi4lite_inst/gen_axiq.u_axil_rdatq/*/*/*/_FABRIC.u_fifo/*/rst_sync*/LSR \
                                                  *lscc_axi4lite_inst/gen_axiq.u_axil_wrspq/*/*/*/_FABRIC.u_fifo/*wp_sync*_r*/LSR \
                                                  *lscc_axi4lite_inst/gen_axiq.u_axil_wrspq/*/*/*/_FABRIC.u_fifo/*/rst_sync*/LSR}]
    
    set_false_path -from [get_pins -hierarchical {*rst_axil_inst/async_reset_mode.u_lscc_reset_async/rstn_sync*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_wdatq/*/*/*/_FABRIC.u_fifo/*/rst_sync*/LSR \
                                                  *lscc_axi4lite_inst/gen_axiq.u_axil_wdatq/*/*/*/_FABRIC.u_fifo/*wp_sync*_r*/LSR \
                                                  *lscc_axi4lite_inst/gen_axiq.u_axil_awreq/*/*/*/_FABRIC.u_fifo/*/rst_sync*/LSR \
                                                  *lscc_axi4lite_inst/gen_axiq.u_axil_awreq/*/*/*/_FABRIC.u_fifo/*wp_sync*_r*/LSR \
                                                  *lscc_axi4lite_inst/gen_axiq.u_axil_arreq/*/*/*/_FABRIC.u_fifo/*/rst_sync*/LSR \
                                                  *lscc_axi4lite_inst/gen_axiq.u_axil_arreq/*/*/*/_FABRIC.u_fifo/*wp_sync*_r*/LSR}]
    
    set_false_path -from [get_pins -hierarchical {*rst_axil_inst/async_reset_mode.u_lscc_reset_async/rstn_sync*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_axi4lite_inst/gen_rdlat_gt*.rd_delay*/LSR \
                                                  *lscc_axi4lite_inst/gen_rdlat_gt*.rd_rsvd_delay*/LSR}]
    
    set_false_path -from [get_pins -hierarchical {*rst_csr_inst/async_reset_mode.u_lscc_reset_async/rstn_sync*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_axi4lite_inst/ready_mask_csr_n*/LSR}]
    
    # already handled inside the FIFO IP
    set_false_path -from [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_rdatq/*/*/*/_FABRIC.u_fifo/*.ramw_inst/WDO*}] \
                   -to   [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_rdatq/*/*/*/_FABRIC.u_fifo/DIST.out_raw*/DF}]
    
    set_false_path -from [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_wrspq/*/*/*/_FABRIC.u_fifo/*.ramw_inst/WDO*}] \
                   -to   [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_wrspq/*/*/*/_FABRIC.u_fifo/DIST.out_raw*/DF}]
    
    set_false_path -from [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_arreq/*/*/*/_FABRIC.u_fifo/*.ramw_inst/WDO*}] \
                   -to   [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_arreq/*/*/*/_FABRIC.u_fifo/DIST.out_raw*/DF}]
    
    set_false_path -from [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_wdatq/*/*/*/_FABRIC.u_fifo/*.ramw_inst/WDO*}] \
                   -to   [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_wdatq/*/*/*/_FABRIC.u_fifo/DIST.out_raw*/DF}]
    
    set_false_path -from [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_awreq/*/*/*/_FABRIC.u_fifo/*.ramw_inst/WDO*}] \
                   -to   [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_awreq/*/*/*/_FABRIC.u_fifo/DIST.out_raw*/DF}]
  #--end of Nexus
  } else {
    set_false_path -from [get_pins -hierarchical {*rst_csr_inst/async_reset_mode.u_lscc_reset_async/rstn_sync*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_rdatq/*/*/*/_FABRIC.u_fifo/*wp_sync*_r*/CD \
                                                  *lscc_axi4lite_inst/gen_axiq.u_axil_rdatq/*/*/*/_FABRIC.u_fifo/*/rst_sync*/PD \
                                                  *lscc_axi4lite_inst/gen_axiq.u_axil_wrspq/*/*/*/_FABRIC.u_fifo/*wp_sync*_r*/CD \
                                                  *lscc_axi4lite_inst/gen_axiq.u_axil_wrspq/*/*/*/_FABRIC.u_fifo/*/rst_sync*/PD}]
    
    set_false_path -from [get_pins -hierarchical {*rst_axil_inst/async_reset_mode.u_lscc_reset_async/rstn_sync*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_wdatq/*/*/*/_FABRIC.u_fifo/*/rst_sync*/PD \
                                                  *lscc_axi4lite_inst/gen_axiq.u_axil_wdatq/*/*/*/_FABRIC.u_fifo/*wp_sync*_r*/CD \
                                                  *lscc_axi4lite_inst/gen_axiq.u_axil_awreq/*/*/*/_FABRIC.u_fifo/*/rst_sync*/PD \
                                                  *lscc_axi4lite_inst/gen_axiq.u_axil_awreq/*/*/*/_FABRIC.u_fifo/*wp_sync*_r*/CD \
                                                  *lscc_axi4lite_inst/gen_axiq.u_axil_arreq/*/*/*/_FABRIC.u_fifo/*/rst_sync*/PD \
                                                  *lscc_axi4lite_inst/gen_axiq.u_axil_arreq/*/*/*/_FABRIC.u_fifo/*wp_sync*_r*/PD}]
    
    set_false_path -from [get_pins -hierarchical {*rst_axil_inst/async_reset_mode.u_lscc_reset_async/rstn_sync*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_axi4lite_inst/gen_rdlat_gt*.rd_delay*/CD \
                                                  *lscc_axi4lite_inst/gen_rdlat_gt*.rd_rsvd_delay*/CD}]
    
    set_false_path -from [get_pins -hierarchical {*rst_csr_inst/async_reset_mode.u_lscc_reset_async/rstn_sync*/Q}] \
                   -to   [get_pins -hierarchical {*lscc_axi4lite_inst/ready_mask_csr_n*/CD}]
    
    # already handled inside the FIFO IP
    # Not applied in Avant: DNG-22082
    set_false_path -from [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_rdatq/*/*/*/_FABRIC.u_fifo/*.dpram_inst/DO*}] \
                   -to   [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_rdatq/*/*/*/_FABRIC.u_fifo/DIST.out_raw*/D}]
    
    set_false_path -from [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_wrspq/*/*/*/_FABRIC.u_fifo/*.dpram_inst/DO*}] \
                   -to   [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_wrspq/*/*/*/_FABRIC.u_fifo/DIST.out_raw*/D}]
    
    set_false_path -from [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_arreq/*/*/*/_FABRIC.u_fifo/*.dpram_inst/DO*}] \
                   -to   [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_arreq/*/*/*/_FABRIC.u_fifo/DIST.out_raw*/D}]
    
    set_false_path -from [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_wdatq/*/*/*/_FABRIC.u_fifo/*.dpram_inst/DO*}] \
                   -to   [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_wdatq/*/*/*/_FABRIC.u_fifo/DIST.out_raw*/D}]
    
    set_false_path -from [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_awreq/*/*/*/_FABRIC.u_fifo/*.dpram_inst/DO*}] \
                   -to   [get_pins -hierarchical {*lscc_axi4lite_inst/gen_axiq.u_axil_awreq/*/*/*/_FABRIC.u_fifo/DIST.out_raw*/D}]
  #--end of Avant
  }

#--end of $REG_INT == "AXI4_LITE"
}

#--end of elseif { $radiant(stage) == "premap" }
} 
