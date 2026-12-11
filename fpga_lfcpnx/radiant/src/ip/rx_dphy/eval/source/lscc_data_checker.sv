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
// Module: lscc_data_checker
// -----------------------------------------------------------------------------
// Description:
//   The lscc_data_checker module is designed to verify the integrity of data
//   transmission between a transmitter (TX) and receiver (RX) in a MIPI 
//   protocol. It compares the expected TX data stream with the actual RX data
//   stream, detecting mismatches, protocol errors, and FIFO status. The module 
//   supports error injection for validation, configurable packet/line 
//   parameters, and adapts to different interface and protocol modes. It 
//   outputs status and error signals for system-level monitoring and debugging.
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Module Declaration and Parameters
// -----------------------------------------------------------------------------
module lscc_data_checker #(
  parameter PKTMODE         = "ON",         // Packet mode: "ON" or "OFF"
  parameter TX_INTF         = "CSI2",       // TX interface type
  parameter VC              = 2'h0,         // Virtual channel
  parameter WC              = 16'd1920,     // Word count (payload size)
  parameter ACT_NUM_LINE    = 2,            // Number of active lines per frame
  parameter VSYNC_WD        = 3,            // VSYNC width
  parameter VSYNC_BP        = 2,            // VSYNC back porch
  parameter VSYNC_FP        = 2,            // VSYNC front porch
  parameter SET_TO          = 32'hFFFF_FFFF,// Timeout value
  parameter DATA_WIDTH      = 8,            // Data width in bits
  parameter FIFO_DEPTH      = 512,          // FIFO depth
  parameter FIFO_IMPL       = "EBR",        // FIFO implementation: EBR, HARD_IP, LUT
  parameter FAMILY          = "LAV-AT",     // Device family
  parameter RX_CIL          = "SOFT",       // RX CIL mode: SOFT or HARD
  parameter DPHY_GEAR       = 8             // D-PHY gear
) (
  input                    enable_i,         // Enable checker
  input                    recon_en_i,       // Enable reconfig mode
  input [1:0]              cfg_lane_i,       // Configured lane count
  input                    insert_err_i,     // Insert error in TX data
  output                   d_mismatch_o,     // Data mismatch detected
  output                   d_rxdtct_o,       // RX data detected
  output                   d_rxspdtct_o,     // RX sync pattern detected
  output                   d_rxlpdtct_o,     // RX low-power detected
  output                   d_to_o,           // Timeout detected
  output                   d_lncnterr_o,     // Line count error detected
  output                   d_bytecnterr_o,   // Byte count error detected
  output                   fifo_empty_o,     // FIFO empty flag
  output                   fifo_full_o,      // FIFO full flag
  // Tx (to IP: Expected)
  input                    tx_lp_en_i,       // TX long packet enable
  input                    tx_sp_en_i,       // TX short packet enable
  input [1:0]              tx_vc_i,          // TX virtual channel
  input [5:0]              tx_dt_i,          // TX data type
  input [15:0]             tx_wc_i,          // TX word count
  input                    tx_byte_en_i,     // TX byte enable
  input [DATA_WIDTH-1:0]   tx_byte_data_i,   // TX byte data

  // Rx (from IP : Actual)
  input                    rx_lp_en_i,       // RX long packet enable
  input                    rx_sp_en_i,       // RX short packet enable
  input [1:0]              rx_vc_i,          // RX virtual channel
  input [5:0]              rx_dt_i,          // RX data type
  input [15:0]             rx_wc_i,          // RX word count
  input                    rx_byte_en_i,     // RX byte enable
  input [DATA_WIDTH-1:0]   rx_byte_data_i,   // RX byte data
  // System
  input                    rx_clk_i,         // RX system clock
  input                    rx_reset_n_i,     // RX active-low reset
  input                    tx_clk_i,         // TX system clock
  input                    tx_reset_n_i      // TX active-low reset
);

// -----------------------------------------------------------------------------
// Local Parameters
// -----------------------------------------------------------------------------
// Number of data cycles per packet payload 
localparam WC_CYLE = WC/(DATA_WIDTH/8);

// -----------------------------------------------------------------------------
// Registers
// -----------------------------------------------------------------------------
reg                   rx_byte_en_r;         // Registered RX byte enable signal
reg [16:0]            pyld_cnt_r;           // Payload byte counter for RX

// -----------------------------------------------------------------------------
// Wires
// -----------------------------------------------------------------------------
wire                  bchk_mismatch_w;      // data mismatch detected
wire                  bchk_empty_w;         // FIFO empty flag
wire                  bchk_full_w;          // FIFO full flag
wire                  bchk_rxdtct_w;        // RX data detected
wire                  bchk_rxspdtct_w;      // RX short packet detected
wire                  bchk_rxlpdtct_w;      // RX long packet detected
wire                  bchk_to_w;            // timeout detected
wire                  bchk_lncnterr_w;      // line count error detected
wire                  bchk_bytecnterr_w;    // byte count error detected

wire [DATA_WIDTH-1:0] c_txbyte_data_w;      // TX byte data
wire                  c_rxpkten_w;          // RX packet enable

// -----------------------------------------------------------------------------
// Assignments
// -----------------------------------------------------------------------------
assign d_mismatch_o   = bchk_mismatch_w;    // Output: Data mismatch detected
assign fifo_empty_o   = bchk_empty_w;       // Output: FIFO empty flag
assign fifo_full_o    = bchk_full_w;        // Output: FIFO full flag
assign d_rxdtct_o     = bchk_rxdtct_w;      // Output: RX data detected
assign d_rxspdtct_o   = bchk_rxspdtct_w;    // Output: RX sync pattern detected
assign d_rxlpdtct_o   = bchk_rxlpdtct_w;    // Output: RX low-power detected
assign d_to_o         = bchk_to_w;          // Output: Timeout detected
assign d_lncnterr_o   = bchk_lncnterr_w;    // Output: Line count error detected
assign d_bytecnterr_o = bchk_bytecnterr_w;  // Output: Byte count error detected

// -----------------------------------------------------------------------------
// Assigns the value to c_txbyte_data_w based on the insert_err_i signal.
// If insert_err_i is asserted (1), the value of tx_byte_data_i is 
// bitwise inverted (~) to simulate or inject an error.
// If insert_err_i is deasserted (0), c_txbyte_data_w simply passes 
// through the value of tx_byte_data_i without modification.
assign c_txbyte_data_w = insert_err_i==1 ? ~tx_byte_data_i : tx_byte_data_i;

// -----------------------------------------------------------------------------
// When CIL Bypass is unchecked, hard-DPHY does not output the 
// synchronization pattern ‘B8 and first byte is replaced with a dummy byte 
// and must be ignored.
// For this mode, Rx also transmits the trail and HS-EXIT. To simplify the test,
// only valid data based on WC are compared when 
// PKTMODE=="OFF" && RX_CIL=="HARD" 
assign c_rxpkten_w = (PKTMODE=="OFF" && RX_CIL=="HARD") ? rx_byte_en_r :
                                                          rx_byte_en_i;
// -----------------------------------------------------------------------------
// Blocks
// -----------------------------------------------------------------------------
// -----------------------------------------------------------------------------
// RX Byte Enable Register and Payload Counter
// This always block tracks the number of received bytes in a packet payload
// and generates a registered RX byte enable signal (rx_byte_en_r) for use
// in special modes (e.g., PKTMODE=="OFF" && RX_CIL=="HARD").
// - On reset, both the payload counter (pyld_cnt_r) and rx_byte_en_r are 
//   cleared.
// - When rx_byte_en_i is low, both are cleared (waiting for new packet).
// - When rx_byte_en_i is high and the payload counter is less than WC_CYLE,
//   the counter increments and rx_byte_en_r is asserted.
// - Once the payload counter reaches WC_CYLE, rx_byte_en_r is deasserted.
// -----------------------------------------------------------------------------
always @(posedge rx_clk_i or negedge rx_reset_n_i) begin
  if (!rx_reset_n_i) begin
    pyld_cnt_r  <= 'h0;
    rx_byte_en_r <= 'h0;
  end
  else begin
    if (!rx_byte_en_i) begin
      pyld_cnt_r  <= 'h0;
      rx_byte_en_r <= 'h0;
    end
    else if (pyld_cnt_r < WC_CYLE && rx_byte_en_i) begin
      pyld_cnt_r  <= pyld_cnt_r+1;
      rx_byte_en_r <= 'h1;
    end
    else begin
      pyld_cnt_r  <= pyld_cnt_r;
      rx_byte_en_r <= 'h0;
    end
  end
end

// -----------------------------------------------------------------------------
// Submodule Instantiations
// -----------------------------------------------------------------------------
//------------------------------------------------------------------------------
// lscc_byte_check Submodule Instantiation
// This submodule compares the expected TX data stream with the actual RX data
// stream, checking for mismatches, FIFO status, timeouts, and protocol errors.
//------------------------------------------------------------------------------
lscc_byte_check #(
  .PKTMODE          (PKTMODE               ),
  .TX_INTF          (TX_INTF               ),
  .VC               (VC                    ),
  .WC               (WC                    ),
  .ACT_NUM_LINE     (ACT_NUM_LINE          ),
  .VSYNC_WD         (VSYNC_WD              ),
  .VSYNC_BP         (VSYNC_BP              ),
  .VSYNC_FP         (VSYNC_FP              ),
  .SET_TO           (SET_TO                ),
  .DATA_WIDTH       (DATA_WIDTH            ),
  .FIFO_DEPTH       (FIFO_DEPTH            ),
  .FIFO_IMPL        (FIFO_IMPL             ),
  .FAMILY           (FAMILY                ),
  .DPHY_GEAR        (DPHY_GEAR             )
) byte_check_inst   (
  .enable_i         (enable_i              ),
  .recon_en_i       (recon_en_i            ),
  .cfg_lane_i       (cfg_lane_i            ),
  .d_mismatch_o     (bchk_mismatch_w       ),
  .d_rxdtct_o       (bchk_rxdtct_w         ),
  .d_rxspdtct_o     (bchk_rxspdtct_w       ),
  .d_rxlpdtct_o     (bchk_rxlpdtct_w       ),
  .timeout_o        (bchk_to_w             ),
  .line_cnt_err_o   (bchk_lncnterr_w       ),
  .bytecnt_err_o    (bchk_bytecnterr_w     ),
  .fifo_empty_o     (bchk_empty_w          ),
  .fifo_full_o      (bchk_full_w           ),
  // Expected
  .tx_lp_en_i       (tx_lp_en_i            ),
  .tx_sp_en_i       (tx_sp_en_i            ),
  .tx_vc_i          (tx_vc_i               ),
  .tx_dt_i          (tx_dt_i               ),
  .tx_wc_i          (tx_wc_i               ),
  .tx_byte_en_i     (tx_byte_en_i          ),
  .tx_byte_data_i   (c_txbyte_data_w       ),
  // Actual
  .rx_lp_en_i       (rx_lp_en_i            ),
  .rx_sp_en_i       (rx_sp_en_i            ),
  .rx_vc_i          (rx_vc_i               ),
  .rx_dt_i          (rx_dt_i               ),
  .rx_wc_i          (rx_wc_i               ),
  .rx_byte_en_i     (c_rxpkten_w           ),
  .rx_byte_data_i   (rx_byte_data_i        ),

  .rx_clk_i         (rx_clk_i              ),      
  .rx_reset_n_i     (rx_reset_n_i          ),
  .tx_clk_i         (tx_clk_i              ),      
  .tx_reset_n_i     (tx_reset_n_i          )
);

endmodule