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
// Module: lscc_byte_check
// -----------------------------------------------------------------------------
// Description:
//   Byte-level checker for MIPI CSI-2/DSI interfaces. Compares transmitted (TX)
//   and received (RX) data streams, detects mismatches, and checks protocol
//   compliance. Supports both short and long packet types, and uses a 
//   dual-clock FIFO for TX/RX domain synchronization. Provides sticky error 
//   flags for data mismatches, packet detection, timeouts, and protocol errors.
//   Counts RX bytes per frame and checks if the received line count matches the
//   expected number of active lines. Parameterizable for data width, 
//   FIFO depth, and protocol specifics.
//
// Features:
//   - Synchronizes TX and RX domains using a dual-clock FIFO
//   - Compares RX data to expected TX data, flagging mismatches
//   - Detects and flags short/long packet reception
//   - Implements sticky error and timeout flags
//   - Counts RX bytes and lines per frame, checking against expected values
//   - Supports both CSI-2 and DSI protocol modes
//   - Parameterizable for data width, FIFO depth, and protocol details
//
// Limitations / Notes:
//   - Does not check blanking details
//   - Does not support consecutive packets in a single HS transaction
//   - Not intended for use with x3 lanes in PHY mode
//   - For PKTMODE == "OFF", comparison is limited to until FIFO becomes
//     empty. This is because in Rx, there could be more trails included in 
//     the incoming packet and checker does not know how many cycles are for 
//     trails.
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Module Declaration and Parameters
// -----------------------------------------------------------------------------
module lscc_byte_check #(
  parameter PKTMODE         = "ON",         // Packet mode: "ON" or "OFF"
  parameter TX_INTF         = "CSI2",       // TX interface type: "CSI2" / "DSI"
  parameter VC              = 2'h0,         // Virtual channel
  parameter WC              = 16'd1920,     // Word count (bytes per line)
  parameter ACT_NUM_LINE    = 2,            // Number of active lines per frame
  parameter VSYNC_WD        = 3,            // VSYNC width
  parameter VSYNC_BP        = 2,            // VSYNC back porch
  parameter VSYNC_FP        = 2,            // VSYNC front porch
  parameter SET_TO          = 32'hFFFF_FFFF,// Timeout value
  parameter DATA_WIDTH      = 8,            // Data width (bits)
  parameter FIFO_DEPTH      = 512,          // FIFO depth
  parameter FIFO_IMPL       = "EBR",        // FIFO implementation
  parameter FAMILY          = "LAV-AT",     // Target FPGA family
  parameter DPHY_GEAR       = 8             // DPHY Gear  
) (
  // Control and Status Signals
  input                    enable_i,        // Enable signal for the checker
  input                    recon_en_i,      // Reconfig enable
  input [1:0]              cfg_lane_i,      // 2'b00 : x1; 2'b01: x2;
                                            // 2'b10 : x3; 2'b11: x4
  output                   d_mismatch_o,    // Data mismatch detected (sticky)
  output                   d_rxdtct_o,      // RX data detected (sticky)
  output                   d_rxspdtct_o,    // RX short packet detected (sticky)
  output                   d_rxlpdtct_o,    // RX long packet detected (sticky)
  output                   fifo_empty_o,    // FIFO empty flag
  output                   fifo_full_o,     // FIFO full flag
  output                   timeout_o,       // Timeout detected (TX or RX)
  output                   line_cnt_err_o,  // RX line count error (sticky)
  output                   bytecnt_err_o,   // RX byte count error (sticky)

  // TX Interface (Expected Data)
  input                    tx_lp_en_i,      // TX long packet enable
  input                    tx_sp_en_i,      // TX short packet enable
  input [1:0]              tx_vc_i,         // TX virtual channel
  input [5:0]              tx_dt_i,         // TX data type
  input [15:0]             tx_wc_i,         // TX word count
  input                    tx_byte_en_i,    // TX byte enable
  input [DATA_WIDTH-1:0]   tx_byte_data_i,  // TX byte data

  // RX Interface (Actual Data)
  input                    rx_lp_en_i,       // RX long packet enable
  input                    rx_sp_en_i,       // RX short packet enable
  input [1:0]              rx_vc_i,          // RX virtual channel
  input [5:0]              rx_dt_i,          // RX data type
  input [15:0]             rx_wc_i,          // RX word count
  input                    rx_byte_en_i,     // RX byte enable
  input [DATA_WIDTH-1:0]   rx_byte_data_i,   // RX byte data

  // System Clocks and Resets
  input                    rx_clk_i,         // RX domain clock
  input                    rx_reset_n_i,     // RX domain active-low reset
  input                    tx_clk_i,         // TX domain clock
  input                    tx_reset_n_i      // TX domain active-low reset
);

// -----------------------------------------------------------------------------
// Local Parameters 	
// -----------------------------------------------------------------------------
// -----------------------------------------------------------------------------
// FIFO Data Width Calculation
// Sets FIFO_DWD to at least 24 bits (for short/long packet header support).
// If DATA_WIDTH is less than 24, use 24. Otherwise, use DATA_WIDTH.
// This ensures the FIFO can store either a full data byte or a 24-bit 
// packet header.
localparam FIFO_DWD = (DATA_WIDTH < 24) ? 24 : DATA_WIDTH;

// -----------------------------------------------------------------------------
// WC_BYTECYC = WC / (DATA_WIDTH / 8)
//   - WC: word count (bytes per line)
//   - DATA_WIDTH: width of data bus in bits
//   - (DATA_WIDTH / 8): number of bytes per data word
// Number of byte cycles for WC
localparam WC_BYTECYC    = WC / (DATA_WIDTH / 8);

// -----------------------------------------------------------------------------
// CSI-2 Synchronization Short Packet
// DSI Synchronization Short Packet Data Types
// These are used for DSI protocol mode to indicate sync events.
localparam VS_DT = 6'h01; // Vertical Sync Start
localparam VE_DT = 6'h11; // Vertical Sync End
localparam HS_DT = 6'h21; // Horizontal Sync Start
localparam HE_DT = 6'h31; // Horizontal Sync End

// -----------------------------------------------------------------------------
// CSI-2 Synchronization Short Packet
// CSI-2 Frame/Line Synchronization Short Packet Data Types
localparam FS_DT = 6'h00; // Frame Start short packet data type
localparam FE_DT = 6'h01; // Frame End short packet data type
localparam LS_DT = 6'h02; // Line Start short packet data type
localparam LE_DT = 6'h03; // Line End short packet data type

// -----------------------------------------------------------------------------
// Registers
// -----------------------------------------------------------------------------
reg [FIFO_DWD-1:0] fifo_d_wr_r;
reg                fifo_wren_r;
reg                fifo_rden_r;
reg [2:0]          fifo_rden_q;

reg [FIFO_DWD-1:0] fifo_d_rd_q;

reg [FIFO_DWD-1:0] rx_d_buf_r;
reg [FIFO_DWD-1:0] rx_d_buf_q0;
reg [FIFO_DWD-1:0] rx_d_buf_q1;
reg [FIFO_DWD-1:0] rx_d_buf_q2;

reg                d_mismatch_r;
reg                d_mismatch_chk_r;

reg                rd_dtct_r;
reg                rxsp_dtct_r;
reg                rxlp_dtct_r;

reg [31:0]         tx_timeout_cnt_r;
reg                tx_timeout_r;
reg [31:0]         rx_timeout_cnt_r;
reg                rx_timeout_r;

reg                fv_r;
reg                vync_r;
reg                hsync_r;
reg                vync_r_q;
reg                fv_r_q;
reg                fv_fall_q;

reg [31:0]         rx_line_cnt_r;
reg                rx_byte_en_q;

reg [31:0]         line_cnt_latched_r;
reg                line_cnt_err_r;

reg [15:0]         rx_valid_byte_cnt_r;
reg                rx_bytecnt_err_r;
reg [1:0]          cfg_lane_r;

reg                enable_q;


// -----------------------------------------------------------------------------
// Wires
// -----------------------------------------------------------------------------
wire [FIFO_DWD-1:0] fifo_d_rd_w;
wire                fifo_empty_w;
wire                fifo_full_w;

wire                fv_fall_w;
wire                vync_r_rise_w;
wire                vync_r_fall_w;
wire                rx_byten_fall_w;
wire                en_rise_w;

wire [31:0]         loc_wc_eff_w;

// Highest value is 64
wire [6:0]           cfg_dwidth_w;
wire [15:0]          recon_wccyc_w;


// -----------------------------------------------------------------------------
// Assignments
// -----------------------------------------------------------------------------
// -----------------------------------------------------------------------------
// Output Assignments
// Assign outputs to their respective internal registers/wires.
assign d_rxdtct_o     = rd_dtct_r;         // RX data detected (sticky)
assign d_rxspdtct_o   = rxsp_dtct_r;       // RX short packet detected (sticky)
assign d_rxlpdtct_o   = rxlp_dtct_r;       // RX long packet detected (sticky)
assign d_mismatch_o   = d_mismatch_r;      // Data mismatch detected (sticky)
assign fifo_empty_o   = fifo_empty_w;      // FIFO empty flag
assign fifo_full_o    = fifo_full_w;       // FIFO full flag
assign timeout_o      = tx_timeout_r | rx_timeout_r; // Timeout detected 
assign line_cnt_err_o = line_cnt_err_r;    // RX line count error (sticky)
assign bytecnt_err_o  = rx_bytecnt_err_r;  // RX byte count error (sticky)


// -----------------------------------------------------------------------------
// Edge Detection Wires
// These assignments generate edge detection signals for use in control logic.
// Signal assignments for edge detection:
// - fv_fall_w: Detects falling edge of fv_r signal.
// - vync_r_rise_w: Detects rising edge of vync_r signal.
// - vync_r_fall_w: Detects falling edge of vync_r signal.
// - rx_byten_fall_w: Detects falling edge of rx_byte_en_i signal.
// - en_rise_w: Detects rising edge of enable_i signal (rx_clk_i domain).
assign fv_fall_w        =  fv_r_q      && !fv_r;
assign vync_r_rise_w    = !vync_r_q    &&  vync_r;
assign vync_r_fall_w    =  vync_r_q    && !vync_r;
assign rx_byten_fall_w  =  rx_byte_en_q && !rx_byte_en_i;
assign en_rise_w        = !enable_q && enable_i;




// -----------------------------------------------------------------------------
// Calculates the data width configuration word (cfg_dwidth_w) based on the 
// number of active lanes and the DPHY gear setting.
//    - cfg_lane_i: Input signal representing the number of active data lanes 
//                 (zero-based).
//    - DPHY_GEAR: Parameter or constant defining the number of bits per lane 
//                 (gear setting).
// The expression (cfg_lane_i + 1) gives the total number of lanes 
// (since cfg_lane_i is zero-based).
assign cfg_dwidth_w = (cfg_lane_r+1) * DPHY_GEAR;

// -----------------------------------------------------------------------------
// Calculates the effective word count cycles (recon_wccyc_w) based on the
// configured data width (cfg_dwidth_w). This determines how many cycles are
// needed to transmit WC bytes given the number of active lanes and DPHY gear.
// Uses shift operations for power-of-two data widths for efficiency.
//   - For 8 bits:   recon_wccyc_w = WC
//   - For 16 bits:  recon_wccyc_w = WC / 2
//   - For 32 bits:  recon_wccyc_w = WC / 4
//   - For 64 bits:  recon_wccyc_w = WC / 8
//   - Otherwise:    recon_wccyc_w = WC_BYTECYC (default calculation)
// Does not support x3 lanes for PHY mode only.
assign recon_wccyc_w = (cfg_dwidth_w == 8)  ? WC :
             (cfg_dwidth_w == 16) ? (WC >> 1) :
             (cfg_dwidth_w == 32) ? (WC >> 2) :
             (cfg_dwidth_w == 64) ? (WC >> 3) :
            WC_BYTECYC;

//-----------------------------------------------------------------------------
// Determines the effective word count cycle value.
// If reconfig is enabled (recon_en_i is true), use the reconstructed
// word count cycle (recon_wccyc_w). Otherwise, use the default word count
// cycle constant (WC_BYTECYC).
assign loc_wc_eff_w = recon_en_i ? recon_wccyc_w : WC_BYTECYC;


// -----------------------------------------------------------------------------
// Blocks
// -----------------------------------------------------------------------------
// -----------------------------------------------------------------------------
// FIFO Write Enable Logic
// Generates the FIFO write enable (fifo_wren_r). Asserted when enabled and 
// any TX interface signal (short/long packet or byte enable) is high. 
// Deasserted otherwise.
// -----------------------------------------------------------------------------
always @ (posedge tx_clk_i or negedge tx_reset_n_i) begin
  if (!tx_reset_n_i) begin
    fifo_wren_r <= 'h0;
  end
  else begin
    if (enable_i) begin
      if (tx_sp_en_i || tx_lp_en_i || tx_byte_en_i) begin
        fifo_wren_r <= 'h1;
      end
      else begin
        fifo_wren_r <= 'h0;
      end
    end
  end
end

// -----------------------------------------------------------------------------
// FIFO Write Data Logic
// Packs TX short/long packet or byte data into FIFO write data (fifo_d_wr_r).
// Short/long: {WC, DT, VC}. Byte: {byte data}. Zero-padded to FIFO_DWD.
// -----------------------------------------------------------------------------
always @ (posedge tx_clk_i or negedge tx_reset_n_i) begin
  if (!tx_reset_n_i) begin
    fifo_d_wr_r <= 'h0;
  end
  else begin
    if (tx_sp_en_i || tx_lp_en_i) begin
      fifo_d_wr_r <= {{FIFO_DWD-24{1'b0}},tx_wc_i,tx_dt_i,tx_vc_i};
    end
    else if (tx_byte_en_i) begin
      fifo_d_wr_r <= {{FIFO_DWD-DATA_WIDTH{1'b0}},tx_byte_data_i};
    end
  end
end

// -----------------------------------------------------------------------------
// FIFO Read Enable Logic
// Generates FIFO read enable (fifo_rden_r). Asserted when enabled, FIFO not 
// empty,and any RX interface signal (short/long packet or byte enable) is high.
// -----------------------------------------------------------------------------
always @ (posedge rx_clk_i or negedge rx_reset_n_i) begin
  if (!rx_reset_n_i) begin
    fifo_rden_r <= 'h0;
  end
  else begin
    if (enable_i && !fifo_empty_w) begin
      if (rx_sp_en_i || rx_lp_en_i || rx_byte_en_i) begin
        fifo_rden_r <= 'h1;
      end
      else begin
        fifo_rden_r <= 'h0;
      end
    end
    else begin
      fifo_rden_r <= 'h0;
    end
  end
end

// -----------------------------------------------------------------------------
// FIFO Read Enable Pipeline
// 3-stage pipeline for FIFO read enable (fifo_rden_q) to align timing for data
// comparison and improve timing closure.
// -----------------------------------------------------------------------------
always @ (posedge rx_clk_i or negedge rx_reset_n_i) begin
  if (!rx_reset_n_i) begin
    fifo_rden_q <= 'h0;
  end
  else begin
    fifo_rden_q[0] <= fifo_rden_r;
    fifo_rden_q[1] <= fifo_rden_q[0];
    fifo_rden_q[2] <= fifo_rden_q[1];
  end
end

// -----------------------------------------------------------------------------
// RX Short Packet Detection
// Sets rxsp_dtct_r sticky high when RX short packet detected and enabled.
// -----------------------------------------------------------------------------
always @ (posedge rx_clk_i or negedge rx_reset_n_i) begin
  if (!rx_reset_n_i) begin
    rxsp_dtct_r <= 'h0;
  end
  else begin
    if (rx_sp_en_i && enable_i) begin
      rxsp_dtct_r <= 'h1;
    end
    else begin
      rxsp_dtct_r <= rxsp_dtct_r;
    end
  end
end

// -----------------------------------------------------------------------------
// RX Long Packet Detection
// Sets rxlp_dtct_r sticky high when RX long packet detected and enabled.
// -----------------------------------------------------------------------------
always @ (posedge rx_clk_i or negedge rx_reset_n_i) begin
  if (!rx_reset_n_i) begin
    rxlp_dtct_r <= 'h0;
  end
  else begin
    if (rx_lp_en_i && enable_i) begin
      rxlp_dtct_r <= 'h1;
    end
    else begin
      rxlp_dtct_r <= rxlp_dtct_r;
    end
  end
end

// -----------------------------------------------------------------------------
// FIFO Read Detection Logic
// Sets rd_dtct_r sticky high when FIFO read occurs (fifo_rden_q[0]).
// -----------------------------------------------------------------------------
always @ (posedge rx_clk_i or negedge rx_reset_n_i) begin
  if (!rx_reset_n_i) begin
    rd_dtct_r <= 'h0;
  end
  else begin
    if (fifo_rden_q[0]) begin
      rd_dtct_r <= 'h1;
    end
    else begin
      rd_dtct_r <= rd_dtct_r;
    end
  end
end

// -----------------------------------------------------------------------------
// RX Data Buffer Logic
// Packs RX short/long packet or byte data into rx_d_buf_r for comparison.
// Short/long: {WC, DT, VC}. Byte: {byte data}. Zero-padded to FIFO_DWD.
// -----------------------------------------------------------------------------
always @ (posedge rx_clk_i or negedge rx_reset_n_i) begin
  if (!rx_reset_n_i) begin
    rx_d_buf_r <= 'h0;
  end
  else begin
    if (enable_i) begin
      if (rx_sp_en_i || rx_lp_en_i) begin
        rx_d_buf_r <= {{FIFO_DWD-24{1'b0}},rx_wc_i,rx_dt_i,rx_vc_i};
      end
      else if (rx_byte_en_i) begin
        rx_d_buf_r <= {{FIFO_DWD-DATA_WIDTH{1'b0}},rx_byte_data_i};
      end
    end
  end
end

// -----------------------------------------------------------------------------
// RX Data Buffer Pipeline
// 3-stage pipeline for RX data buffer (rx_d_buf_q0/1/2) to align with FIFO 
// output.
// -----------------------------------------------------------------------------
always @ (posedge rx_clk_i or negedge rx_reset_n_i) begin
  if (!rx_reset_n_i) begin
    rx_d_buf_q0 <= 'h0;
    rx_d_buf_q1 <= 'h0;
    rx_d_buf_q2 <= 'h0;
  end
  else begin
    rx_d_buf_q0 <= rx_d_buf_r;
    rx_d_buf_q1 <= rx_d_buf_q0;
    rx_d_buf_q2 <= rx_d_buf_q1;
  end
end

// -----------------------------------------------------------------------------
// FIFO Data Output Pipeline
// Pipeline register for FIFO output (fifo_d_rd_q) to align with RX data 
// pipeline.
// -----------------------------------------------------------------------------
always @ (posedge rx_clk_i or negedge rx_reset_n_i) begin
  if (!rx_reset_n_i) begin
    fifo_d_rd_q <= 'h0;
  end
  else begin
    fifo_d_rd_q <= fifo_d_rd_w;
  end
end

// -----------------------------------------------------------------------------
// Data Mismatch Checker
// Compares RX and FIFO data after pipeline delay. Sets d_mismatch_r sticky high
// if any bit mismatches when FIFO read occurs (fifo_rden_q[2]).
// -----------------------------------------------------------------------------
always @ (posedge rx_clk_i or negedge rx_reset_n_i) begin
  if (!rx_reset_n_i) begin
    d_mismatch_r     <= 'h0;
    d_mismatch_chk_r <= 'h0;
  end
  else begin
    if (!enable_i) begin
      d_mismatch_r <= 'h0;
    end
//    if (fifo_rden_q[2] && rx_d_buf_q2!=fifo_d_rd_q) begin
    else if (fifo_rden_q[2] && |(rx_d_buf_q2^fifo_d_rd_q)) begin
      d_mismatch_r     <= 'h1;
      d_mismatch_chk_r <= 'h1;
    end
    else begin
      d_mismatch_r     <= d_mismatch_r;
      d_mismatch_chk_r <= 'h0;
    end
  end
end

// -----------------------------------------------------------------------------
// TX Timeout Logic
// Asserts tx_timeout_r if no TX activity for SET_TO cycles. Resets on activity.
// -----------------------------------------------------------------------------
always @ (posedge tx_clk_i or negedge tx_reset_n_i) begin
  if (!tx_reset_n_i) begin
    tx_timeout_cnt_r <= 32'h0;
    tx_timeout_r     <= 1'b0;
  end
  else begin
    if (tx_lp_en_i || tx_sp_en_i || tx_byte_en_i) begin
      tx_timeout_cnt_r <= 32'h0;
      tx_timeout_r     <= 1'b0;
    end
    else begin
      if (tx_timeout_cnt_r == SET_TO) begin
        tx_timeout_r <= 1'b1;
      end
      else begin
        tx_timeout_cnt_r <= tx_timeout_cnt_r + 1;
        tx_timeout_r     <= 1'b0;
      end
    end
  end
end

// -----------------------------------------------------------------------------
// RX Timeout Logic
// Asserts rx_timeout_r if no RX activity for SET_TO cycles. Resets on activity.
// -----------------------------------------------------------------------------
always @ (posedge rx_clk_i or negedge rx_reset_n_i) begin
  if (!rx_reset_n_i) begin
    rx_timeout_cnt_r <= 32'h0;
    rx_timeout_r     <= 1'b0;
  end
  else begin
    if (rx_lp_en_i || rx_sp_en_i || rx_byte_en_i) begin
      rx_timeout_cnt_r <= 32'h0;
      rx_timeout_r     <= 1'b0;
    end
    else begin
      if (rx_timeout_cnt_r == SET_TO) begin
        rx_timeout_r <= 1'b1;
      end
      else begin
        rx_timeout_cnt_r <= rx_timeout_cnt_r + 1;
        rx_timeout_r     <= 1'b0;
      end
    end
  end
end

generate
  if (TX_INTF == "CSI2") begin
    // -------------------------------------------------------------------------
    // Frame Valid Logic (CSI2)
    // Sets fv_r high on Frame Start (FS_DT), low on Frame End (FE_DT) short 
    // packets.
    // -------------------------------------------------------------------------
    always @(posedge rx_clk_i or negedge rx_reset_n_i) begin
      if (!rx_reset_n_i) begin
        fv_r <= 1'b0;
      end
      else begin
        if (!enable_i) begin
          fv_r <= 1'b0;
        end
        else if (rx_sp_en_i && rx_dt_i == FS_DT) begin
          fv_r <= 1'b1;
        end
        else if (rx_sp_en_i && rx_dt_i == FE_DT) begin
          fv_r <= 1'b0;
        end
        else begin
          fv_r <= fv_r;
        end
      end
    end

    // -------------------------------------------------------------------------
    // DSI Sync Signals (CSI2 mode)
    // vync_r and hsync_r forced low in CSI2 mode.
    // -------------------------------------------------------------------------
    always @(posedge rx_clk_i or negedge rx_reset_n_i) begin
      if (!rx_reset_n_i) begin
        vync_r <= 1'b0;
        hsync_r <= 1'b0;
      end 
      else begin
        vync_r <= 1'b0;
        hsync_r <= 1'b0;
      end
    end

  end
  else begin

    // -------------------------------------------------------------------------
    // Vertical Sync Logic (DSI)
    // Sets vync_r high on VS_DT, low on VE_DT short packets.
    // -------------------------------------------------------------------------
    always @(posedge rx_clk_i or negedge rx_reset_n_i) begin
      if (!rx_reset_n_i) begin
        vync_r <= 1'b0;
      end 
      else begin
        if (!enable_i) begin
          vync_r <= 1'b0;
        end
        else if (rx_sp_en_i && rx_dt_i == VS_DT) begin
          vync_r <= 1'b1;
        end 
        else if (rx_sp_en_i && rx_dt_i == VE_DT) begin
          vync_r <= 1'b0;
        end 
        else begin
          vync_r <= vync_r;
        end
      end
    end

    // -------------------------------------------------------------------------
    // Horizontal Sync Logic (DSI)
    // Sets hsync_r high on HS_DT/VS_DT/VE_DT, low on HE_DT.
    // -------------------------------------------------------------------------
    always @(posedge rx_clk_i or negedge rx_reset_n_i) begin
      if (!rx_reset_n_i) begin
        hsync_r <= 1'b0;
      end 
      else begin
        if (!enable_i) begin
          hsync_r <= 1'b0;
        end
        else if (rx_sp_en_i && (rx_dt_i == HS_DT || 
                                rx_dt_i == VS_DT || rx_dt_i == VE_DT)) begin
          hsync_r <= 1'b1;
        end 
        else if (rx_sp_en_i && rx_dt_i == HE_DT) begin
          hsync_r <= 1'b0;
        end 
        else begin
          hsync_r <= hsync_r;
        end
      end
    end

    // -------------------------------------------------------------------------
    // Frame valid logic for DSI:
    // Assert on negative edge of vync_r, deassert on positive edge or enable_i 
    // low. Arbitrary, for compare purposes. In real DSI: Start of Frame: First 
    // line where DE is high after a vertical blanking period. End of Frame: 
    // Last line where DE is high before the next vertical blanking period.
    // -------------------------------------------------------------------------
    always @(posedge rx_clk_i or negedge rx_reset_n_i) begin
      if (!rx_reset_n_i) begin
        vync_r_q      <= 1'b0;
        fv_r <= 1'b0;
      end 
      else begin
        vync_r_q <= vync_r;
        // Use edge detect wires
        if (!enable_i) begin
          fv_r <= 1'b0;
        end 
        else if (vync_r_fall_w) begin
          fv_r <= 1'b1;
        end 
        else if (vync_r_rise_w) begin
          fv_r <= 1'b0;
        end 
        else begin
          fv_r <= fv_r;
        end
      end
    end
  end
endgenerate

// -----------------------------------------------------------------------------
// RX Byte Enable and Frame Valid Edge Detection Pipeline
// Pipelines rx_byte_en_i, fv_fall_w, and fv_r for edge detection and timing.
// -----------------------------------------------------------------------------
always @(posedge rx_clk_i or negedge rx_reset_n_i) begin
  if (!rx_reset_n_i) begin
    rx_byte_en_q <= 1'b0;
    fv_fall_q    <= 1'b0;
    fv_r_q       <= 1'b0;
  end else begin
    rx_byte_en_q <= rx_byte_en_i;
    fv_fall_q    <= fv_fall_w;
    fv_r_q       <= fv_r;
  end
end

// -----------------------------------------------------------------------------
// RX Byte Counter Logic
// Counts RX bytes during active frame (fv_r). Increments on rx_byte_en_i 
// rising edge. Resets when frame ends.
// -----------------------------------------------------------------------------
always @(posedge rx_clk_i or negedge rx_reset_n_i) begin
  if (!rx_reset_n_i) begin
    rx_line_cnt_r   <= 32'd0;
  end else begin
    if (!fv_r) begin
      rx_line_cnt_r <= 32'd0;
    end 
    else if (rx_byte_en_i && !rx_byte_en_q) begin
      rx_line_cnt_r <= rx_line_cnt_r + 1'b1;
    end
  end
end

// -----------------------------------------------------------------------------
// Latch RX Byte Count at End of Frame
// Latches rx_line_cnt_r into line_cnt_latched_r on falling edge of fv_r.
// -----------------------------------------------------------------------------
always @(posedge rx_clk_i or negedge rx_reset_n_i) begin
  if (!rx_reset_n_i) begin
    line_cnt_latched_r  <= 32'd0;
  end 
  else begin
    // Latch rx_line_cnt_r when fv_r transitions from 1 to 0
    if (fv_fall_w) begin
      line_cnt_latched_r <= rx_line_cnt_r;
    end
  end
end

// -----------------------------------------------------------------------------
// Line Count Checker
// Compares latched RX line count to ACT_NUM_LINE after frame ends. Sets error 
// if mismatch. Only applicable to PKTMODE == "ON".
// -----------------------------------------------------------------------------
always @(posedge rx_clk_i or negedge rx_reset_n_i) begin
  if (!rx_reset_n_i) begin
    line_cnt_err_r  <= 1'b0;
  end 
  else begin
    // Compare one clock after falling edge, when line_cnt_latched_r is updated
    if (fv_fall_q && enable_i) begin
      if (line_cnt_latched_r != ACT_NUM_LINE) begin
        line_cnt_err_r <= 1'b1;
      end 
    end 
    else if (!enable_i) begin
      line_cnt_err_r <= 1'b0;
    end
  end
end

// -----------------------------------------------------------------------------
// Enable Signal Pipeline
// Pipelines enable_i into enable_q (rx_clk_i domain) for edge detection and
// stable enable logic. Used for detecting rising edge of enable_i.
// -----------------------------------------------------------------------------
always @(posedge rx_clk_i or negedge rx_reset_n_i) begin
  if (!rx_reset_n_i)
    enable_q <= 1'b0;
  else
    enable_q <= enable_i;
end


// -----------------------------------------------------------------------------
// Lane Configuration Register Logic
// Latches the value of cfg_lane_i into cfg_lane_r on the rising edge of enable_i
// (detected by en_rise_w). This ensures the lane configuration is captured and
// held stable for use in data width calculations and protocol logic. The value
// is only updated when enable_i transitions from low to high, and is reset on
// rx_reset_n_i deassertion.
// -----------------------------------------------------------------------------
always @(posedge rx_clk_i or negedge rx_reset_n_i) begin
  if (!rx_reset_n_i) begin
    cfg_lane_r  <= 2'b00;
  end 
  else begin
    // cfg_lane_i is already stable before enable_i asserts
    if (en_rise_w) begin
      cfg_lane_r <= cfg_lane_i;
    end 
  end
end

// -----------------------------------------------------------------------------
// RX Valid Byte Counter and Comparison Logic
// Counts valid RX bytes. On rx_byte_en_i falling edge, compares to expected 
// count. Sets error if mismatch or overflow. Sticky until disabled.
// Only applicable to PKTMODE == "ON".
// -----------------------------------------------------------------------------
always @(posedge rx_clk_i or negedge rx_reset_n_i) begin
  if (!rx_reset_n_i) begin
    rx_valid_byte_cnt_r <= 16'd0;
    rx_bytecnt_err_r    <= 1'b0;
  end else begin
    // Counter logic
    if (rx_byte_en_i) begin
      rx_valid_byte_cnt_r <= rx_valid_byte_cnt_r + 1'b1;
    end else begin
      rx_valid_byte_cnt_r <= 16'd0;
    end

    if (!enable_i) begin
      rx_bytecnt_err_r <= 1'b0;
    end
    else begin
      if (PKTMODE == "ON") begin
        if (rx_valid_byte_cnt_r > (loc_wc_eff_w) || 
            (rx_byten_fall_w && rx_valid_byte_cnt_r != (loc_wc_eff_w))) begin
          rx_bytecnt_err_r <= 1'b1;
        end
      end
      else begin
        rx_bytecnt_err_r <= 1'b0;
      end
    end
  end
end


// -----------------------------------------------------------------------------
// Submodule Instantiations
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Dual-Clock FIFO Instantiation
// This instantiates a parameterized dual-clock FIFO (pmi_fifo_dc) for 
// synchronizing data between the TX and RX clock domains. The FIFO is 
// configured for the required data width, depth, and implementation style. 
// It connects the TX write interface and RX read interface, providing 
// empty/full status flags.
// -----------------------------------------------------------------------------
pmi_fifo_dc #(
  .pmi_data_width_w      (FIFO_DWD     ),
  .pmi_data_width_r      (FIFO_DWD     ),
  .pmi_data_depth_w      (FIFO_DEPTH   ),
  .pmi_data_depth_r      (FIFO_DEPTH   ),
  .pmi_full_flag         (FIFO_DEPTH   ),
  .pmi_empty_flag        (0            ),
  .pmi_almost_full_flag  (FIFO_DEPTH-1 ),
  .pmi_almost_empty_flag (1            ),
  .pmi_regmode           ("reg"        ),
  .pmi_oreg_impl         ("LUT"        ),
  .pmi_resetmode         ("async"      ),
  .pmi_family            (FAMILY       ),
  .pmi_implementation    (FIFO_IMPL    ),
  .module_type           ("pmi_fifo_dc")
) pmi_fifo_dc_inst       (
  .Data                  (fifo_d_wr_r   ),
  .WrClock               (tx_clk_i      ),
  .RdClock               (rx_clk_i      ),
  .WrEn                  (fifo_wren_r   ),
  .RdEn                  (fifo_rden_r   ),
  .Reset                 (~tx_reset_n_i ),
  .RPReset               (~rx_reset_n_i ),
  .Q                     (fifo_d_rd_w   ),
  .Empty                 (fifo_empty_w  ),
  .Full                  (fifo_full_w   ),
  .AlmostEmpty           (              ),
  .AlmostFull            (              )
);

endmodule