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
//------------------------------------------------------------------------------
// Lattice MIPI Validation Top Module
//------------------------------------------------------------------------------
// This top-level SystemVerilog module implements a comprehensive test and 
// validation environment for MIPI D-PHY Tx and Rx IPs. It supports both CSI-2
// and DSI interfaces, dynamic lane reconfiguration, and multiple data types.
// 
// Key Features:
// - Parameterizable for device family, D-PHY gear, lane count, and data rate.
// - Supports both packet and byte mode operation.
// - Dynamic reconfiguration of TX/RX lanes and data types via LMMI.
// - Integrated stimulus generator for test pattern generation.
// - Data checker for real-time data integrity verification.
// - Debug outputs and status indicators for evaluation boards.
// - Synchronous and asynchronous reset handling for robust operation.
// - Modular structure for easy integration and extension.
//
// Usage Notes:
// - Some parameters and settings are controlled via synthesis defines.
// - Manual configuration may be required for template automation.
// - Designed for use with Lattice Avant and CrossLink-NX evaluation boards.
//------------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Module Declaration and Parameters
// -----------------------------------------------------------------------------
module lscc_mipi_val_top #(
// Do not change, unless you have a thorough understanding of the effect 
// of each parameters
  parameter         RTL_SIM          = 0,          // Used for RTL sim
                                                   // Sets smaller stimulus
  parameter         FAMILY           = `FAMILY,    // Device family 
  parameter         DPHY_GEAR        = `GEAR,      // D-PHY Gear
  parameter         DPHY_LANES       = `NUM_LANE,  // Number of D-PHY lanes
  parameter         DPHY_RATE        = `DATA_RATE, // D-PHY data rate (Mbps)
`ifdef INTF_CSI2
  parameter         VAL_INTF         = "CSI2",     // Interface type: "CSI2"
`else 
  parameter         VAL_INTF         = "DSI",      // Interface type: "DSI"
`endif
`ifdef PKT_MODE_ON
  parameter         VAL_PKTMODE      = "ON",       // Packet mode enabled
`else
  parameter         VAL_PKTMODE      = "OFF",      // Packet mode disabled
`endif
`ifdef TX_CIL_ENABLED
  parameter         VAL_TX_CIL       = "HARD",     // TX CIL type: "HARD"
`else
  parameter         VAL_TX_CIL       = "SOFT",     // TX CIL type: "SOFT"
`endif
`ifdef RX_CIL_ENABLED
  parameter         VAL_RX_CIL       = "HARD",     // RX CIL type: "HARD"
`else
  parameter         VAL_RX_CIL       = "SOFT",     // RX CIL type: "SOFT"
`endif
  parameter   [7:0] VAL_PTRN         = `TEST_PATT, // Test pattern value
  parameter         VAL_DATA_TYPE    = `DATA_TYPE  // Data type (e.g., "RGB888")
) (
  // -------------------------------
  // D-PHY Transmitter Side IOs
  inout                    tx_clk_p_io,        // D-PHY TX clock positive
  inout                    tx_clk_n_io,        // D-PHY TX clock negative
  inout [DPHY_LANES-1:0]   tx_d_p_io,          // D-PHY TX data positive
  inout [DPHY_LANES-1:0]   tx_d_n_io,          // D-PHY TX data negative

  // D-PHY Receiver Side IOs
  inout                    rx_clk_p_io,        // D-PHY RX clock positive
  inout                    rx_clk_n_io,        // D-PHY RX clock negative
  inout [DPHY_LANES-1:0]   rx_d_p_io,          // D-PHY RX data positive
  inout [DPHY_LANES-1:0]   rx_d_n_io,          // D-PHY RX data negative

  // -------------------------------
  // Status Outputs (LEDs)
  output                   data_err_o,         // Data error indicator
  output                   data_chk_o,         // Data check (valid) indicator
  output                   csr_chk_o,          // CSR check done indicator
  output                   csr_err_o,          // CSR error indicator
  output                   data_to_err_o,      // Data timeout error indicator

  // -------------------------------
  // User Inputs
  input                    insert_err_i,       // DIP switch: insert error
  input                    pattmode_i,         // DIP switch: pattern mode select
  input [1:0]              recon_numlane_i,    // DIP switch: reconfig lane count

  // Push button (active low)
  input                    recon_en_n_i,       // Push button: Active low 
                                               // reconfig enable 
  // -------------------------------
  // Debug IOs (conditional)
`ifdef TGTBOARD_EVAL_AVANT
  `ifdef DEBUG_ON
    input  [1:0]           debug_sw_i,         // Debug switch input
    output [7:0]           debug_o,            // Debug output
  `endif
  output                   refclk_eval_dis_o,  // Eval board refclk disable
`endif
`ifdef TGTBOARD_EVAL_CPNX
  `ifdef DEBUG_ON
    input  [1:0]           debug_sw_i,         // Debug switch input
    output [7:0]           debug_o,            // Debug output
  `endif
`endif

  // -------------------------------
  // System Inputs
  input                    refclk_i,           // Reference clock to PLL
  input                    reset_n_i           // Active-low system reset
);


// -----------------------------------------------------------------------------
// Local Parameters (USER CONFIGURABLE)
// -----------------------------------------------------------------------------
localparam VAL_VC         = 2'h0;       // Virtual Channel
localparam VAL_WC         = VAL_INTF == "CSI2" ? 16'd2400 : 16'd5760; 
                                        // Word Count: number of bytes per
                                        // line (2400 for CSI2, 5760 for DSI)
localparam VAL_PTRN_MODE  = 1;          // Pattern Mode: 
                                        // 0 - incrementing, 
                                        // 1 - fixed (uses VAL_PTRN)
localparam VAL_NUMACTLINE = RTL_SIM == 1 ? 5 : 1080; // Number of active lines
                                        // (must be >=1, e.g. 1080 for 1080p)

// DSI ONLY
localparam VAL_VSYNC_WD   = 3;          // Vertical sync width
localparam VAL_VSYNC_BP   = 3;          // Vertical sync back porch
localparam VAL_VSYNC_FP   = 3;          // Vertical sync front porch
// CSI-2 ONLY
localparam VAL_LINESP_EN  = 1;          // Enabled LINE short packet for CSI-2

// FIFO settings of Checker
localparam CHKR_FIFO_DEPTH  = 256;           // Depth of the FIFO 
localparam CHKR_FIFO_IMPL   = "EBR";         // Implementation type 
localparam CHKR_TO          = 32'hFFFF_FFFF; // Timeout value for the checker
                                             // (maximum wait cycles before
                                             // timeout triggers)

// For Dynamic Lane Reconfiguration
// Maximum number of transactions allowed
// Since ED performs 2 access per targeted address, value must be twice
// the number of address to access.
// Example: Access 
//      TXN1:  write 0x3E -> ADDR 0x27
//      TXN2:  write 0x06 -> ADDR 0x0A
// Settings:
//      DCTRL_TXN_LIMIT         = 4;
//      DCTRL_TXN_CNTWD         = 3;
//      DCTRL_WR_DATA_ARRAY     = 16'h063E;
//      DCTRL_ADDR_TXN_ARRAY    = 16'h0A27;
// Reconfigures the DPHY Tx to 2 lanes:
localparam DCTRL_TXN_LIMIT_TX   = 2;
localparam DCTRL_TXN_CNTWD_TX   = 2;
localparam DCTRL_TXN_LIMIT_RX   = 4;
localparam DCTRL_TXN_CNTWD_RX   = 3;

// 2'b00: Reconfig Tx then Rx ; 
// 2'b01: Tx only; 
// 2'b10: Rx only
// 2'b11: Reconfig Rx then Tx ; 
// Only 2'b00/2'b11 are guaranteed to work seamlessly.
// Othermodes are for debugging/evaluation purposes.
localparam DCTRL_CSR_ACC_MODE     = 2'b11;

// "ON" : Corresponding reset is trigerred right after each LMMI access for 
//        Rx or Tx reconfig is done, depending on DCTRL_CSR_ACC_MODE.
// "OFF" : Rx and Tx reset are triggered after Rx and/or Tx reconfig are 
//       done depending on DCTRL_CSR_ACC_MODE.
//        Example: 
//            * DCTRL_CSR_ACC_MODE  = 2'b11 (Rx then Tx)
//            * DCTRL_RST_AFTER_CFG = "ON" (reset after LMMI access)
//               - Rx LMMI Access -> Rx reset -> Tx LMMI Access -> Tx reset
// 
//            * DCTRL_CSR_ACC_MODE  = 2'b11 (Rx then Tx)
//            * DCTRL_RST_AFTER_CFG = "OFF" (reset after both LMMI access)
//               - Rx LMMI Access -> Tx LMMI Access -> Tx/Rx reset
localparam DCTRL_RST_AFTER_CFG    = "OFF";
// -----------------------------------------------------------------------------


// -----------------------------------------------------------------------------
// Local Parameters (NON-USER CONFIGURABLE)
// -----------------------------------------------------------------------------
// Do not change, unless you have a thorough understanding of the effect 
// of each parameters
localparam TXDRDY_WAIT    = 2;          // TX Data Ready Wait: wait cycles 
                                        // after TX data ready assertion
localparam TXCKRDY_WAIT   = 2;          // TX Clock Ready Wait: wait cycles 
                                        // after TX clock ready assertion
localparam DWIDTH         = DPHY_LANES * DPHY_GEAR; // Data Width

localparam [3:0] CIL_VLDWD = DPHY_GEAR == 16 ? 4'b0011 : 4'b0001;
                                        // CIL Valid Word: valid words per lane 
                                        // (4'b0011 for Gear16, 4'b0001 Gear8)
`ifdef INTF_CSI2
  localparam [5:0] VAL_ACT_DT = VAL_DATA_TYPE == "YUV420_8b"         ? 6'h18 :
                                VAL_DATA_TYPE == "YUV420_10b"        ? 6'h19 :
                                VAL_DATA_TYPE == "YUV420_8b_LEGACY"  ? 6'h1A :
                                VAL_DATA_TYPE == "YUV420_8b_CSPS"    ? 6'h1C :
                                VAL_DATA_TYPE == "YUV420_10b_CSPS"   ? 6'h1D :
                                VAL_DATA_TYPE == "YUV422_8b"         ? 6'h1E :
                                VAL_DATA_TYPE == "YUV422_10b"        ? 6'h1F :
                                VAL_DATA_TYPE == "RGB444"            ? 6'h20 :
                                VAL_DATA_TYPE == "RGB555"            ? 6'h21 :
                                VAL_DATA_TYPE == "RGB565"            ? 6'h22 :
                                VAL_DATA_TYPE == "RGB666"            ? 6'h23 :
                                VAL_DATA_TYPE == "RGB888"            ? 6'h24 :
                                VAL_DATA_TYPE == "RAW6"              ? 6'h28 :
                                VAL_DATA_TYPE == "RAW7"              ? 6'h29 :
                                VAL_DATA_TYPE == "RAW8"              ? 6'h2A :
                                VAL_DATA_TYPE == "RAW10"             ? 6'h2B :
                                VAL_DATA_TYPE == "RAW12"             ? 6'h2C :
                                VAL_DATA_TYPE == "RAW14"             ? 6'h2D : 
                                                                       6'h3F;
`else
  localparam [5:0] VAL_ACT_DT = VAL_DATA_TYPE == "YCBCR422_20b"      ? 6'h0C :
                                VAL_DATA_TYPE == "YCBCR422_24b"      ? 6'h1C :
                                VAL_DATA_TYPE == "YCBCR422_16b"      ? 6'h2C :
                                VAL_DATA_TYPE == "RGB101010"         ? 6'h0D :
                                VAL_DATA_TYPE == "RGB121212"         ? 6'h1D :
                                VAL_DATA_TYPE == "YCBCR420_12b"      ? 6'h3D :
                                VAL_DATA_TYPE == "RGB565"            ? 6'h0E :
                                VAL_DATA_TYPE == "RGB666"            ? 6'h1E :
                                VAL_DATA_TYPE == "RGB666_LPPS"       ? 6'h2E :
                                VAL_DATA_TYPE == "RGB888"            ? 6'h3E : 
                                                                       6'h3F;
`endif


localparam IMON_THRESH = 1000; // Avant Rx IP threshold for enabling IMON

// For Dynamic Reconfiguration via LMMI
localparam DCTRL_ADDRWD           = 8;
localparam DCTRL_DATAWD           = 8;
// Reset Cycle Count
localparam DCTRL_RST_CYCLE_COUNT  = 5;
localparam DCTRL_RST_CNT_WIDTH    = 3;
// -----------------------------------------------------------------------------


// -----------------------------------------------------------------------------
// Registers
// -----------------------------------------------------------------------------
reg [7:0]         c_debug_r;

reg               c_dataen2tx_q;
reg               c_dchk_en_q;
reg               c_dchk_en_c;

reg               sync_recon_en_d_r;
reg               dyn_busy_assert_r;

reg [1:0]         val_num_lane_r;

reg               c_ecc2berr_latch_r;
reg               c_crcerr_latch_r;


// -----------------------------------------------------------------------------
// Wires
// -----------------------------------------------------------------------------
// Raw Reset
wire              c_sys_rstn_w;
wire              c_rstn_syspll_w;
wire              c_rstn_txip_w;
wire              c_rstn_txclk_w;
wire              c_rstn_rxip_w;
wire              c_insrterr_w;
wire [1:0]        c_dbgsw_w;
wire              c_rstn_rxdc_w;
wire              c_rstn_txdc_w;

// Sync reset
wire              rstnsync_txbyteclk_w;
wire              rstnsync_synclkop_w;
wire              rstnsync_synclkos3_w;
wire              rstnsync_rxipckop_w;
wire              rstnsync_rxipckos3_w;
wire              rstnsync_rxdcckos3_w;
wire              rstnsync_txdcbyteclk_w;

// Sync signals
wire              sync_dchk_en_w;
wire              sync_recon_en_w;

// General
wire              c_recon_en_w;
wire              c_tx_ck_ready_w;
wire              c_tx_d_ready_w;

wire              c_txpll_lock_w;
wire              c_rxpll_lock_w;

wire              c_stgen_en_w;
wire              c_dchk_en_w;
wire              c_txrdy_w;
wire              c_pattmode_w;

wire [DWIDTH-1:0] c_data2tx_w;
wire              c_dataen2tx_w;

wire              c_rx2dataen_w;
wire [63:0]       c_rx2data_w;

wire              c_txdrdy_w;

wire              c_data_err_w;
wire              c_data_chk_w;
wire              c_csr_err_w;

wire [5:0]        c_refdt_w;

wire [1:0]        c_num_lane_w;



// From Stimulus Gen
wire              stgen_ckhsen_w;
wire              stgen_dhsen_w;
wire              stgen_lpen_w;
wire              stgen_spen_w;
wire [1:0]        stgen_vc_w;
wire [5:0]        stgen_dt_w;
wire [15:0]       stgen_wc_w;
wire              stgen_byten_w;
wire [DWIDTH-1:0] stgen_bytedata_w;
wire [DWIDTH-1:0] stgen_pktdata_w;
wire              stgen_pkten_w;

// MIPI Tx output
wire                  mtx_byteclk_w;
wire                  mtx_c2dready_w;
wire                  mtx_dhsrdy_w;
wire                  mtx_tinit_w;
wire                  mtx_plllock_w;
wire                  mtx_pktfrmt_rdy_w;
wire                  mtx_ddrrdy_w;
wire                  mtx_ldpyld_w;
wire                  mtx_phdrxfr_w;
wire [DPHY_LANES-1:0] mtx_cilhstxrdy_w;
wire                  mtx_cilckhstxrdy_w;
wire [7:0]            mtx_lmmirdata_w;
wire                  mtx_lmmirdvld_w;
wire                  mtx_lmmirdy_w;

// PLL output
wire                  pll_0_lock_w  /* synthesis syn_keep = 1 */ ;
wire                  pll_0_clkop_w;
wire                  pll_0_clkos_w;
wire                  pll_0_clkos2_w;
wire                  pll_0_clkos3_w;

// MIPI Rx output
wire                  mrx_lpen_w;
wire                  mrx_spen_w;
wire                  mrx_crcchk_w;
wire                  mrx_crcerr_w;
wire [1:0]            mrx_vc_w;
wire [5:0]            mrx_dt_w;
wire [15:0]           mrx_wc_w;
wire                  mrx_byten_w;
wire [DWIDTH-1:0]     mrx_bytedata_w;
wire                  mrx_ddrrdy_w;
wire                  mrx_hsden_w;
wire                  mrx_hssync_w;
wire [1:0]            mrx_lphsstate_d_w;
wire                  mrx_termclken_w;
wire [DPHY_LANES-1:0] mrx_termden_w;
wire                  mrx_imondone_w;
wire                  mrx_lpaven_w;
wire                  mrx_pyldcrc_vld_w;
wire                  mrx_eccchk_w;
wire                  mrx_berr_w; 
wire                  mrx_1berr_w;
wire                  mrx_2berr_w;
wire [DPHY_GEAR-1:0]  mrx_bd0_w; 
wire [DPHY_GEAR-1:0]  mrx_bd1_w; 
wire [DPHY_GEAR-1:0]  mrx_bd2_w; 
wire [DPHY_GEAR-1:0]  mrx_bd3_w; 
wire                  mrx_capture_en_w;
wire [7:0]            mrx_lmmirdata_w;
wire                  mrx_lmmirdvld_w;
wire                  mrx_lmmirdy_w;

// Checker output
wire             dchkr_error_w;
wire             dchkr_full_w;
wire             dchkr_empty_w;
wire             dchkr_rxdtct_w;
wire             dchkr_rxspdtct_w;
wire             dchkr_rxlpdtct_w;
wire             dchkr_to_w;
wire             dchkr_lncnterr_w;
wire             dchkr_bytecnterr_w;

// LMMI
wire             lmmirx_cmperr_w;
wire             lmmirx_request_w;
wire [7:0]       lmmirx_offset_w;
wire             lmmirx_wr_rdn_w;
wire [7:0]       lmmirx_wdata_w;
wire             lmmitx_cmperr_w;
wire             lmmitx_request_w;
wire [7:0]       lmmitx_offset_w;
wire             lmmitx_wr_rdn_w;
wire [7:0]       lmmitx_wdata_w;

// Dynamic Recon
wire             recon_rise_w;
wire             dyn_rst_txgen_w;
wire             dyn_rst_txip_w;
wire             dyn_rst_rxip_w;
wire             dyn_busy_w;
wire             dyn_done_w;
wire [(DCTRL_TXN_LIMIT_TX/2)*DCTRL_DATAWD-1:0] dctrl_wrdata_tx_w;
wire [(DCTRL_TXN_LIMIT_TX/2)*DCTRL_ADDRWD-1:0] dctrl_addr_tx_w;
wire [(DCTRL_TXN_LIMIT_RX/2)*DCTRL_DATAWD-1:0] dctrl_wrdata_rx_w;
wire [(DCTRL_TXN_LIMIT_RX/2)*DCTRL_ADDRWD-1:0] dctrl_addr_rx_w;
// Sync
wire             sync_txdynbusy_w;
wire             sync_rxdynbusy_w;


// -----------------------------------------------------------------------------
// Assignments
// -----------------------------------------------------------------------------

// -----------------------------------------
// ---------------OUTPUT PORTS

`ifdef TGTBOARD_EVAL_AVANT
  // Bank 1 LEDs in eval board are active LOW (lights on if 0)
  // Bank 6 LEDs in eval board are active HIGH (lights on if 1)
  // If data check is enabled, LED should light
  // If data error, LED should light
  assign data_err_o    = c_data_err_w;
  assign data_chk_o    = c_data_chk_w;
  assign csr_chk_o     = dyn_done_w;
  assign data_to_err_o = dchkr_to_w;
  assign csr_err_o     = c_csr_err_w;
`elsif TGTBOARD_EVAL_CPNX
  // LEDs in eval board are active LOW (lights on if 0)
  // If data check is enabled, LED should light
  // If data error, LED should light
  assign data_err_o    = ~c_data_err_w;
  assign data_chk_o    = ~c_data_chk_w;
  assign csr_chk_o     = ~dyn_done_w;
  assign data_to_err_o = ~dchkr_to_w;
  assign csr_err_o     = ~c_csr_err_w;
`else
  assign data_err_o    = c_data_err_w;
  assign data_chk_o    = c_data_chk_w;
  assign csr_chk_o     = dyn_done_w;
  assign data_to_err_o = dchkr_to_w;
  assign csr_err_o     = c_csr_err_w;
`endif

// -----------------------------------------
// ---------------INPUT PORTS

assign c_insrterr_w = insert_err_i;
// Connect to port to dynamically switch pattern type
assign c_pattmode_w = pattmode_i;
// System reset (active low reset)
assign c_sys_rstn_w = reset_n_i;
// Reconfig enable
assign c_recon_en_w = ~recon_en_n_i;

// -----------------------------------------
// ---------------CONTROL

// ========System
// System reset and PLL tie-off
assign c_rstn_syspll_w = c_sys_rstn_w & pll_0_lock_w;

assign c_num_lane_w = val_num_lane_r;
// DCTRL_WR_DATA_ARRAY_TX
assign dctrl_wrdata_tx_w = {5'b00001, recon_numlane_i[1:0], 1'b0};
assign dctrl_addr_tx_w = 8'h0A;
// DCTRL_WR_DATA_ARRAY_RX
assign dctrl_wrdata_rx_w = {5'b00000, recon_numlane_i[1:0], 1'b0,
                            2'b00,VAL_ACT_DT};
assign dctrl_addr_rx_w = 16'h0A27;

assign recon_rise_w = sync_recon_en_w & ~sync_recon_en_d_r;

// ========TX IP
// Tx IP ready input
assign c_txrdy_w    = pll_0_lock_w;
// Input PLL lock to Tx
assign c_txpll_lock_w = pll_0_lock_w & ~dyn_rst_txip_w;
// Async reset of Tx
assign c_rstn_txip_w = c_rstn_syspll_w & ~dyn_rst_txip_w;
// Async reset to be synched to Tx byte clock
assign c_rstn_txclk_w = c_rstn_syspll_w & ~dyn_rst_txgen_w;

// ========RX IP
// Reference data type
assign c_refdt_w = VAL_ACT_DT;
// Current set-up is sharing the same PLL between Rx and Tx
assign c_rxpll_lock_w = pll_0_lock_w & ~dyn_rst_rxip_w;
// Async reset of Rx to be synched to CLKOP/CLKOS3
assign c_rstn_rxip_w  = c_rstn_syspll_w & ~dyn_rst_rxip_w;


// ========Stim Gen
// Stim gen enable
assign c_stgen_en_w = pll_0_lock_w;

// ========Data Comparator
// Data Comparator Enable
// In Avant, IMON is only enabled when DATA RATE >= IMON_THRESH
//assign c_dchk_en_w  = (FAMILY == "LAV-AT" && DPHY_RATE>=IMON_THRESH) ? c_dchk_en_c : pll_0_lock_w;
assign c_dchk_en_w  = c_dchk_en_c;

// Need to reset Data checker for all cases (Tx/Rx, Tx only, Rx only)
assign c_rstn_rxdc_w  = c_rstn_rxip_w & ~dyn_rst_txip_w;
assign c_rstn_txdc_w  = c_rstn_txip_w & ~dyn_rst_rxip_w;

// -----------------------------------------
// ---------------DATA

// Input data to Tx
assign c_data2tx_w   = VAL_PKTMODE=="OFF" ? stgen_pktdata_w : stgen_bytedata_w;
assign c_dataen2tx_w = VAL_PKTMODE=="OFF" ? stgen_pkten_w   : stgen_byten_w;
// Output from Rx
assign c_rx2data_w   = VAL_PKTMODE=="OFF" ? {{64-(DPHY_GEAR*4){1'b0}}, 
                                             mrx_bd3_w,mrx_bd2_w,
                                             mrx_bd1_w,mrx_bd0_w} : 
                                             {{64-DWIDTH{1'b0}},mrx_bytedata_w};
assign c_rx2dataen_w = VAL_PKTMODE=="OFF" ? mrx_capture_en_w   : mrx_byten_w;

// -----------------------------------------
// ---------------STATUS

// ========TX IP
// TX is ready to receive data
assign c_tx_ck_ready_w = (VAL_PKTMODE=="OFF" && VAL_TX_CIL=="HARD") ? 
                                           mtx_c2dready_w & mtx_cilckhstxrdy_w:
                                           mtx_c2dready_w;
assign c_tx_d_ready_w  = mtx_dhsrdy_w;
assign c_txdrdy_w      = |mtx_cilhstxrdy_w;

// ========RX IP

// ========Data Compare
// Data compare error
`ifdef AC_DEBUG
  assign c_data_err_w = refclk_i;
`else
  assign c_data_err_w = dchkr_error_w | 
                        dchkr_lncnterr_w | dchkr_bytecnterr_w | 
                        c_ecc2berr_latch_r | c_crcerr_latch_r;
`endif

// Data Compare Checking Flag
assign c_data_chk_w = dchkr_rxdtct_w & (VAL_PKTMODE == "OFF" || 
                                       (dchkr_rxspdtct_w & dchkr_rxlpdtct_w));

// CSR compare
assign c_csr_err_w = lmmirx_cmperr_w | lmmitx_cmperr_w;


// ========Other Debug Signal
`ifdef TGTBOARD_EVAL_AVANT
  `ifdef DEBUG_ON
    assign debug_o    = c_debug_r;
  `endif
`endif
`ifdef TGTBOARD_EVAL_CPNX
  `ifdef DEBUG_ON
    assign debug_o    = c_debug_r[7:0];
  `endif
`endif

`ifdef TGTBOARD_EVAL_AVANT
  `ifdef DEBUG_ON
    assign c_dbgsw_w    = debug_sw_i;
  `else
    assign c_dbgsw_w    = 'h0;
  `endif
`elsif TGTBOARD_EVAL_CPNX
  `ifdef DEBUG_ON
    assign c_dbgsw_w    = debug_sw_i;
  `else
    assign c_dbgsw_w    = 'h0;
  `endif
`else
  assign c_dbgsw_w    = 'h0;
`endif

always @(*) begin
  case (c_dbgsw_w) 
    2'b00: begin
      c_debug_r[0]  = c_txpll_lock_w;
      c_debug_r[1]  = mtx_ddrrdy_w;
      c_debug_r[2]  = mtx_plllock_w;
      c_debug_r[3]  = mtx_c2dready_w;
      c_debug_r[4]  = mtx_dhsrdy_w;
      c_debug_r[5]  = VAL_INTF=="CSI2" && VAL_PKTMODE=="ON" ? mtx_pktfrmt_rdy_w : 'h0;
      c_debug_r[6]  = VAL_INTF=="CSI2" && VAL_PKTMODE=="ON" ? mtx_ldpyld_w      : 'h0;
      c_debug_r[7]  = VAL_INTF=="CSI2" && VAL_PKTMODE=="ON" ? mtx_phdrxfr_w     : 'h0;
    end
    2'b01: begin
      c_debug_r[0]  = c_rxpll_lock_w;
      c_debug_r[1]  = mrx_ddrrdy_w;
      c_debug_r[2]  = mrx_hsden_w;
      c_debug_r[3]  = mrx_hssync_w;
      c_debug_r[4]  = mrx_lphsstate_d_w[0];
      c_debug_r[5]  = mrx_lphsstate_d_w[1];
      c_debug_r[6]  = mrx_termclken_w;
      c_debug_r[7]  = |mrx_termden_w;
    end
    2'b10: begin
      c_debug_r[0]  = mrx_spen_w;
      c_debug_r[1]  = mrx_lpen_w;
      c_debug_r[2]  = mrx_lpaven_w;
      c_debug_r[3]  = mrx_byten_w;
      c_debug_r[4]  = mrx_pyldcrc_vld_w;
      c_debug_r[5]  = mrx_eccchk_w;
      c_debug_r[6]  = mrx_berr_w;
      c_debug_r[7]  = mrx_1berr_w;
    end
    default: begin
      c_debug_r[0]  = stgen_dhsen_w;
      c_debug_r[1]  = stgen_spen_w;
      c_debug_r[2]  = stgen_lpen_w;
      c_debug_r[3]  = stgen_byten_w;
      c_debug_r[4]  = stgen_ckhsen_w;
      c_debug_r[5]  = mtx_tinit_w;
      c_debug_r[6]  = dchkr_empty_w;
      c_debug_r[7]  = dchkr_full_w;
    end
  endcase
end

// -----------------------------------------------------------------------------
// Blocks
// -----------------------------------------------------------------------------
always @(posedge pll_0_clkop_w or negedge rstnsync_synclkop_w) begin
  if (!rstnsync_synclkop_w) begin
    sync_recon_en_d_r   <= 'h0;
  end
  else begin
    sync_recon_en_d_r <= sync_recon_en_w;
  end
end

always @(posedge pll_0_clkop_w or negedge rstnsync_synclkop_w) begin
  if (!rstnsync_synclkop_w) begin
    val_num_lane_r   <= DPHY_LANES-1;
  end
  else begin
    if (recon_rise_w) begin
      val_num_lane_r <= recon_numlane_i;
    end
  end
end


// Controls when to start data compare for Avant.
// Avant needs initial IMON calibration in order to work
// After initial deskew, start data compare after the last long packet is done.
always @(posedge mtx_byteclk_w or negedge rstnsync_txbyteclk_w) begin
  if (!rstnsync_txbyteclk_w) begin
    c_dataen2tx_q <= 'h0;
    c_dchk_en_q   <= 'h0;
  end
  else begin
    c_dataen2tx_q <= c_dataen2tx_w;
    c_dchk_en_q   <= c_dchk_en_c;
  end
end

// Tracks if dyn_busy_w was ever asserted
always @(posedge pll_0_clkop_w or negedge rstnsync_synclkop_w) begin
  if (!rstnsync_synclkop_w) begin
    dyn_busy_assert_r <= 1'b0;
  end
  else if (dyn_busy_w) begin
    dyn_busy_assert_r <= 1'b1;
  end
end

generate
if (FAMILY == "LAV-AT" && DPHY_RATE >= IMON_THRESH) begin
  always @(*) begin
    c_dchk_en_c = c_dchk_en_q;
    if (pll_0_lock_w && mrx_imondone_w && !c_dataen2tx_w && c_dataen2tx_q && !dyn_busy_w) begin
      c_dchk_en_c = 'h1;
    end
    else if (!pll_0_lock_w || !mrx_imondone_w || dyn_busy_w) begin
      c_dchk_en_c = 'h0;
    end
  end
end
else begin
  always @(*) begin
    c_dchk_en_c = c_dchk_en_q;
    if (!pll_0_lock_w || dyn_busy_w || recon_rise_w) begin
      // Deassert if pll_0_lock_w is deasserted reconfig happens
      c_dchk_en_c = 'h0;
    end
    else if (dyn_busy_assert_r) begin
      // Conditions when reconfig happens. Asser back only after all LMMI 
      // reconfig are done.
      if (!dyn_busy_w && pll_0_lock_w) begin
        c_dchk_en_c = 'h1;
      end
    end
    else begin
      // If no reconfig happens, assert once PLL lock is asserted.
      if (pll_0_lock_w) begin
        c_dchk_en_c = 'h1;
      end
    end
  end
end

if (VAL_PKTMODE == "ON") begin
  always @(posedge pll_0_clkos3_w or negedge rstnsync_rxipckos3_w) begin
    if (!rstnsync_rxipckos3_w) begin
      c_ecc2berr_latch_r <= 1'b0;
      c_crcerr_latch_r   <= 1'b0;
    end
    else begin
      if (sync_dchk_en_w) begin
        if (mrx_2berr_w) begin
          c_ecc2berr_latch_r <= 1'b1;
        end
        if (mrx_crcchk_w && mrx_crcerr_w) begin
          c_crcerr_latch_r <= 1'b1;
        end
      end
    end
  end
end
else begin
  always @(posedge pll_0_clkos3_w or negedge rstnsync_rxipckos3_w) begin
    if (!rstnsync_rxipckos3_w) begin
      c_ecc2berr_latch_r <= 1'b0;
      c_crcerr_latch_r   <= 1'b0;
    end
    else begin
      c_ecc2berr_latch_r <= 1'b0;
      c_crcerr_latch_r   <= 1'b0;
    end
  end
end
endgenerate

// -----------------------------------------------------------------------------
// Submodule Instantiations
// -----------------------------------------------------------------------------

// -----------------------------------------
// ---------------SYSTEM

// ========General PLL
// PLL instantiation for generating various clock signals required by the system.
// This includes reference clock, DPHY clock source, 90-degree phase-shifted clock,
// and a free-running byte clock for the receiver.
// pll_0_clkop_w : 
//        TX: LMMI, ref_clk_i
//        RX: LMMI, sync_clk_i, clk_lp_ctrl_i
//        TOP: lscc_dyn_ctrl
// pll_0_clkos_w, pll_0_clkos2_w:
//        Dedicated to TX ECLK/ECLK90
// pll_0_clkos2_w :
//        RX: Free Running byte clock
//        TOP: lscc_data_checker
pll_0_ip pll_0_ip_inst (
  .rstn_i              (c_sys_rstn_w    ), 
`ifdef AC_DEBUG
  .clki_i              (1'b1            ), 
`else
  .clki_i              (refclk_i        ), 
`endif
  .lock_o              (pll_0_lock_w    ), 
  .clkop_o             (pll_0_clkop_w   ),
  .clkos_o             (pll_0_clkos_w   ), // TX: DPHY clock source (pll_clkop_i)
  .clkos2_o            (pll_0_clkos2_w  ), // TX: 90 deg wrt clkop_o (pll_clkos_i)
  .clkos3_o            (pll_0_clkos3_w  )  // RX: Free running byte clock
);

// ========Reset Synchronizers
// Reset sync to CLKOP, slowest clock in the system
lscc_rst_sync clkop_syncrst  (
  .src_rst_n                 (c_rstn_syspll_w       ),
  .dest_clk                  (pll_0_clkop_w         ),
  .dest_rst                  (), // unused
  .dest_rst_n                (rstnsync_synclkop_w   )
);

// Reset sync to CLKOS3
lscc_rst_sync clkos3_syncrst (
  .src_rst_n                 (c_rstn_syspll_w       ),
  .dest_clk                  (pll_0_clkos3_w        ),
  .dest_rst                  (), // unused
  .dest_rst_n                (rstnsync_synclkos3_w  )
);

// Reset sync to TX Byte Clock
lscc_rst_sync txbyteclk_rstn (
  .src_rst_n                 (c_rstn_txclk_w        ),
  .dest_clk                  (mtx_byteclk_w         ),
  .dest_rst                  (), // unused
  .dest_rst_n                (rstnsync_txbyteclk_w  )
);

// Rx Reset to CLKOP
lscc_rst_sync rxip_clkop_rstn (
  .src_rst_n                 (c_rstn_rxip_w        ),
  .dest_clk                  (pll_0_clkop_w        ),
  .dest_rst                  (), // unused
  .dest_rst_n                (rstnsync_rxipckop_w  )
);

// Rx Reset to CLKOS3
lscc_rst_sync rxip_clkos3_rstn (
  .src_rst_n                 (c_rstn_rxip_w        ),
  .dest_clk                  (pll_0_clkos3_w       ),
  .dest_rst                  (), // unused
  .dest_rst_n                (rstnsync_rxipckos3_w )
);

// Rx Reset to CLKOS3
lscc_rst_sync rxdc_clkos3_rstn (
  .src_rst_n                 (c_rstn_rxdc_w        ),
  .dest_clk                  (pll_0_clkos3_w       ),
  .dest_rst                  (), // unused
  .dest_rst_n                (rstnsync_rxdcckos3_w )
);

// Tx Reset to CLKOS3
lscc_rst_sync txdc_byteclk_rstn (
  .src_rst_n                 (c_rstn_txdc_w          ),
  .dest_clk                  (mtx_byteclk_w          ),
  .dest_rst                  (), // unused
  .dest_rst_n                (rstnsync_txdcbyteclk_w )
);



// ========Two-Stage FF
// Dynamic Recon En signal
lscc_2ffsync recon_sync (
  .dest_clk                (pll_0_clkop_w        ),
  .dest_rst_n              (rstnsync_synclkop_w  ),
  .in_data                 (c_recon_en_w         ),
  .out_data                (sync_recon_en_w      )
);

// Data Checker Enable
lscc_2ffsync dchken_rxsync (
  .dest_clk                (pll_0_clkos3_w       ),
  .dest_rst_n              (rstnsync_synclkos3_w ),
  .in_data                 (c_dchk_en_w          ),
  .out_data                (sync_dchk_en_w       )
);

lscc_2ffsync dynen_txsync (
  .dest_clk                (mtx_byteclk_w        ),
  .dest_rst_n              (rstnsync_txbyteclk_w ),
  .in_data                 (dyn_busy_assert_r    ),
  .out_data                (sync_txdynbusy_w     )
);

lscc_2ffsync dynen_rxsync (
  .dest_clk                (pll_0_clkos3_w       ),
  .dest_rst_n              (rstnsync_rxdcckos3_w ),
  .in_data                 (dyn_busy_assert_r    ),
  .out_data                (sync_rxdynbusy_w     )
);

// ========Dynamic Recon Control
// Dynamic Control Block for LMMI and Reconfiguration
// This block handles dynamic reconfiguration and LMMI control 
// for both TX and RX paths. 
// This is enabled every rising edge detection of lscc_dyn_ctrl.en_i
// TX corresponds to the set that is always performed first.
`ifdef RECON_EN
  lscc_dyn_ctrl #(
    .FAMILY                (FAMILY                    ),
    .CSR_ACC_MODE          (DCTRL_CSR_ACC_MODE        ),
    .RST_AFTER_CFG         (DCTRL_RST_AFTER_CFG       ),
    .TXN_LIMIT_TX          (DCTRL_TXN_LIMIT_TX        ),
    .TXN_CNTWD_TX          (DCTRL_TXN_CNTWD_TX        ),
    .TXN_LIMIT_RX          (DCTRL_TXN_LIMIT_RX        ),
    .TXN_CNTWD_RX          (DCTRL_TXN_CNTWD_RX        ),
    .ADDRWD                (DCTRL_ADDRWD              ),
    .DATAWD                (DCTRL_DATAWD              ),
    .RST_CYCLE_COUNT       (DCTRL_RST_CYCLE_COUNT     ),
    .RST_CNT_WIDTH         (DCTRL_RST_CNT_WIDTH       )
  ) dyn_ctrl_inst          (
    .clk_i                 (pll_0_clkop_w       ),
    .reset_n_i             (rstnsync_synclkop_w ),
    .en_i                  (sync_recon_en_w     ),
    .insert_err_i          (c_insrterr_w        ),
    .wrdata_rx_i           (dctrl_wrdata_rx_w   ),
    .addr_rx_i             (dctrl_addr_rx_w     ),
    .lmmi_ready_rx_i       (mrx_lmmirdy_w       ),
    .lmmi_rdata_valid_rx_i (mrx_lmmirdvld_w     ),
    .lmmi_rdata_rx_i       (mrx_lmmirdata_w     ),
    .lmmi_request_rx_o     (lmmirx_request_w    ),
    .lmmi_offset_rx_o      (lmmirx_offset_w     ),
    .lmmi_wr_rdn_rx_o      (lmmirx_wr_rdn_w     ),
    .lmmi_wdata_rx_o       (lmmirx_wdata_w      ),
    .cmp_err_rx_o          (lmmirx_cmperr_w     ),
    .cmp_done_rx_o         (    ),
    .wrdata_tx_i           (dctrl_wrdata_tx_w   ),
    .addr_tx_i             (dctrl_addr_tx_w     ),
    .lmmi_ready_tx_i       (mtx_lmmirdy_w       ),
    .lmmi_rdata_valid_tx_i (mtx_lmmirdvld_w     ),
    .lmmi_rdata_tx_i       (mtx_lmmirdata_w     ),
    .lmmi_request_tx_o     (lmmitx_request_w    ),
    .lmmi_offset_tx_o      (lmmitx_offset_w     ),
    .lmmi_wr_rdn_tx_o      (lmmitx_wr_rdn_w     ),
    .lmmi_wdata_tx_o       (lmmitx_wdata_w      ),
    .cmp_err_tx_o          (lmmitx_cmperr_w     ),
    .cmp_done_tx_o         (    ),
    .rst_tx_ip_o           (dyn_rst_txip_w      ),
    .rst_rx_ip_o           (dyn_rst_rxip_w      ),
    .rst_txgen_o           (dyn_rst_txgen_w     ),
    .busy_o                (dyn_busy_w          ),
    .done_o                (dyn_done_w          )
  );
`else
  assign lmmirx_request_w    = 0;
  assign lmmirx_offset_w     = 0;
  assign lmmirx_wr_rdn_w     = 0;
  assign lmmirx_wdata_w      = 0;
  assign lmmirx_cmperr_w     = 0;
  assign lmmitx_request_w    = 0;
  assign lmmitx_offset_w     = 0;
  assign lmmitx_wr_rdn_w     = 0;
  assign lmmitx_wdata_w      = 0;
  assign lmmitx_cmperr_w     = 0;
  assign dyn_rst_txgen_w     = 0;
  assign dyn_rst_txip_w      = 0;
  assign dyn_rst_rxip_w      = 0;
  assign dyn_busy_w          = 0;
  assign dyn_done_w          = 0;
`endif

// -----------------------------------------
// ---------------MIPI D-PHY Transmitter Side
// MIPI Tx
// For hard D-PHY, reference clock must be stable before releasing pd_dphy_i
// and usrstdby_i to make sure DPHY PLL receives the stable clock.
lscc_mipi_tx mipi_tx_inst    (
  .lmmi_clk_i                (pll_0_clkop_w        ),
  .lmmi_resetn_i             (rstnsync_synclkop_w  ),
  .lmmi_request_i            (lmmitx_request_w     ),
  .lmmi_offset_i             (lmmitx_offset_w      ),
  .lmmi_wr_rdn_i             (lmmitx_wr_rdn_w      ),
  .lmmi_wdata_i              (lmmitx_wdata_w       ),
  .lmmi_rdata_o              (mtx_lmmirdata_w      ),
  .lmmi_rdata_valid_o        (mtx_lmmirdvld_w      ),
  .lmmi_ready_o              (mtx_lmmirdy_w        ),
  .ref_clk_i                 (pll_0_clkop_w        ),
  .reset_n_i                 (c_rstn_txip_w       ),
  .pd_dphy_i                 (~c_rstn_txip_w      ),
  .usrstdby_i                (~c_rstn_txip_w      ),
  .sp_en_i                   (stgen_spen_w         ),
  .lp_en_i                   (stgen_lpen_w         ),
  .byte_or_pkt_data_i        (c_data2tx_w          ),
  .byte_or_pkt_data_en_i     (c_dataen2tx_w        ),
  .vc_i                      (stgen_vc_w           ),
  .dt_i                      (stgen_dt_w           ),
  .wc_i                      (stgen_wc_w           ),
  .clk_hs_en_i               (stgen_ckhsen_w       ),
  .d_hs_en_i                 (stgen_dhsen_w        ),
  .tx_cil_word_valid_lane0_i (CIL_VLDWD            ),
  .tx_cil_word_valid_lane1_i (CIL_VLDWD            ),
  .tx_cil_word_valid_lane2_i (CIL_VLDWD            ),
  .tx_cil_word_valid_lane3_i (CIL_VLDWD            ),
  .line_disable_i            ({DPHY_LANES{1'b0}}   ),
  .tinit_done_o              (mtx_tinit_w          ),
  .pll_lock_o                (mtx_plllock_w        ),
  .pix2byte_rstn_o           (),
  .pkt_format_ready_o        (mtx_pktfrmt_rdy_w    ),
  .d_hs_rdy_o                (mtx_dhsrdy_w         ),
  .byte_clk_o                (mtx_byteclk_w        ),
  .ready_o                   (mtx_ddrrdy_w         ),
  .ddr_reset_o               (),
  .eclk_syncclk_o            (),//unconnected
  .c2d_ready_o               (mtx_c2dready_w       ),
  .phdr_xfr_done_o           (mtx_phdrxfr_w        ),
  .ld_pyld_o                 (mtx_ldpyld_w         ),
  .cil_hs_tx_ready_o         (mtx_cilhstxrdy_w     ),
  .hs_clk_cil_ready_o        (mtx_cilckhstxrdy_w   ),
  .clk_p_io                  (tx_clk_p_io          ),
  .clk_n_io                  (tx_clk_n_io          ),
  .d_p_io                    (tx_d_p_io            ),
  .d_n_io                    (tx_d_n_io            ),
  .pll_clkop_i               (pll_0_clkos_w        ),
  .pll_clkos_i               (pll_0_clkos2_w       ),
  .pll_lock_i                (c_txpll_lock_w       )
);


lscc_stim_gen #(
  .TX_CIL              (VAL_TX_CIL           ),
  .PKTMODE             (VAL_PKTMODE          ),
  .TX_INTF             (VAL_INTF             ),
  .VC                  (VAL_VC               ),
  .WC                  (VAL_WC               ),
  .ACT_DT              (VAL_ACT_DT           ),
  .DATA_WIDTH          (DWIDTH               ),
  .BYTE_PTRN_MODE      (VAL_PTRN_MODE        ),
  .BYTE_PTRN           (VAL_PTRN             ),
  .LINE_SP_EN          (VAL_LINESP_EN        ),
  .ACT_NUM_LINE        (VAL_NUMACTLINE       ),
  .VSYNC_WD            (VAL_VSYNC_WD         ),
  .VSYNC_BP            (VAL_VSYNC_BP         ),
  .VSYNC_FP            (VAL_VSYNC_FP         ),
  .TXCKRDY_WAIT        (TXCKRDY_WAIT         ),
  .TXDRDY_WAIT         (TXDRDY_WAIT          ),
  .DPHY_GEAR           (DPHY_GEAR            ),
  .DPHY_LANES          (DPHY_LANES           ),
  .FAMILY              (FAMILY               )
) stim_gen_inst        (
  .enable_i            (c_stgen_en_w         ),
  .patt_mode_i         (c_pattmode_w         ),
  .tx_ck_ready_i       (c_tx_ck_ready_w      ),
  .tx_d_ready_i        (c_tx_d_ready_w       ),
  .tx_d_vld_i          (c_txdrdy_w           ),
  .recon_en_i          (sync_txdynbusy_w     ),
  .cfg_lane_i          (c_num_lane_w         ),
  .req2tx_ckhsen_o     (stgen_ckhsen_w       ),
  .req2tx_dhsen_o      (stgen_dhsen_w        ),
  .lp_en_o             (stgen_lpen_w         ),
  .sp_en_o             (stgen_spen_w         ),
  .vc_o                (stgen_vc_w           ),
  .dt_o                (stgen_dt_w           ),
  .wc_o                (stgen_wc_w           ),
  .byte_en_o           (stgen_byten_w        ),
  .byte_data_o         (stgen_bytedata_w     ),
  .pkt_data_o          (stgen_pktdata_w      ),
  .pkt_en_o            (stgen_pkten_w        ),
  .clk_i               (mtx_byteclk_w        ),
  .reset_n_i           (rstnsync_txbyteclk_w )
);

//----------------------------MIPI D-PHY Receiver Side

lscc_mipi_rx mipi_rx_inst      (
  .lmmi_clk_i             (pll_0_clkop_w          ),
  .lmmi_resetn_i          (rstnsync_synclkop_w    ),
  .lmmi_request_i         (lmmirx_request_w       ),
  .lmmi_offset_i          (lmmirx_offset_w        ),
  .lmmi_wr_rdn_i          (lmmirx_wr_rdn_w        ),
  .lmmi_wdata_i           (lmmirx_wdata_w         ),
  .lmmi_rdata_o           (mrx_lmmirdata_w        ),
  .lmmi_rdata_valid_o     (mrx_lmmirdvld_w        ),
  .lmmi_ready_o           (mrx_lmmirdy_w          ),
  .rxcsr_vcx_on_i         (1'b0                   ),
  .rxcsr_dropnull_i       (1'b0                   ),
  .pll_lock_i             (c_rxpll_lock_w         ),
  .sync_clk_i             (pll_0_clkop_w          ),
  .sync_rst_i             (~rstnsync_rxipckop_w   ),
  .pd_dphy_i              (c_rstn_rxip_w          ),
  .ready_o                (mrx_ddrrdy_w           ),
  .clk_byte_o             ( ),
  .clk_byte_hs_o          ( ),
  .clk_lp_ctrl_i          (pll_0_clkop_w          ),
  .reset_lp_n_i           (rstnsync_rxipckop_w    ),
  .clk_byte_fr_i          (pll_0_clkos3_w         ),
  .reset_byte_fr_n_i      (rstnsync_rxipckos3_w   ),
  .reset_n_i              (c_rstn_rxip_w          ),
  .clk_p_io               (rx_clk_p_io            ),
  .clk_n_io               (rx_clk_n_io            ),
  .d_p_io                 (rx_d_p_io              ),
  .d_n_io                 (rx_d_n_io              ),
  .skewcal_det_o          ( ),
  .lp_d_rx_p_o            ( ),
  .lp_d_rx_n_o            ( ),
  .bd_o                   ( ),
  .cd_clk_o               ( ),
  .cd_d0_o                ( ),
  .hs_d_en_o              (mrx_hsden_w            ),
  .hs_sync_o              (mrx_hssync_w           ),
  .lp_hs_state_clk_o      ( ),
  .lp_hs_state_d_o        (mrx_lphsstate_d_w      ),
  .term_clk_en_o          (mrx_termclken_w        ),
  .term_d_en_o            (mrx_termden_w          ),
  .edgemon_done_o         (mrx_imondone_w         ),
  .bd0_o                  (mrx_bd0_w              ),
  .bd1_o                  (mrx_bd1_w              ),
  .bd2_o                  (mrx_bd2_w              ),
  .bd3_o                  (mrx_bd3_w              ),
  .capture_en_o           (mrx_capture_en_w       ),
  .payload_en_o           (mrx_byten_w            ),
  .payload_o              (mrx_bytedata_w         ),
  .dt_o                   (mrx_dt_w               ),
  .vc_o                   (mrx_vc_w               ),
  .vcx_o                  ( ),
  .wc_o                   (mrx_wc_w               ),
  .ecc_o                  ( ),
  .payload_bytevld_o      ( ),
  .payload_crc_o          ( ),
  .payload_crcvld_o       (mrx_pyldcrc_vld_w      ),
  .ecc_check_o            (mrx_eccchk_w           ),
  .ecc_byte_error_o       (mrx_berr_w  ),
  .ecc_1bit_error_o       (mrx_1berr_w ),
  .ecc_2bit_error_o       (mrx_2berr_w ),
  .dphy_rxdatawidth_hs_o  ( ),
  .dphy_cfg_num_lanes_o   ( ),
  .ref_dt_i               (c_refdt_w              ),
  .tx_rdy_i               (c_txrdy_w              ),
  .crc_check_o            (mrx_crcchk_w           ),
  .crc_error_o            (mrx_crcerr_w           ),
  .sp_en_o                (mrx_spen_w             ),
  .lp_en_o                (mrx_lpen_w             ),
  .lp_av_en_o             (mrx_lpaven_w           )
);


// Data checker
lscc_data_checker #(
  .PKTMODE         (VAL_PKTMODE           ),
  .TX_INTF         (VAL_INTF              ),
  .VC              (VAL_VC                ),
  .WC              (VAL_WC                ),
  .ACT_NUM_LINE    (VAL_NUMACTLINE        ),
  .VSYNC_WD        (VAL_VSYNC_WD          ),
  .VSYNC_BP        (VAL_VSYNC_BP          ),
  .VSYNC_FP        (VAL_VSYNC_FP          ),
  .SET_TO          (CHKR_TO               ),
  .DATA_WIDTH      (DWIDTH                ),
  .FIFO_DEPTH      (CHKR_FIFO_DEPTH       ),
  .FIFO_IMPL       (CHKR_FIFO_IMPL        ),
  .FAMILY          (FAMILY                ),
  .RX_CIL          (VAL_RX_CIL            ),
  .DPHY_GEAR       (DPHY_GEAR             )
) data_checker_inst (
  .enable_i         (sync_dchk_en_w        ),
  .recon_en_i       (sync_rxdynbusy_w      ),
  .cfg_lane_i       (c_num_lane_w          ),
  .insert_err_i     (c_insrterr_w          ),
  .d_mismatch_o     (dchkr_error_w         ),
  .d_rxdtct_o       (dchkr_rxdtct_w        ),
  .d_rxspdtct_o     (dchkr_rxspdtct_w      ),
  .d_rxlpdtct_o     (dchkr_rxlpdtct_w      ),
  .d_to_o           (dchkr_to_w            ),
  .d_lncnterr_o     (dchkr_lncnterr_w      ),
  .d_bytecnterr_o   (dchkr_bytecnterr_w    ),
  .fifo_empty_o     (dchkr_empty_w         ),
  .fifo_full_o      (dchkr_full_w          ),
  // Expected
  .tx_lp_en_i       (stgen_lpen_w          ),
  .tx_sp_en_i       (stgen_spen_w          ),
  .tx_vc_i          (stgen_vc_w            ),
  .tx_dt_i          (stgen_dt_w            ),
  .tx_wc_i          (stgen_wc_w            ),
  .tx_byte_en_i     (c_dataen2tx_w         ),
  .tx_byte_data_i   (c_data2tx_w           ),
  // Actual
  .rx_lp_en_i       (mrx_lpen_w            ),
  .rx_sp_en_i       (mrx_spen_w            ),
  .rx_vc_i          (mrx_vc_w              ),
  .rx_dt_i          (mrx_dt_w              ),
  .rx_wc_i          (mrx_wc_w              ),
  .rx_byte_en_i     (c_rx2dataen_w         ),
  .rx_byte_data_i   (c_rx2data_w[DWIDTH-1:0]),

  .rx_clk_i         (pll_0_clkos3_w        ),      
  .rx_reset_n_i     (rstnsync_rxdcckos3_w  ),
  .tx_clk_i         (mtx_byteclk_w         ),      
  .tx_reset_n_i     (rstnsync_txdcbyteclk_w)
);

//----------------------------MISC
`ifdef TGTBOARD_EVAL_AVANT
  // Needed according to Apps team from LPG. If not driven, OSC in evaluation
  // board is PULLED-UP causing it to be disabled.
  OBZ drive_z_inst (
    .I(1'b0 ),
    .T(1'b1 ),
    .O(refclk_eval_dis_o)
  );
`endif

endmodule