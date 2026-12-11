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
module lscc_stim_gen #(
  parameter TX_CIL          = "SOFT",
  parameter PKTMODE         = "ON",
  parameter TX_INTF         = "CSI2",
  parameter VC              = 2'h0,
  parameter WC              = 16'd1920,
  parameter ACT_DT          = 6'h3F,
  parameter DATA_WIDTH      = 8,
  parameter BYTE_PTRN_MODE  = 0, // 0 - Increment
                                 // 1 - Fixed, gets value from BYTE_PTRN
  parameter [7:0] BYTE_PTRN = 8'hAA,
  parameter LINE_SP_EN      = 1,  // Enabled LINE short packet for CSI-2
  parameter ACT_NUM_LINE    = 1,  // Number of active lines per frame
  parameter VSYNC_WD        = 3,  // VYSNC width
  parameter VSYNC_BP        = 2,  // VYSNC back porch
  parameter VSYNC_FP        = 2,  // VYSNC front porch
  parameter TXCKRDY_WAIT    = 2,  // wait cycle after TREADY assertion to start
                                  // sending transactions
  parameter TXDRDY_WAIT     = 2,  // wait cycle after TREADY assertion to start
                                   // sending transactions
  parameter DPHY_GEAR       = 8,
  parameter DPHY_LANES      = 1,
  parameter FAMILY          = "LAV-AT"
) (
  input                    enable_i,      // Enable
  input                    patt_mode_i,   // Pattern mode
  input                    tx_ck_ready_i, // Indicates TX clk is ready
  input                    tx_d_ready_i,  // Indicates TX is ready to accept data
  input                    tx_d_vld_i,    // Indicates data enable for hard CIL
                                          // with packet formatter disabled.
  input                    recon_en_i,    // Dynamic Recon
  input [1:0]              cfg_lane_i,    // Number of lanes

  output                   req2tx_ckhsen_o,  // HS clock request
  output                   req2tx_dhsen_o,   // Byte Transaction request
  output                   lp_en_o,  
  output                   sp_en_o,  
  output [1:0]             vc_o,
  output [5:0]             dt_o,
  output [15:0]            wc_o,
  output                   byte_en_o,
  output [DATA_WIDTH-1:0]  byte_data_o,
  output [DATA_WIDTH-1:0]  pkt_data_o,
  output                   pkt_en_o,

  // System
  input                    clk_i,      // system clock
  input                    reset_n_i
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
wire                   bctrl_ckhsen_w;
wire                   bctrl_dhsen_w;

wire                   bgen_lp_en_w;
wire                   bgen_sp_en_w;
wire [1:0]             bgen_vc_w;
wire [5:0]             bgen_dt_w;
wire [15:0]            bgen_wc_w;
wire                   bgen_byte_en_w;
wire [DATA_WIDTH-1:0]  bgen_byte_data_w;
wire [DATA_WIDTH-1:0]  bgen_pkt_data_w;
wire                   bgen_pkt_en_w;
wire                   bgen_dhsen_w;

wire                   c_drdy_w;


// -----------------------------------------------------------------------------
// Assignments
// -----------------------------------------------------------------------------
assign req2tx_ckhsen_o = bctrl_dhsen_w;
assign req2tx_dhsen_o  = (PKTMODE=="OFF" && TX_CIL=="HARD") ? bgen_dhsen_w: bctrl_dhsen_w;
assign lp_en_o         = bgen_lp_en_w;
assign sp_en_o         = bgen_sp_en_w;
assign vc_o            = bgen_vc_w;
assign dt_o            = bgen_dt_w;
assign wc_o            = bgen_wc_w;
assign byte_en_o       = bgen_byte_en_w;
assign byte_data_o     = bgen_byte_data_w;
assign pkt_data_o      = bgen_pkt_data_w;
assign pkt_en_o        = bgen_pkt_en_w;

assign c_drdy_w        = TX_CIL == "HARD" ? bctrl_dhsen_w & tx_d_ready_i: tx_d_ready_i;

// -----------------------------------------------------------------------------
// Blocks
// -----------------------------------------------------------------------------


// -----------------------------------------------------------------------------
// Submodule Instantiations
// -----------------------------------------------------------------------------
lscc_byte_ctrlr #(
  .FAMILY         (FAMILY         ),
  .TXRDY_WAIT     (TXCKRDY_WAIT   )
) byte_ctrlr_inst (
  .enable_i       (enable_i       ),
  .ready_i        (tx_ck_ready_i  ),
  .req2tx_ckhsen_o(bctrl_ckhsen_w ),
  .req2tx_dhsen_o (bctrl_dhsen_w  ),
  .clk_i          (clk_i          ),
  .reset_n_i      (reset_n_i      )
);

lscc_byte_gen #(
  .TX_CIL         (TX_CIL            ),
  .PKTMODE        (PKTMODE           ),
  .DPHY_GEAR      (DPHY_GEAR         ),
  .TX_INTF        (TX_INTF           ),
  .VC             (VC                ),
  .WC             (WC                ),
  .ACT_DT         (ACT_DT            ),
  .DATA_WIDTH     (DATA_WIDTH        ),
  .BYTE_PTRN_MODE (BYTE_PTRN_MODE    ),
  .BYTE_PTRN      (BYTE_PTRN         ),
  .LINE_SP_EN     (LINE_SP_EN        ),
  .ACT_NUM_LINE   (ACT_NUM_LINE      ),
  .VSYNC_WD       (VSYNC_WD          ),
  .VSYNC_BP       (VSYNC_BP          ),
  .VSYNC_FP       (VSYNC_FP          ),
  .TXRDY_WAIT     (TXDRDY_WAIT       ),
  .FAMILY         (FAMILY            )
) byte_gen_inst   (
  .enable_i       (enable_i          ),
  .patt_mode_i    (patt_mode_i       ),
  .cfg_lane_i     (cfg_lane_i        ),
  .ctrl_ready_i   (bctrl_dhsen_w     ),
  .ready_i        (c_drdy_w          ),
  .d_hs_en_i      (tx_d_vld_i        ),
  .recon_en_i     (recon_en_i        ),
  .lp_en_o        (bgen_lp_en_w      ),
  .sp_en_o        (bgen_sp_en_w      ),
  .vc_o           (bgen_vc_w         ),
  .dt_o           (bgen_dt_w         ),
  .wc_o           (bgen_wc_w         ),
  .byte_en_o      (bgen_byte_en_w    ),
  .byte_data_o    (bgen_byte_data_w  ),
  .pkt_data_o     (bgen_pkt_data_w   ),
  .pkt_en_o       (bgen_pkt_en_w     ),
  .d_hs_en_o      (bgen_dhsen_w      ),
  .clk_i          (clk_i             ),
  .reset_n_i      (reset_n_i         )
);

endmodule