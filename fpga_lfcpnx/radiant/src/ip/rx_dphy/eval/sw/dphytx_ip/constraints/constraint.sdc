set device "LAV-AT-E70"
set device_int "ap6a400ce"
set package "LFG1156"
set package_int "LFG1156"
set speed "3"
set speed_int "3"
set operation "Commercial"
set family "LAV-AT"
set architecture "ap6a00b"
set partnumber "LAV-AT-E70-3LFG1156C"
set WRAPPER_INST "lscc_dphy_tx_inst"
set FAMILY "LAV-AT"
set DEVICE "LAV-AT-E70"
set TX_INTF "CSI2"
set DPHY_IP "LATTICE"
set NUM_TX_LANE 4
set GEAR 8
set DAT_INTLVD "OFF"
set CIL_BYPASS "CIL_BYPASSED"
set PKT_FORMAT "ON"
set PKTHDR_FIFO_IMPL "HARD_IP"
set LMMI "ON"
set CSRCMD_IMPL "SYNC"
set FREQ_CHANGE_TEST "OFF"
set AXI4 "OFF"
set PERIODIC_SKEWCAL "OFF"
set FRAME_CNT_ENABLE "OFF"
set FRAME_CNT_VAL 2
set LINE_CNT_ENABLE "OFF"
set VCX_EN "OFF"
set EOTP_ENABLE "OFF"
set LPTXESC "DISABLE"
set BTA "DISABLE"
set BYTE_ESC_CLOCKS "ASYNC"
set TX_LINE_RATE_PER_LANE 800.000000
set DELAYB_DEL_VALUE "50"
set DELAYB_COARSE_DELAY "0NS"
set CLK_MODE "HS_ONLY"
set MAN_HSCLKCTRL_EN "OFF"
set CTRL_CLK_EN "ON"
set PLL_MODE "EXTERNAL"
set ECLK_SCLK_ENABLE "ON"
set BYTERST_MODE "SYNC"
set REF_CLOCK_FREQ 100.000000
set HSEL "DISABLED"
set CN "11000"
set CM "10000000"
set CO "001"
set TST "1001"
set RSEL "01"
set N 4
set M 64
set O 2
set BYTE_CLK_FREQ 100.000000
set TINIT_COUNT "ON"
set TINIT_VALUE 1000
set MISC_ON "ON"
set T_LPX 6
set T_DATPREP 5
set T_SKEWCAL_HSZERO 10
set T_DAT_HSZERO 13
set T_DATTRAIL 9
set T_DATEXIT 12
set T_CLKPREP 4
set T_CLK_HSZERO 28
set T_CLKPRE 0
set T_CLKPOST 14
set T_CLKTRAIL 7
set T_CLKEXIT 12
set T_SKEWCAL_INIT 4097
set T_SKEWCAL_PERIOD 129


if { $radiant(stage) == "presyn" } {
  if {$CIL_BYPASS == "CIL_ENABLED" } {
    set_false_path -through [get_pins {lscc_dphy_tx_inst/u_lscc_dphy_tx_core/GEN_PKT_FORMAT_ON.CIL_PKT_FORMAT.lscc_cil_pkt_formatter_u1/INTERNAL_FIFO.u_pmi_fifo/Reset}]
  }

  if {$CIL_BYPASS == "CIL_BYPASSED" && $TX_INTF=="DSI" && $PKT_FORMAT == "ON"} {
    set_false_path -through [get_pins {lscc_dphy_tx_inst/u_lscc_dphy_tx_core/GEN_PKT_FORMAT_ON.NOCIL_PKT_FORMAT.u_lscc_pkt_formatter/DSI_FORMAT_DATA.*.u_lscc_pkt_header_dsi_*lane/u_pmi_fifo/Reset}]
  }

  if {($DPHY_IP == "LATTICE")} {
    if {$ECLK_SCLK_ENABLE == "ON"} {
      if {($FAMILY == "LAV-AT")} {
        set_false_path -through [get_pins -hierarchical {lscc_dphy_tx_inst/u_lscc_dphy_tx_core/u_mipi_wrapper_tx/AVANT_SOFT_IP.u_lscc_mipi_dphy_soft_tx/ECLK_ON.u_eclkdiv_4data/RST}]
      } else {
        set_false_path -through [get_pins -hierarchical {lscc_dphy_tx_inst/u_lscc_dphy_tx_core/u_mipi_wrapper_tx/LATTICE_SOFT_IP.u_lscc_mipi_dphy_soft_tx/ECLK_ON.u_eclkdiv_4data/DIVRST}]
      }
    }

    if {($FAMILY == "LAV-AT")} {
      set_false_path -through [get_pins -hierarchical {lscc_dphy_tx_inst/u_lscc_dphy_tx_core/u_mipi_wrapper_tx/AVANT_SOFT_IP.u_lscc_mipi_dphy_soft_tx/u_clk_serializer/RST}]
      set_false_path -through [get_pins -hierarchical {lscc_dphy_tx_inst/u_lscc_dphy_tx_core/u_mipi_wrapper_tx/AVANT_SOFT_IP.u_lscc_mipi_dphy_soft_tx/DATA_LINES[*].u_data_serializer/RST}]
    } else {
      set_false_path -through [get_pins -hierarchical {lscc_dphy_tx_inst/u_lscc_dphy_tx_core/u_mipi_wrapper_tx/LATTICE_SOFT_IP.u_lscc_mipi_dphy_soft_tx/u_clk_serializer/RST}]
      set_false_path -through [get_pins -hierarchical {lscc_dphy_tx_inst/u_lscc_dphy_tx_core/u_mipi_wrapper_tx/LATTICE_SOFT_IP.u_lscc_mipi_dphy_soft_tx/DATA_LINES[*].u_data_serializer/RST}]
    }

  }

} elseif { $radiant(stage) == "premap" } {
#-- Notes:
#   LMMI and byte clock relationship is treated as asynchronous by the IP. 
#   You can set clock groups constraint if they are also treated as 
#   asynchronous outside the IP.
#   Sample constraint: 
# if {$LMMI == "ON"} {
#   set_clock_groups -group [get_clocks lmmi_clk_i ]  \
#                    -group [get_clocks byte_clk] \
#                    -asynchronous
# }
#
#   You can also set reference clock and byte clock relationship if 
#   if they are asynchronous : 
#   Sample constraint: 
# set_clock_groups -asynchronous -group [get_clocks ref_clk_i]  \
#                                 -group [get_clocks clk_byte]
# 
#   Sample constraint if byteclock frequency is a multiple of the refclk :
# set_multicycle_path -setup -rise_from [get_clocks clk_byte] -rise_to [get_clocks ref_clk_i] 2
# set_multicycle_path -hold  -rise_from [get_clocks clk_byte] -rise_to [get_clocks ref_clk_i] 1
#--

if {($CIL_BYPASS == "CIL_ENABLED" || $TX_INTF=="DSI") && $PKT_FORMAT == "ON" &&  ($FAMILY != "LAV-AT")} {
  if {$PKTHDR_FIFO_IMPL == "HARD_IP"} {
    set_false_path -to [get_pins -hierarchical {*/_HARD_IP*/*/*.FIFO16K_MODE_inst/RSTW \
                                                */_HARD_IP*/*/*.FIFO16K_MODE_inst/RPRST}]
  }
}

if {($DPHY_IP == "MIXEL")} {
  set_false_path -from [get_pins -hierarchical {hs_clk_en_q*/Q}] \
                 -to   [get_pins -hierarchical {hs_clk_en_r*/D*}]

  if {$PKT_FORMAT == "ON"} {
    if {$CLK_MODE == "HS_ONLY"} {

      if {$CIL_BYPASS == "CIL_ENABLED"} {
        set_false_path -from [get_pins -hierarchical {*hs_clk_en_request_r*.ff_inst/Q }] \
                       -to   [get_pins -hierarchical {prepare_pass_r*.ff_inst/D* \
                                                      prepare_pass_r*.ff_inst/CE \
                                                      hs_clk_cil_ready_r*.ff_inst/DF \
                                                      hs_clk_cil_ready_r*.ff_inst/CE}]
      }
    } else {
      if {$CIL_BYPASS == "CIL_ENABLED"} {
        set_false_path -from [get_pins -hierarchical {*hs_clk_en_request_r.ff_inst/Q }] \
                       -to   [get_pins -hierarchical {prepare_pass_r*.ff_inst/DF \
                                                      prepare_pass_r*.ff_inst/CE \
                                                      hs_clk_cil_ready_r*.ff_inst/DF \
                                                      hs_clk_cil_ready_r*.ff_inst/CE}]

        if {$radiant(synthesis) == "lse"} {
          set_false_path -through [get_nets -hierarchical {*hs_clk_cil_ready*}] \
                         -to      [get_pins -hierarchical {*lscc_cil_pkt_formatter_u1/pkt_state_r*/DF}]
        }
      }
    }

    if {$CIL_BYPASS == "CIL_ENABLED"} {
      set_false_path -from [get_pins -hierarchical {hs_clk_cil_ready_r.ff_inst/Q}] \
                     -to   [get_pins -hierarchical {*pkt_state_r*.ff_inst/DF}]
					 
      set_false_path -from [get_pins -hierarchical {hs_clk_cil_ready_r.ff_inst/Q}] \
                     -to   [get_pins -hierarchical {*fifo_rd_en_r*.ff_inst/DF}]
					 
      if {$LMMI == "ON"} {
					   
        set_false_path -from [get_cells -hierarchical {*EXTRA_LMMI.u_csr*}] \
                       -to   [get_cells -hierarchical {*GEN_PKT_FORMAT_ON.CIL_PKT_FORMAT.lscc_cil_pkt_formatter_u1/u_lscc_crc16*}]
					   
        set_false_path -from [get_pins -hierarchical {*u_csr/dphy_numlane_r*.ff_inst/Q}] \
                       -to   [get_pins -hierarchical {*u_lscc_crc16*/*reverse_crc*.ff_inst/DF}]
					   
        set_false_path -from [get_cells -hierarchical {*EXTRA_LMMI.u_csr*}] \
                       -to   [get_cells -hierarchical {*GEN_PKT_FORMAT_ON.CIL_PKT_FORMAT.lscc_cil_pkt_formatter_u1/INTERNAL_FIFO.u_pmi_fifo*}]
      }
    }
  }
}

if {($DPHY_IP == "LATTICE")} {

  if {($FAMILY == "LAV-AT")} {					  
	set_false_path -from [get_pins -hierarchical {*cs_gddr_sync*/Q}]   \
	               -to   [get_pins -hierarchical {*u_synclk2byte_rst/lscc_reset_inst/*}]

	set_false_path -from [get_pins -hierarchical {hs_clk_en_q*/Q}] \
                       -to   [get_pins -hierarchical {hs_clk_en_r*/D}]
				   
    if {$ECLK_SCLK_ENABLE == "ON"} {
      set_false_path -from [get_pins -hierarchical {*cs_gddr_sync*/Q}]   \
                     -to   [get_pins -hierarchical {*u_lscc_lp_hs_dly_ctrl/tinit_done_r*/D    \
                                                    *lp_tx_clk_n_q*/D   \
                                                    *lp_tx_clk_p_q*/D   \
                                                    *lp_tx_data_n_q*/D  \
                                                    *lp_tx_data_p_q*/D  \
                                                    *lp_tx_data_en_q*/D}]

      set_false_path -from [get_pins -hierarchical {*cs_gddr_sync*/Q}] \
                     -to   [get_pins -hierarchical {*u_lscc_lp_hs_dly_ctrl/clk_counter_r*/D \
                                                    *u_lscc_lp_hs_dly_ctrl/clk_curstate_r*/D}]

      if {$TX_LINE_RATE_PER_LANE > 1500} {
        set_false_path -from [get_pins -hierarchical {*cs_gddr_sync*/Q}] \
                       -to   [get_pins -hierarchical {*u_lscc_lp_hs_dly_ctrl/skewcal_init_r*/SP* \
                                                      *u_lscc_lp_hs_dly_ctrl/skewcal_init_en_r*/D \
                                                      *u_lscc_lp_hs_dly_ctrl/skewcal_init_start_r*/D}]
      }

      set_false_path -from [get_pins -hierarchical {cs_gddr_sync*/Q ddr_reset_d_*/Q}] \
                     -to   [get_pins -hierarchical {clk_crialzr_rst_*/D}]

      set_false_path -to   [get_pins -hierarchical {*u_data_serializer*/RST \
                                                    *u_eclkdiv_4data*/RST \
                                                    *u_clk_serializer*/RST}]
    }
  } else {
	set_false_path -from [get_pins -hierarchical {*cs_gddr_sync*/Q}]   \
	               -to   [get_pins -hierarchical {*u_synclk2byte_rst/lscc_reset_inst/*/rstn_sync*/LSR}]


	set_false_path -from [get_pins -hierarchical {hs_clk_en_q*/Q}] \
                       -to   [get_pins -hierarchical {hs_clk_en_r*/DF}]
				   
    if {$ECLK_SCLK_ENABLE == "ON"} {
      set_false_path -from [get_pins -hierarchical {*cs_gddr_sync*/Q}]   \
                     -to   [get_pins -hierarchical {*u_lscc_lp_hs_dly_ctrl/tinit_done_r*/DF    \
                                                    *lp_tx_clk_n_q*/DF   \
                                                    *lp_tx_clk_p_q*/DF   \
                                                    *lp_tx_data_n_q*/DF  \
                                                    *lp_tx_data_p_q*/DF  \
                                                    *lp_tx_data_en_q*/DF}]

      set_false_path -from [get_pins -hierarchical {*cs_gddr_sync*/Q}] \
                     -to   [get_pins -hierarchical {*u_lscc_lp_hs_dly_ctrl/clk_counter_r*/DF \
                                                    *u_lscc_lp_hs_dly_ctrl/clk_curstate_r*/DF}]

      set_false_path -to   [get_pins -hierarchical {*u_data_serializer*/RST \
                                                    *u_eclkdiv_4data*/DIVRST \
                                                    *u_clk_serializer*/RST}]
    }
  }
}



if {$LMMI == "ON"} {
  if {$CSRCMD_IMPL == "ASYNC"} {
    set_false_path -from [get_cells -hierarchical {*EXTRA_LMMI.u_lmmi*}] \
                   -to   [get_cells -hierarchical {*EXTRA_LMMI.u_csr*}]
    
    set_false_path -from [get_cells -hierarchical {*EXTRA_LMMI.u_csr*}] \
                   -to   [get_cells -hierarchical {*EXTRA_LMMI.u_lmmi*}]
    
    set_false_path -from [get_pins -hierarchical {*EXTRA_LMMI.u_lmmi/*/*}] \
                   -to   [get_pins -hierarchical {*EXTRA_LMMI.u_csr/*/*}]
    
    set_false_path -from [get_pins -hierarchical {*EXTRA_LMMI.u_csr/*/*}] \
                   -to   [get_pins -hierarchical {*EXTRA_LMMI.u_lmmi/*/*}]
  } else {
    set_false_path -from [get_cells -hierarchical {*EXTRA_LMMI.u_csr*}] \
                   -to   [get_cells -hierarchical {*u_lscc_dphy_tx_core*}]

    set_false_path -from [get_pins -hierarchical {*EXTRA_LMMI.u_csr/*word_count_hi_r*/Q}] \
                   -to   [get_pins -hierarchical {*EXTRA_LMMI.u_csr/*wc_hi_sync_r*/D*}]

    set_false_path -from [get_pins -hierarchical {*EXTRA_LMMI.u_csr/*word_count_low_r*/Q}] \
                   -to   [get_pins -hierarchical {*EXTRA_LMMI.u_csr/*wc_low_sync_r*/D*}]

    set_false_path -from [get_pins -hierarchical {*EXTRA_LMMI.u_csr/*vc_dt_r*/Q}] \
                   -to   [get_pins -hierarchical {*EXTRA_LMMI.u_csr/*vc_dt_sync_r*/D*}]
				   
    set_false_path -from [get_pins -hierarchical {*u_lscc_dphy_tx_core/*wc_r*/Q}]  \
                   -to   [get_pins -hierarchical {*EXTRA_LMMI.u_csr/*wc_hi_sync_r*/D*}]
				   
    set_false_path -from [get_pins -hierarchical {*u_lscc_dphy_tx_core/*wc_r*/Q}] \
                   -to   [get_pins -hierarchical {*EXTRA_LMMI.u_csr/*wc_low_sync_r*/D*}]

    set_false_path -from     [get_pins -hierarchical {*u_csr/dphy_numlane_r*/Q*}] \
                   -through  [get_nets -hierarchical {*cfg_numlane_w*}]
				   
	if {$DPHY_IP == "LATTICE"} {
      set_false_path -from [get_pins  -hierarchical {*u_csr/dphy_numlane_r*/Q*}] \
                     -to   [get_cells -hierarchical {*u_lscc_mipi_dphy_soft_tx/hs_tx_en*}]
	}

    if {$CIL_BYPASS == "CIL_BYPASSED"} {
      set_false_path -from [get_cells -hierarchical {*EXTRA_LMMI.u_csr*}] \
                     -to   [get_cells -hierarchical {*u_lscc_tx_global_operation/u_lscc_lp_hs_dly_ctrl*}]
	if {($FAMILY == "LAV-AT")} {
					 
      		set_false_path -from [get_cells -hierarchical {*EXTRA_LMMI.u_csr*}] \
                     	       -to   [get_pins  -hierarchical {*u_lscc_lp_hs_dly_ctrl/clk_counter_r*/D}]

	        set_false_path -from [get_cells -hierarchical {*EXTRA_LMMI.u_csr*}] \
		               -to   [get_pins  -hierarchical {*u_lscc_lp_hs_dly_ctrl/dat_counter_r*/D}]
	} else {
		set_false_path -from [get_cells -hierarchical {*EXTRA_LMMI.u_csr*}] \
                     	       -to   [get_pins  -hierarchical {*u_lscc_lp_hs_dly_ctrl/clk_counter_r*/DF}]

	        set_false_path -from [get_cells -hierarchical {*EXTRA_LMMI.u_csr*}] \
		               -to   [get_pins  -hierarchical {*u_lscc_lp_hs_dly_ctrl/dat_counter_r*/DF}]
	}

      set_false_path -from     [get_pins -hierarchical {*u_csr/lpx_r*/Q}] \
                     -through  [get_nets -hierarchical {*lpx_w*}]
	  
      set_false_path -from [get_pins  -hierarchical {*u_csr/dphy_numlane_r*/Q*}] \
                     -to   [get_cells -hierarchical {*u_lscc_crc16*}]
	  
      set_false_path -from [get_pins  -hierarchical {*u_csr/dphy_numlane_r*/Q*}] \
                     -to   [get_pins  -hierarchical {*u_lscc_crc16*/*reverse_crc*/D}]
					 
	  if {$TX_INTF == "CSI2" } {
        if {$NUM_TX_LANE == 2} {
          set_false_path -from [get_pins -hierarchical  {*u_csr/dphy_numlane_r*/Q*}] \
                         -to   [get_cells -hierarchical {*u_lscc_pkt_formatter/*lscc_pkt_header_csi2_2lane_inst*}]
						 
          set_false_path -from [get_pins -hierarchical  {*u_csr/dphy_numlane_r*/Q*}] \
                         -to   [get_pins -hierarchical  {*u_lscc_pkt_formatter/*lscc_pkt_header_csi2_2lane_inst/payload_cnt_r*/D}]
						 
          set_false_path -from [get_pins -hierarchical  {*u_csr/dphy_numlane_r*/Q*}] \
                         -to   [get_pins -hierarchical  {*u_lscc_pkt_formatter/*lscc_pkt_header_csi2_2lane_inst/dphy_pkt_o*/D}]
	    }
        if {$NUM_TX_LANE == 4} {
          set_false_path -from [get_pins -hierarchical  {*u_csr/dphy_numlane_r*/Q*}] \
                         -to   [get_cells -hierarchical {*u_lscc_pkt_formatter/*lscc_pkt_header_csi2_4lane_inst*}]
						 
          set_false_path -from [get_pins -hierarchical  {*u_csr/dphy_numlane_r*/Q*}] \
                         -to   [get_pins -hierarchical  {*u_lscc_pkt_formatter/*lscc_pkt_header_csi2_4lane_inst/payload_cnt_r*/D}]
						 
          set_false_path -from [get_pins -hierarchical  {*u_csr/dphy_numlane_r*/Q*}] \
                         -to   [get_pins -hierarchical  {*u_lscc_pkt_formatter/*lscc_pkt_header_csi2_4lane_inst/dphy_pkt_o*/D}]
	    }
	  } else {
        if {$NUM_TX_LANE == 2} {
          set_false_path -from [get_pins -hierarchical  {*u_csr/dphy_numlane_r*/Q*}] \
                         -to   [get_cells -hierarchical {*lscc_pkt_header_dsi_2lane_inst*}]
	    }
        if {$NUM_TX_LANE == 4} {
          set_false_path -from [get_pins -hierarchical  {*u_csr/dphy_numlane_r*/Q*}] \
                         -to   [get_cells -hierarchical {*lscc_pkt_header_dsi_4lane_inst*}]

		if {($radiant(synthesis) == "lse")} {
			  set_false_path -from [get_pins -hierarchical  {*u_csr/dphy_numlane_r*/Q*}] \
				         -to   [get_cells -hierarchical {*u_lscc_pkt_header_dsi_4lane*}]

			  set_false_path -from [get_pins -hierarchical  {*u_csr/dphy_numlane_r*/Q*}] \
				         -to   [get_pins -hierarchical {*u_lscc_pkt_header_dsi_4lane*/dphy_pkt_r*/D}]

			  set_false_path -from [get_pins -hierarchical  {*u_csr/dphy_numlane_r*/Q*}] \
				         -to   [get_pins -hierarchical {*u_lscc_pkt_header_dsi_4lane*/pkt_curst_r*/D}]

			  set_false_path -from [get_pins -hierarchical  {*u_csr/dphy_numlane_r*/Q*}] \
				         -to   [get_pins -hierarchical {*u_mipi_wrapper_tx/lp_tx_data*/D}]
		}
	    }
	  }
	  
    }
  }
}



#----- 
} 
