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
//  Module: lscc_mipi_tx
//  Description:
//    Top-level wrapper for the Lattice MIPI D-PHY transmitter interface.
//    This module connects the user logic and control signals to the D-PHY
//    transmitter IP, handling data, control, and status signals for MIPI
//    transmission. It supports multiple configuration options via preprocessor
//    directives for packet mode, CIL, LMMI, and other features. The module
//    instantiates the D-PHY transmitter submodule and manages the interface
//    to the physical MIPI lanes and clocks.
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Module Declaration and Parameters
// -----------------------------------------------------------------------------
module lscc_mipi_tx (
  input                             lmmi_clk_i,
  input                             lmmi_resetn_i,
  input                             lmmi_request_i,
  input   [7:0]                     lmmi_offset_i,
  input                             lmmi_wr_rdn_i,
  input   [7:0]                     lmmi_wdata_i,
  output  [7:0]                     lmmi_rdata_o,
  output                            lmmi_rdata_valid_o,
  output                            lmmi_ready_o,
  input                             ref_clk_i,
  input                             reset_n_i,
  input                             pd_dphy_i,
  input                             usrstdby_i,
  input  [(`GEAR*`NUM_LANE)-1:0]    byte_or_pkt_data_i,
  input                             byte_or_pkt_data_en_i,
  input  [1:0]                      vc_i,
  input  [5:0]                      dt_i,
  input  [15:0]                     wc_i,
  input                             clk_hs_en_i,
  input                             d_hs_en_i,
  input  [3:0]                      tx_cil_word_valid_lane0_i,
  input  [3:0]                      tx_cil_word_valid_lane1_i,
  input  [3:0]                      tx_cil_word_valid_lane2_i,
  input  [3:0]                      tx_cil_word_valid_lane3_i,
  input  [`NUM_LANE-1:0]            line_disable_i,
  output                            tinit_done_o,
  output                            pll_lock_o,
  output                            pix2byte_rstn_o,
  output                            pkt_format_ready_o,
  output                            d_hs_rdy_o,
  output                            byte_clk_o,
  output                            ready_o,
  output                            ddr_reset_o,
  output                            eclk_syncclk_o,
  output                            c2d_ready_o,
  output                            phdr_xfr_done_o,
  output                            ld_pyld_o,
  output [`NUM_LANE-1:0]            cil_hs_tx_ready_o,
  output                            hs_clk_cil_ready_o,
  inout                             clk_p_io,
  inout                             clk_n_io,
  inout  [`NUM_LANE-1:0]            d_p_io,
  inout  [`NUM_LANE-1:0]            d_n_io,
  input                             pll_clkop_i,
  input                             pll_clkos_i,
  input                             pll_lock_i,
  input                             sp_en_i,
  input                             lp_en_i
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
  assign pix2byte_rstn_o      = 'h0;
  assign pkt_format_ready_o   = 'h0;
  assign phdr_xfr_done_o      = 'h0;
  assign ld_pyld_o            = 'h0;
`endif

`ifndef TX_DPHY_IP_LATTICE
  assign ddr_reset_o          = 'h0;
  assign eclk_syncclk_o       = 'h0;
`endif

`ifndef TX_CIL_ENABLED
  assign cil_hs_tx_ready_o    = 'h0;
  assign hs_clk_cil_ready_o   = 'h0;
`else
  `ifdef PKT_MODE_ON
    assign hs_clk_cil_ready_o = 'h0;
  `endif
`endif

`ifndef LMMI_ON
  assign lmmi_rdata_o         = 'h0;
  assign lmmi_rdata_valid_o   = 'h0;
  assign lmmi_ready_o         = 'h1;
`endif

`ifndef TINIT_ON
  assign tinit_done_o         = 'h1;
`endif
// -----------------------------------------------------------------------------
// Submodule Instantiations
// -----------------------------------------------------------------------------

//`include "../dphytx_ip/rtl/dphytx_ip.sv"
dphytx_ip u_dphytx_ip (
  .ref_clk_i                   (ref_clk_i                ),
  .reset_n_i                   (reset_n_i                ),
  .pd_dphy_i                   (pd_dphy_i                ),
  .byte_or_pkt_data_i          (byte_or_pkt_data_i       ),
`ifdef PKT_MODE_ON
  .vc_i                        (vc_i                     ),
  .dt_i                        (dt_i                     ),
  .wc_i                        (wc_i                     ),
  .sp_en_i                     (sp_en_i                  ),
  `ifdef INTF_CSI2
    .pkt_format_ready_o        (pkt_format_ready_o       ),
    .lp_en_i                   (lp_en_i                  ),
    `ifndef TX_CIL_ENABLED
      .pix2byte_rstn_o         (pix2byte_rstn_o          ),
      .phdr_xfr_done_o         (phdr_xfr_done_o          ),
      .ld_pyld_o               (ld_pyld_o                ),
    `endif
  `endif
`endif
`ifndef INTF_CSI2
  `ifndef TX_CIL_ENABLED
    .lp_rx_en_i                ('h0                      ),
  `endif
  .lp_rx_data_p_o              (                         ),
  .lp_rx_data_n_o              (                         ),
`endif
`ifndef TX_CIL_ENABLED
  .d_hs_en_i                   (d_hs_en_i                ),
  .byte_or_pkt_data_en_i       (byte_or_pkt_data_en_i    ),
  `ifdef CLK_HS_LP
    .clk_hs_en_i               (clk_hs_en_i              ),
  `endif
`else
  .cil_hs_tx_ready_o           (cil_hs_tx_ready_o        ),
  .cil_data_lane_ss_o          (),
  `ifndef PKT_MODE_ON
    .d_hs_en_i                 (d_hs_en_i                ),
    .tx_cil_word_valid_lane0_i (tx_cil_word_valid_lane0_i),
    .tx_cil_word_valid_lane1_i (tx_cil_word_valid_lane1_i),
    .tx_cil_word_valid_lane2_i (tx_cil_word_valid_lane2_i),
    .tx_cil_word_valid_lane3_i (tx_cil_word_valid_lane3_i),
    .line_disable_i            (line_disable_i           ),
    .hs_clk_cil_ready_o        (hs_clk_cil_ready_o       ),
    `ifdef CLK_HS_LP
      .clk_hs_en_i             (clk_hs_en_i              ),
    `endif
  `else
    .byte_or_pkt_data_en_i     (byte_or_pkt_data_en_i    ),
  `endif
`endif
  .pll_lock_o                  (pll_lock_o               ),
  .d_hs_rdy_o                  (d_hs_rdy_o               ),
  .byte_clk_o                  (byte_clk_o               ),
  .ready_o                     (ready_o                  ),
`ifdef TX_DPHY_IP_LATTICE
  .ddr_reset_o                 (ddr_reset_o              ),
  .eclk_syncclk_o              (eclk_syncclk_o           ),
  .pll_clkop_i                 (pll_clkop_i              ),
  .pll_lock_i                  (pll_lock_i               ),
  .pll_clkos_i                 (pll_clkos_i              ),
`else
  .usrstdby_i                  (usrstdby_i               ),
`endif
`ifdef LMMI_ON
  .lmmi_clk_i                  (lmmi_clk_i               ),
  .lmmi_resetn_i               (lmmi_resetn_i            ),
  .lmmi_request_i              (lmmi_request_i           ),
  .lmmi_offset_i               (lmmi_offset_i            ),
  .lmmi_wr_rdn_i               (lmmi_wr_rdn_i            ),
  .lmmi_wdata_i                (lmmi_wdata_i             ),
  .lmmi_rdata_o                (lmmi_rdata_o             ),
  .lmmi_rdata_valid_o          (lmmi_rdata_valid_o       ),
  .lmmi_ready_o                (lmmi_ready_o             ),
`endif
`ifdef TINIT_ON
  .tinit_done_o                (tinit_done_o             ),
`endif
  .c2d_ready_o                 (c2d_ready_o              ),
  .clk_p_io                    (clk_p_io                 ),
  .clk_n_io                    (clk_n_io                 ),
  .d_p_io                      (d_p_io                   ),
  .d_n_io                      (d_n_io                   )
);

endmodule