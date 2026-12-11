// =============================================================================
// >>>>>>>>>>>>>>>>>>>>>>>>> COPYRIGHT NOTICE <<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<
// -----------------------------------------------------------------------------
//   Copyright (c) 2024 by Lattice Semiconductor Corporation
//   ALL RIGHTS RESERVED
// -----------------------------------------------------------------------------
//
//   Permission:
//
//      Lattice SG Pte. Ltd. grants permission to use this code
//      pursuant to the terms of the Lattice Reference Design License Agreement.
//
//
//   Disclaimer:
//
//      This VHDL or Verilog source code is intended as a design reference
//      which illustrates how these types of functions can be implemented.
//      It is the user's responsibility to verify their design for
//      consistency and functionality through the use of formal
//      verification methods.  Lattice provides no warranty
//      regarding the use or functionality of this code.
//
// -----------------------------------------------------------------------------
// -----------------------------------------------------------------------------
//  Module: lscc_mipi_rx
//  Description:
//      Top-level MIPI D-PHY receiver wrapper for Lattice-based designs.
//      This module interfaces with the D-PHY physical layer and provides
//      packet and byte-level data outputs, control/status signals, and
//      optional LMMI and skew calibration support. It supports multiple
//      data lanes and configurable features via synthesis defines.
//      The module instantiates the lower-level dphyrx_ip and connects
//      all required I/O for MIPI CSI-2 receive operation.
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Module Declaration and Parameters
// -----------------------------------------------------------------------------
module lscc_mipi_rx (
  input                                 lmmi_clk_i,
  input                                 lmmi_resetn_i,
  input                                 lmmi_request_i,
  input   [7:0]                         lmmi_offset_i,
  input                                 lmmi_wr_rdn_i,
  input   [7:0]                         lmmi_wdata_i,
  output  [7:0]                         lmmi_rdata_o,
  output                                lmmi_rdata_valid_o,
  output                                lmmi_ready_o,
  input                                 rxcsr_vcx_on_i,
  input                                 rxcsr_dropnull_i,
  input                                 pll_lock_i,
  input                                 sync_clk_i,
  input                                 sync_rst_i,
  input                                 pd_dphy_i,
  output                                ready_o,
  output                                clk_byte_o,
  output                                clk_byte_hs_o,
  input                                 clk_lp_ctrl_i,
  input                                 reset_lp_n_i,
  input                                 clk_byte_fr_i,
  input                                 reset_n_i,
  input                                 reset_byte_fr_n_i,
  inout                                 clk_p_io,
  inout                                 clk_n_io,
  inout   [`NUM_LANE-1:0]               d_p_io,
  inout   [`NUM_LANE-1:0]               d_n_io,
  output  [`NUM_LANE-1:0]               skewcal_det_o,
  output  [`NUM_LANE-1:0]               lp_d_rx_p_o,
  output  [`NUM_LANE-1:0]               lp_d_rx_n_o,
  output  [`NUM_LANE*8-1:0]             bd_o,
  output                                cd_clk_o,
  output                                cd_d0_o,
  output                                hs_d_en_o,
  output                                hs_sync_o,
  output  [1:0]                         lp_hs_state_clk_o,
  output  [1:0]                         lp_hs_state_d_o,
  output                                term_clk_en_o,
  output  [`NUM_LANE-1:0]               term_d_en_o,
  output  [`GEAR-1:0]                   bd0_o, 
  output  [`GEAR-1:0]                   bd1_o, 
  output  [`GEAR-1:0]                   bd2_o, 
  output  [`GEAR-1:0]                   bd3_o, 
  output                                capture_en_o,
  output                                payload_en_o,
  output  [(`NUM_LANE*`GEAR)-1:0]       payload_o,
  output  [5:0]                         dt_o,
  output  [1:0]                         vc_o,
  output  [1:0]                         vcx_o,
  output  [15:0]                        wc_o,
  output  [5:0]                         ecc_o,
  output  [7:0]                         payload_bytevld_o,
  output  [15:0]                        payload_crc_o,
  output                                payload_crcvld_o,
  output                                ecc_check_o,
  output                                ecc_byte_error_o,
  output                                ecc_1bit_error_o,
  output                                ecc_2bit_error_o,
  output  [1:0]                         dphy_rxdatawidth_hs_o,
  output  [1:0]                         dphy_cfg_num_lanes_o,
  input  [5:0]                          ref_dt_i,
  input                                 tx_rdy_i,
  output                                edgemon_done_o,
  output                                crc_check_o,
  output                                crc_error_o,
  output                                sp_en_o,
  output                                lp_en_o,
  output                                lp_av_en_o
);

// -----------------------------------------------------------------------------
// Local Parameters
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Registers
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Wires
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Assignments
// -----------------------------------------------------------------------------
`ifndef PKT_MODE_ON
  assign bd_o                  = 'h0;
  assign payload_en_o          = 'h0;
  assign payload_o             = 'h0;
  assign dt_o                  = 'h0;
  assign vc_o                  = 'h0;
  assign vcx_o                 = 'h0;
  assign wc_o                  = 'h0;
  assign ecc_o                 = 'h0;
  assign payload_bytevld_o     = 'h0;
  assign payload_crc_o         = 'h0;
  assign payload_crcvld_o      = 'h0;
  assign ecc_check_o           = 'h0;
  assign ecc_byte_error_o      = 'h0;
  assign ecc_1bit_error_o      = 'h0;
  assign ecc_2bit_error_o      = 'h0;
  assign dphy_rxdatawidth_hs_o = 'h0;
  assign dphy_cfg_num_lanes_o  = 'h0;
  assign sp_en_o               = 'h0;
  assign lp_en_o               = 'h0;
  assign lp_av_en_o            = 'h0; 
  assign crc_check_o           = 'h0; 
  assign crc_error_o           = 'h0; 
`else
  `ifndef CRC_CHK_ON
    assign crc_check_o         = 'h0; 
    assign crc_error_o         = 'h0; 
  `endif
  assign bd0_o                 = 'h0;       
  assign bd1_o                 = 'h0;       
  assign bd2_o                 = 'h0;       
  assign bd3_o                 = 'h0;       
  assign capture_en_o          = 'h0;       
`endif

`ifndef LMMI_ON
  assign lmmi_rdata_o          = 'h0;
  assign lmmi_rdata_valid_o    = 'h0;
  assign lmmi_ready_o          = 'h1;
`endif

`ifndef FAM_LAVAT
  assign edgemon_done_o        = 'h0;
`endif

`ifdef GEAR_16
  assign bd_o                  = 'h0;
`endif

`ifndef SKEWCAL_EN
  assign skewcal_det_o         = 'h0;
`endif

// -----------------------------------------------------------------------------
// Submodule Instantiations
// -----------------------------------------------------------------------------

dphyrx_ip u_dphyrx_ip     (
`ifdef SKEWCAL_EN
    .skewcal_det_o        (skewcal_det_o        ),
`endif
`ifdef PKT_MODE_ON
    `ifndef LMMI_ON
      .ref_dt_i           (ref_dt_i             ),
      .rxcsr_dropnull_i   (rxcsr_dropnull_i     ),
      .rxcsr_vcx_on_i     (rxcsr_vcx_on_i       ),
    `endif
    `ifndef GEAR_16
      .bd_o               (bd_o                 ),
    `endif
    .payload_en_o         (payload_en_o         ),
    .payload_o            (payload_o            ),
    .dt_o                 (dt_o                 ),
    .vc_o                 (vc_o                 ),
    .vcx_o                (vcx_o                ),
    .wc_o                 (wc_o                 ),
    .ecc_o                (ecc_o                ),
    .payload_bytevld_o    (payload_bytevld_o    ),
    .payload_crc_o        (payload_crc_o        ),
    .payload_crcvld_o     (payload_crcvld_o     ),
    .ecc_check_o          (ecc_check_o          ),
    .ecc_byte_error_o     (ecc_byte_error_o     ),
    .ecc_1bit_error_o     (ecc_1bit_error_o     ),
    .ecc_2bit_error_o     (ecc_2bit_error_o     ),
    .dphy_rxdatawidth_hs_o(dphy_rxdatawidth_hs_o),
    .dphy_cfg_num_lanes_o (dphy_cfg_num_lanes_o ),
    .sp_en_o              (sp_en_o              ),
    .lp_en_o              (lp_en_o              ),
    .lp_av_en_o           (lp_av_en_o           ),
    `ifdef CRC_CHK_ON
      .crc_check_o        (crc_check_o          ),
      .crc_error_o        (crc_error_o          ),
    `endif
`else
    .capture_en_o         (capture_en_o         ), 
    .bd0_o                (bd0_o                ), 
    `ifdef NUM_LANE_4
        .bd3_o            (bd3_o                ),
        .bd2_o            (bd2_o                ),  
        .bd1_o            (bd1_o                ), 
    `elsif NUM_LANE_3
        .bd2_o            (bd2_o                ),  
        .bd1_o            (bd1_o                ), 
    `elsif NUM_LANE_2
        .bd1_o            (bd1_o                ), 
    `endif
`endif

`ifdef RX_DPHY_IP_LATTICE
    .pll_lock_i           (pll_lock_i           ),
    .ready_o              (ready_o              ),
    .sync_clk_i           (sync_clk_i           ),
    .sync_rst_i           (sync_rst_i           ),
`else
    .pd_dphy_i            (pd_dphy_i            ),
    `ifdef RX_CIL_ENABLED
        .sync_clk_i       (sync_clk_i           ),
        .sync_rst_i       (sync_rst_i           ),
    `endif
`endif
    .clk_byte_o           (clk_byte_o           ),
    .clk_byte_hs_o        (clk_byte_hs_o        ),
`ifdef CLK_HS_LP
    `ifndef RX_CIL_ENABLED
        .clk_lp_ctrl_i    (clk_lp_ctrl_i        ),
        .reset_lp_n_i     (reset_lp_n_i         ),
    `endif
`endif
`ifndef INTF_CSI2
    `ifndef RX_CIL_ENABLED
        .lp_d0_tx_en_i    ('h0                  ),
        .lp_d0_tx_p_i     ('h0                  ),
        .lp_d0_tx_n_i     ('h0                  ),
    `endif
`endif
    .clk_byte_fr_i        (clk_byte_fr_i        ),
`ifndef RX_CIL_ENABLED
    .reset_n_i            (reset_n_i            ),
    .tx_rdy_i             (tx_rdy_i             ),
`endif
    .reset_byte_fr_n_i    (reset_byte_fr_n_i    ),
`ifndef RX_CIL_ENABLED
    .lp_d_rx_p_o          (lp_d_rx_p_o          ),
    .lp_d_rx_n_o          (lp_d_rx_n_o          ),
    .cd_clk_o             (cd_clk_o             ),
    .cd_d0_o              (cd_d0_o              ),
    .hs_d_en_o            (hs_d_en_o            ),
    .hs_sync_o            (hs_sync_o            ),
    .lp_hs_state_clk_o    (lp_hs_state_clk_o    ),
    .lp_hs_state_d_o      (lp_hs_state_d_o      ),
    .term_clk_en_o        (term_clk_en_o        ),
    .term_d_en_o          (term_d_en_o          ),
`endif
`ifdef LMMI_ON
    .lmmi_clk_i           (lmmi_clk_i           ),
    .lmmi_resetn_i        (lmmi_resetn_i        ),
    .lmmi_request_i       (lmmi_request_i       ),
    .lmmi_offset_i        (lmmi_offset_i        ),
    .lmmi_wr_rdn_i        (lmmi_wr_rdn_i        ),
    .lmmi_wdata_i         (lmmi_wdata_i         ),
    .lmmi_rdata_o         (lmmi_rdata_o         ),
    .lmmi_rdata_valid_o   (lmmi_rdata_valid_o   ),
    .lmmi_ready_o         (lmmi_ready_o         ),
`endif
`ifdef FAM_LAVAT
    .edgemon_done_o       (edgemon_done_o       ),
`endif
    .clk_p_io             (clk_p_io             ),
    .clk_n_io             (clk_n_io             ),
    .d_p_io               (d_p_io               ),
    .d_n_io               (d_n_io               )
);

endmodule