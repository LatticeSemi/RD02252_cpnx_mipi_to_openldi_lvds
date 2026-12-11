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
// Module: lscc_byte_gen
// Description:
// This module generates MIPI CSI-2/DSI compliant byte streams for test and
// validation purposes. It supports both packetized (PKTMODE=="ON") and
// non-packetized (PKTMODE=="OFF") operation, with selectable interface
// (CSI2/DSI), data width, and pattern generation modes.
//
// Features:
// - Supports CSI-2 and DSI interfaces with configurable virtual channel, 
//   word count, and data type.
// - Handles both HARD and SOFT CIL modes for TX IP integration.
// - Generates incrementing or fixed byte patterns for payload data.
// - Supports short packet generation for frame/line/sync events.
// - Dynamically masks output data based on active byte lanes (DATA_WIDTH).
// - Handles reconfiguration of data width and word count on-the-fly.
// - Provides handshake and ready synchronization with external IP.
// - Implements state machines for packet/line/frame sequencing per MIPI spec.
//
// Limitations:
//    Blanking is not adjustable. Data is sent as soon as TX IP is ready
//           to receive data via handshake
//    CSI2 - non-adjustable blanking, event gaps
//    DSI  - sync pulses
//------------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Module Declaration and Parameters
// -----------------------------------------------------------------------------
module lscc_byte_gen #(
  parameter TX_CIL          = "SOFT",      // TX CIL mode: "SOFT" or "HARD"
  parameter PKTMODE         = "ON",        // Packet mode: "ON" or "OFF"
  parameter DPHY_GEAR       = 8,           // DPHY gear width (bits per lane)
  parameter TX_INTF         = "CSI2",      // TX interface: "CSI2" or "DSI"
  parameter VC              = 2'h0,        // Virtual channel
  parameter WC              = 16'd1920,    // Word count (pixels per line)
  parameter ACT_DT          = 6'h3F,       // Active data type
  parameter DATA_WIDTH      = 8,           // Data bus width
  parameter BYTE_PTRN_MODE  = 1'b0,        // 0: Increment pattern, 
                                           // 1: Fixed pattern
  parameter [7:0] BYTE_PTRN = 8'hAA,       // Fixed byte pattern value
  parameter LINE_SP_EN      = 1,           // Enable line short packet for CSI-2
  parameter ACT_NUM_LINE    = 2,           // Number of active lines per frame
  parameter VSYNC_WD        = 3,           // VSYNC width
  parameter VSYNC_BP        = 2,           // VSYNC back porch
  parameter VSYNC_FP        = 2,           // VSYNC front porch
  parameter TXRDY_WAIT      = 2,           // Wait cycles after TREADY assertion
  parameter FAMILY          = "LAV-AT"     // Device family
) (
  input                    enable_i,       // Enable input
  input                    patt_mode_i,    // Pattern mode: 0 - Increment, 
                                           // 1 - Fixed (BYTE_PTRN)
  input [1:0]              cfg_lane_i,     // Lane configuration: 
                                           // 2'b00:x1, 2'b01:x2, 
                                           // 2'b10:x3, 2'b11:x4
  input                    ctrl_ready_i,   // Control ready input (from IP)
  input                    ready_i,        // Ready input (from IP)
  input                    d_hs_en_i,      // Data high-speed enable input
                                           // (for PKTMODE OFF/HARD)
  input                    recon_en_i,     // Reconfiguration enable input
  output                   lp_en_o,        // Long packet enable output
  output                   sp_en_o,        // Short packet enable output
  output [1:0]             vc_o,           // Virtual channel output
  output [5:0]             dt_o,           // Data type output
  output [15:0]            wc_o,           // Word count output
  output                   byte_en_o,      // Byte enable output (data valid)
  output [DATA_WIDTH-1:0]  byte_data_o,    // Byte data output (payload)
  output [DATA_WIDTH-1:0]  pkt_data_o,     // Packet data output (fPKTMODE OFF)
  output                   pkt_en_o,       // Packet enable output (PKTMODE OFF)
  output                   d_hs_en_o,      // Data high-speed enable output
  // System
  input                    clk_i,          // System clock
  input                    reset_n_i       // Active-low synchronous reset
);

// -----------------------------------------------------------------------------
// Local Parameters
// -----------------------------------------------------------------------------
// -----------------------------------------------------------------------------
// WC_CYLE: Number of bytes per line (word count divided by number of bytes 
//          per data bus width).
//          Used to determine how many bytes to generate per line/frame.
//          Example: For WC=1920 and DATA_WIDTH=8, WC_CYLE=1920/(8/8)=1920.
//                   For WC=1920 and DATA_WIDTH=16, WC_CYLE=1920/(16/8)=960.
localparam WC_CYLE       = WC/(DATA_WIDTH/8);

// -----------------------------------------------------------------------------
// TOTAL_H: Total number of horizontal timing intervals per frame.
//          Sum of VSYNC width, VSYNC back porch, number of active lines, 
//          and VSYNC front porch.
//          Used for DSI short packet state machine to determine frame timing.
localparam TOTAL_H       = VSYNC_WD + VSYNC_BP + ACT_NUM_LINE + VSYNC_FP;

// -----------------------------------------------------------------------------
// State Machine State Definitions
// STATE_WD: Number of bits required to encode all states in the 
// main state machine.
localparam STATE_WD = 3;

// Common states
localparam IDLE     = 0; // Idle state, waiting for enable and handshake
localparam PYLD     = 5; // Payload state, generating data bytes
// CSI-2 specific states
localparam FV_S     = 1; // Frame Start (FS) short packet state
localparam LV_S     = 2; // Line Start (LS) short packet state
localparam LV_E     = 3; // Line End (LE) short packet state
localparam FV_E     = 4; // Frame End (FE) short packet state
// DSI specific states
localparam VS_S     = 1; // Vertical Sync Start (VS) short packet state
localparam HS_S     = 2; // Horizontal Sync Start (HS) short packet state
localparam HS_E     = 3; // Horizontal Sync End (HE) short packet state
localparam VS_E     = 4; // Vertical Sync End (VE) short packet state

// -----------------------------------------------------------------------------
// PKTMODE == OFF (SOFT_CIL) state machine states
localparam SYNC      = 1; // Synchronization state (send sync code)
localparam PKT_INIT  = 2; // Packet initialization state
localparam PKT_TRAIL = 3; // Packet trailing state (send trailing bytes)
localparam PKT_DONE  = 4; // Packet done state (wait for next packet)


// -----------------------------------------------------------------------------
// DSI Short Packet Data Types (Vertical/Horizontal Sync Start/End)
// These are used for DSI interface short packet state machine.
localparam VS_DT = 6'h01; // Vertical Sync Start
localparam VE_DT = 6'h11; // Vertical Sync End
localparam HS_DT = 6'h21; // Horizontal Sync Start
localparam HE_DT = 6'h31; // Horizontal Sync End

// -----------------------------------------------------------------------------
// CSI-2 Short Packet Data Types (Frame/Line Start/End)
// These are used for CSI-2 interface short packet state machine.
localparam FS_DT = 6'h00; // Frame Start
localparam FE_DT = 6'h01; // Frame End
localparam LS_DT = 6'h02; // Line Start
localparam LE_DT = 6'h03; // Line End

// -----------------------------------------------------------------------------
// IP requires a 3-cycle delay before driving BYTE_EN.
// 1 delay is already allotted for byte_en_o, so set LP_DLY to 2 for 
// internal delay.
localparam LP_DLY = 2;


// -----------------------------------------------------------------------------
// SYNC_CODE: 16-bit synchronization code used in SOFT_CIL mode when 
// PKTMODE is OFF.
// The value {8'hB8, 8'h0} is used as the sync pattern for packet initialization.
localparam [15:0] SYNC_CODE = {8'hB8,8'h0};

// -----------------------------------------------------------------------------
// Registers
// -----------------------------------------------------------------------------
reg [TXRDY_WAIT-1:0] ready_q;           // TX ready signal synchronization
reg                  ctrl_ready_r;      // Synchronized control ready input

reg [STATE_WD-1:0]   nstate_c;          // Next state for main state machine
reg [STATE_WD-1:0]   cstate_r;          // Current state for main state machine

reg                  enable_q;          // Synchronized enable input
reg                  rise_dtct_r;       // Rising edge detect for ready signal

reg                  gen_en_r;          // Byte generation enable
reg [15:0]           byte_cntr_r;       // Byte counter for payload generation
reg [LP_DLY-1:0]     lp_en_q;           // Delayed lp en for timing alignment

reg                  sp_en_c;           // Next value for short packet enable
reg                  sp_en_r;           // Registered short packet enable
reg [1:0]            vc_c;              // Next value for virtual channel
reg [1:0]            vc_r;              // Registered virtual channel
reg [5:0]            dt_c;              // Next value for data type
reg [5:0]            dt_r;              // Registered data type
reg [15:0]           wc_c;              // Next value for word count
reg [15:0]           wc_r;              // Registered word count
reg                  lp_en_c;           // Next value for low-power enable
reg                  lp_en_r;           // Registered low-power enable
reg                  pkt_en_c;          // Next value for packet enable
reg                  pkt_en_r;          // Registered packet enable
reg                  pkt_en_q;          // Previous value of packet enable
reg                  pkten_q;           // Registered packet enable for HARD CIL
reg [DATA_WIDTH-1:0] pkt_data_c;        // Next value for packet data
reg [DATA_WIDTH-1:0] pkt_data_r;        // Registered packet data
reg [DATA_WIDTH-1:0] pkt_data_d;        // Masked packet data output
reg                  fsmctrl_rdy_c;     // Next value for FSM control ready
reg                  fsmctrl_rdy_r;     // Registered FSM control ready

reg [15:0]           pkt_cnt_r;         // Packet byte counter for 
                                        // non-packetized mode

reg [15:0]           line_cntr_r;       // Line counter for frame/line tracking
reg [15:0]           hs_cntr_r;         // Horizontal sync counter for DSI 
                                        // short packets

reg [DATA_WIDTH-1:0] byte_data_r;       // Generated byte data output
reg                  byte_en_r;         // Byte data valid flag

reg                  patt_mode_q;       // Synchronized pattern mode input

reg [15:0]           byte_cnt_tgt_r;    // Target byte count for current 
                                        // line/frame

reg [63:0]           byteval_r;         // Byte lane mask for active data width

reg [6:0]           cfg_dwidth_q;

// -----------------------------------------------------------------------------
// Wires
// -----------------------------------------------------------------------------
wire                 cnt_en_w;      // Enable signal for packet counter in 
                                    // non-packetized mode (PKTMODE=="OFF"). 
wire                 pkten_w;       // Packet enable signal for HARD CIL mode 
                                    // in non-packetized operation. 
wire [6:0]           cfg_dwidth_w;  // Effective data bus width in bits, based 
                                    // on lane configuration and DPHY_GEAR. 
                                    // Maximum value is 64.
wire [15:0]          recon_wccyc_w; // Reconfigured word count per cycle, 
                                    // used when reconfiguration is enabled. 
                                    // Adjusts WC_CYLE based on current data 
                                    // width for PKTMODE == ON.

// -----------------------------------------------------------------------------
// Assignments
// -----------------------------------------------------------------------------
// -----------------------------------------------------------------------------
// Output Assignments
// Assign internal registers to output ports for external access.
assign lp_en_o       = lp_en_r;        // Long packet enable output
assign sp_en_o       = sp_en_r;        // Short packet enable output
assign vc_o          = vc_r;           // Virtual channel output
assign dt_o          = dt_r;           // Data type output
assign wc_o          = wc_r;           // Word count output
assign byte_en_o     = byte_en_r;      // Byte enable output (data valid)
assign byte_data_o   = byte_data_r;    // Byte data output (payload)
assign pkt_data_o    = pkt_data_d;     // Packet data output (for PKTMODE OFF)

// -----------------------------------------------------------------------------
// When PKTMODE=="OFF" && TX_CIL=="HARD", IP behaves differently based on 
// Section 2.6 of IPUG-02080
// Output assignment for packet enable signal.
assign pkt_en_o      = (PKTMODE=="OFF" && TX_CIL=="HARD") ? pkten_q :
                              pkt_en_q;

// -----------------------------------------------------------------------------
// Output assignment for data high-speed enable signal.
assign d_hs_en_o     = (PKTMODE=="OFF" && TX_CIL=="HARD") ? fsmctrl_rdy_r : 
                              ctrl_ready_r;

// -----------------------------------------------------------------------------
// Packet counter enable logic
// cnt_en_w is asserted to increment the packet byte counter (pkt_cnt_r).
// - For PKTMODE=="OFF" and TX_CIL=="HARD", cnt_en_w is driven by d_hs_en_i.
// - Otherwise, cnt_en_w is driven by pkt_en_r (packet enable register).
assign cnt_en_w      = (PKTMODE=="OFF" && TX_CIL=="HARD") ? d_hs_en_i : 
                              pkt_en_r;

// -----------------------------------------------------------------------------
// Used only for (PKTMODE=="OFF" && TX_CIL=="HARD")
assign pkten_w       = d_hs_en_i & ~(~pkt_en_r & pkt_en_q);

// -----------------------------------------------------------------------------
// Optimize: Use shift instead of division for power-of-two denominators
// recon_wccyc_w is used for PKTMODE == ON only.
// Does not support x3 lanes, which is for PHY mode only.
assign cfg_dwidth_w = (cfg_lane_i+1) * DPHY_GEAR;
assign recon_wccyc_w = (cfg_dwidth_q == 8)  ? WC :
                       (cfg_dwidth_q == 16) ? (WC >> 1) :
                       (cfg_dwidth_q == 32) ? (WC >> 2) :
                       (cfg_dwidth_q == 64) ? (WC >> 3) :
                        WC_CYLE;

// -----------------------------------------------------------------------------
// Blocks
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Synchronize enable input to internal register
// -----------------------------------------------------------------------------
always @ (posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    enable_q <= 'h0;
  end
  else begin
    enable_q <= enable_i;
  end
end

// -----------------------------------------------------------------------------
// Synchronize pattern mode input to internal register
// -----------------------------------------------------------------------------
always @ (posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    patt_mode_q <= BYTE_PTRN_MODE;
  end
  else begin
    patt_mode_q <= patt_mode_i;
  end
end

// -----------------------------------------------------------------------------
// Synchronize cfg_dwidth_w to internal register
// -----------------------------------------------------------------------------
always @ (posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    cfg_dwidth_q <= 'h0;
  end
  else begin
    cfg_dwidth_q <= cfg_dwidth_w;
  end
end

// -----------------------------------------------------------------------------
// Data request to IP done
// Synchronize control ready input to internal register.
// ctrl_ready_r is set when ctrl_ready_i is asserted, cleared on rise_dtct_r.
// -----------------------------------------------------------------------------
always @ (posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    ctrl_ready_r <= 'h0;
  end
  else begin
    if (ctrl_ready_i) begin
      ctrl_ready_r <= 'h1;
    end
    else if (rise_dtct_r) begin
      ctrl_ready_r <= 'h0;
    end
  end
end

// -----------------------------------------------------------------------------
// TX ready buffer
// TX ready buffer: Shift register to synchronize the ready_i signal
// -----------------------------------------------------------------------------
always @ (posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    ready_q <= 'h0;
  end
  else begin
    ready_q <= {ready_q[TXRDY_WAIT-2:0],ready_i};
  end
end

// -----------------------------------------------------------------------------
// Short Packet Gen Pulse
// Detects a rising edge on the ready_i signal (synchronized through ready_q).
// Sets rise_dtct_r high for one clock cycle when a rising edge is detected.
// -----------------------------------------------------------------------------
always @ (posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    rise_dtct_r <= 'h0;
  end
  else begin
    if (ready_q[TXRDY_WAIT-2] && !ready_q[TXRDY_WAIT-1]) begin
      rise_dtct_r <= 'h1;
    end
    else begin
      rise_dtct_r <= 'h0;
    end
  end
end

// -----------------------------------------------------------------------------
// Line Counter
// Keeps track of the current line number within a frame.
// Resets the line counter at the end of frame (FE_DT for CSI2, VS_S for DSI).
// Increments the line counter when lp_en_r is asserted (start of active line).
// -----------------------------------------------------------------------------
always @ (posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    line_cntr_r <= 'h0;
  end
  else begin
    if (sp_en_r && ((TX_INTF == "CSI2" && dt_r==FE_DT) || 
                    (TX_INTF == "DSI" && dt_r==VS_S))) begin
      line_cntr_r <= 'h0;
    end
    else if (lp_en_r) begin
      line_cntr_r <= line_cntr_r + 1;
    end
  end
end

// -----------------------------------------------------------------------------
// Shift register to delay lp_en_r by LP_DLY cycles, used for timing alignment
// -----------------------------------------------------------------------------
always @ (posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    lp_en_q <= 'h0;
  end
  else begin
    lp_en_q <= {lp_en_q[LP_DLY-2:0],lp_en_r};
  end
end

// -----------------------------------------------------------------------------
// Byte count target logic
// Updates byte_cnt_tgt_r with the target number of bytes to generate for 
// the current line/frame.
// If recon_en_i is asserted, multiplies WC_CYLE by RECON_NUMLANE to adjust 
// the target count.
// Otherwise, sets byte_cnt_tgt_r to WC_CYLE.
// -----------------------------------------------------------------------------
always @ (posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    byte_cnt_tgt_r <= 'h0;
  end
  else begin
    if (lp_en_q[LP_DLY-1]) begin
      if (recon_en_i) begin
        byte_cnt_tgt_r <= recon_wccyc_w - 1;
      end 
      else begin
        byte_cnt_tgt_r <= (WC_CYLE) - 1;
      end
    end
  end
end

// -----------------------------------------------------------------------------
// Byte generation enable and counter logic
// gen_en_r is asserted when the delayed lp_en_q signal is high, enabling 
// byte generation.
// byte_cntr_r counts the number of bytes generated for the current line/frame.
// When the required number of bytes (WC_CYLE) is reached, gen_en_r is 
// deasserted and byte_cntr_r is reset.
// -----------------------------------------------------------------------------
always @ (posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    gen_en_r    <= 'h0;
    byte_cntr_r <= 'h0;
  end
  else begin
    if (lp_en_q[LP_DLY-1]) begin
      gen_en_r <= 'h1;
    end
    // True when byte_cntr_r equals byte_cnt_tgt_r (byte_cntr_r==byte_cnt_tgt_r).
    else if (~(|(byte_cntr_r^byte_cnt_tgt_r))) begin
      gen_en_r <= 'h0;
    end

    if (gen_en_r) begin
      byte_cntr_r <= byte_cntr_r+1;
    end
    else begin
      byte_cntr_r <= 'h0;
    end
  end
end

// -----------------------------------------------------------------------------
// Byte Data Generation and Valid Flag
// This always block generates the output byte data (byte_data_r) and the
// byte enable flag (byte_en_r). When byte generation is enabled (gen_en_r),
// it outputs either a fixed pattern (BYTE_PTRN) or an incrementing pattern
// based on the pattern mode (patt_mode_q). The output is masked by the
// active byte lane mask (byteval_r). When not enabled, outputs are cleared.
// -----------------------------------------------------------------------------
always @ (posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    byte_data_r <= 'h0;
    byte_en_r   <= 'h0;
  end
  else begin
    if (gen_en_r) begin
      byte_en_r <= 'h1;
      if (patt_mode_q==1'b1) begin
        byte_data_r <= {(DATA_WIDTH/8){BYTE_PTRN}} & byteval_r[DATA_WIDTH-1:0];
      end
      else begin
        byte_data_r <= {(DATA_WIDTH/DPHY_GEAR){byte_cntr_r[DPHY_GEAR-1:0]}} & 
                        byteval_r[DATA_WIDTH-1:0];
      end
    end
    else begin
      byte_data_r <= 'h0;
      byte_en_r   <= 'h0;
    end
  end
end

// -----------------------------------------------------------------------------
// Payload byte value register update
// Sets byteval_r based on cfg_dwidth_w to indicate active byte lanes.
// -----------------------------------------------------------------------------
always @ (posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    byteval_r <= 'h0;
  end 
  else begin
    case (cfg_dwidth_q)
      8:       byteval_r <= 64'h0000_0000_0000_00FF; // BUS_8
      16:      byteval_r <= 64'h0000_0000_0000_FFFF; // BUS_16
      24:      byteval_r <= 64'h0000_0000_00FF_FFFF; // BUS_24
      32:      byteval_r <= 64'h0000_0000_FFFF_FFFF; // BUS_32
      48:      byteval_r <= 64'h0000_FFFF_FFFF_FFFF; // BUS_48
      64:      byteval_r <= 64'hFFFF_FFFF_FFFF_FFFF; // BUS_64
      default: byteval_r <= 64'h0000_0000_0000_0000;
    endcase
  end
end

// -----------------------------------------------------------------------------
// Packet Data Output Masking
// This always block updates the masked packet data output (pkt_data_d).
// It applies the active byte lane mask (byteval_r) to the packet data register
// (pkt_data_r) to ensure only valid data lanes are output. On reset, the output
// is cleared. Otherwise, it is updated each clock cycle.
// -----------------------------------------------------------------------------
always @ (posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    pkt_data_d <= 'h0;
  end
  else begin
    pkt_data_d <= pkt_data_r & byteval_r[DATA_WIDTH-1:0];
  end
end

// -----------------------------------------------------------------------------
// Short packet for DSI
// Used generate to save resources.
// Short packet counter for DSI interface
// hs_cntr_r counts the number of short packets (VS, VE, HS) sent in a frame.
// It resets after reaching TOTAL_H-1 when a HS_DT short packet is sent.
// For non-DSI interfaces, hs_cntr_r is held at zero.
// -----------------------------------------------------------------------------
generate 
  if (TX_INTF == "DSI") begin // DSI
    always @ (posedge clk_i or negedge reset_n_i) begin
      if (!reset_n_i) begin
        hs_cntr_r <= 'h0;
      end
      else begin
        if (sp_en_r && dt_r==HS_DT && hs_cntr_r == TOTAL_H-1) begin
          hs_cntr_r <= 'h0;
        end
        else if (sp_en_r && (dt_r==VS_DT || dt_r==VE_DT || dt_r==HS_DT)) begin
          hs_cntr_r <= hs_cntr_r + 1;
        end
      end
    end
  end
  else begin
    always @(*) begin
      hs_cntr_r = 'h0;
    end
  end
endgenerate

// -----------------------------------------------------------------------------
// State and output registers update
// This always block updates the main state machine registers and output 
// control signals on each clock cycle. On reset, all outputs and state are 
// cleared. Otherwise, the registers are updated with the next-state logic 
// computed in the combinational blocks above.
// -----------------------------------------------------------------------------
always @ (posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    dt_r          <= 'h0;
    wc_r          <= 'h0;
    vc_r          <= 'h0;
    sp_en_r       <= 'h0;
    lp_en_r       <= 'h0;
    cstate_r      <= IDLE;
    pkt_en_r      <= 'h0;
    pkt_data_r    <= 'h0;
    fsmctrl_rdy_r <= 'h0;
  end
  else begin
    dt_r          <= dt_c;
    wc_r          <= wc_c;
    vc_r          <= vc_c;
    sp_en_r       <= sp_en_c;
    lp_en_r       <= lp_en_c;
    cstate_r      <= !enable_q ? IDLE : nstate_c;
    pkt_en_r      <= pkt_en_c;
    pkt_data_r    <= pkt_data_c;
    fsmctrl_rdy_r <= fsmctrl_rdy_c;
  end
end

// -----------------------------------------------------------------------------
// Main State Machine and Packet Generation Logic
// -----------------------------------------------------------------------------
// This generate block implements the main state machine for the byte generator,
// handling both packetized (PKTMODE=="ON") and non-packetized (PKTMODE=="OFF")
// operation. The logic is further specialized for CSI2/DSI interfaces and
// HARD/SOFT CIL modes. It controls the sequencing of short packets, payload
// enable, and packet data generation, based on the current state, interface
// type, and configuration parameters.
generate
if (PKTMODE == "ON") begin // PKT_ON
  always @(*) begin
    pkt_en_c       = pkt_en_r;
    pkt_data_c     = pkt_data_r;
    fsmctrl_rdy_c  = fsmctrl_rdy_r;
  end // default
  if (TX_INTF == "DSI") begin // DSI
    always @(*) begin
      nstate_c = cstate_r;
      dt_c     = dt_r   ;
      wc_c     = wc_r   ;
      vc_c     = vc_r   ;
      sp_en_c  = sp_en_r;
      lp_en_c  = lp_en_r;
    
      case (cstate_r)
        IDLE: begin
          if (enable_q && rise_dtct_r && ctrl_ready_r) begin
            nstate_c = VS_S;
            sp_en_c  = 1'b1;
            dt_c     = VS_DT;
            vc_c     = 'h0;
            wc_c     = 'h0;
          end
          else begin
            nstate_c = IDLE;
            sp_en_c  = 1'b0;
            lp_en_c  = 1'b0;
          end
        end
        VS_S: begin
          if (rise_dtct_r) begin
            nstate_c = HS_E;
            sp_en_c  = 1'b1;
            dt_c     = HE_DT;
          end
          else begin
            nstate_c = VS_S;
            sp_en_c  = 1'b0;
          end
        end
        HS_S: begin
          if (rise_dtct_r) begin
            nstate_c = HS_E;
            sp_en_c  = 1'b1;
            dt_c     = HE_DT;
          end
          else begin
            nstate_c = HS_S;
            sp_en_c  = 1'b0;
          end
        end
        HS_E: begin
          if (rise_dtct_r) begin
            if (hs_cntr_r=='h0) begin
              nstate_c = VS_S;
              sp_en_c  = 1'b1;
              dt_c     = VS_DT;
              vc_c     = 'h0;
              wc_c     = 'h0;
            end
            else if (hs_cntr_r==VSYNC_WD) begin
              nstate_c = VS_E;
              sp_en_c  = 1'b1;
              dt_c     = VE_DT;
              vc_c     = 'h0;
              wc_c     = 'h0;
            end
            else if (hs_cntr_r > VSYNC_WD+VSYNC_BP && line_cntr_r<ACT_NUM_LINE) begin
              nstate_c = PYLD;
              sp_en_c  = 1'b0;
              lp_en_c  = 1'b1;
              dt_c     = ACT_DT;
              vc_c     = 'h0;
              wc_c     = WC;
            end
            else begin
              nstate_c = HS_S;
              sp_en_c  = 1'b1;
              dt_c     = HS_DT;
              vc_c     = 'h0;
              wc_c     = 'h0;
            end
          end
          else begin
            nstate_c = HS_E;
            sp_en_c  = 1'b0;
          end
        end
        VS_E: begin
          if (rise_dtct_r) begin
            nstate_c = HS_E;
            sp_en_c  = 1'b1;
            dt_c     = HE_DT;
          end
          else begin
            nstate_c = VS_E;
            sp_en_c  = 1'b0;
          end
        end
        PYLD: begin
          lp_en_c  = 1'b0;
          if (rise_dtct_r) begin
            nstate_c = HS_S;
            sp_en_c  = 1'b1;
            dt_c     = HS_DT;
            vc_c     = 'h0;
            wc_c     = 'h0;
          end
          else begin
            nstate_c = PYLD;
          end
        end
        default: begin
          nstate_c = cstate_r;
          dt_c     = dt_r   ;
          wc_c     = wc_r   ;
          vc_c     = vc_r   ;
          sp_en_c  = sp_en_r;
        end
      endcase
    end
  end // DSI
  else begin // CSI2
    always @(*) begin
      nstate_c = cstate_r;
      dt_c     = dt_r   ;
      wc_c     = wc_r   ;
      vc_c     = vc_r   ;
      sp_en_c  = sp_en_r;
      lp_en_c  = lp_en_r;
    
      case (cstate_r)
        IDLE: begin
          if (enable_q && rise_dtct_r && ctrl_ready_r) begin
            nstate_c = FV_S;
            sp_en_c  = 1'b1;
            dt_c     = FS_DT;
            vc_c     = 'h0;
            wc_c     = 'h0;
          end
          else begin
            nstate_c = IDLE;
            sp_en_c  = 1'b0;
            lp_en_c  = 1'b0;
          end
        end
        FV_S: begin
          if (rise_dtct_r) begin
            nstate_c = LV_S;
            if (LINE_SP_EN) begin
              sp_en_c  = 1'b1;
              dt_c     = LS_DT;
              vc_c     = 'h0;
              wc_c     = 'h0;
            end
            else begin
              sp_en_c  = 1'b0;
            end
          end
          else begin
            sp_en_c  = 1'b0;
            nstate_c = FV_S;
          end
        end
        LV_S: begin
          sp_en_c  = 1'b0;
          if (LINE_SP_EN) begin
            if (rise_dtct_r) begin
              nstate_c = PYLD;
              lp_en_c  = 1'b1;
              dt_c     = ACT_DT;
              vc_c     = 'h0;
              wc_c     = WC;
            end
            else begin
              nstate_c = LV_S;
            end
          end
          else begin
            nstate_c = PYLD;
            lp_en_c  = 1'b1;
            dt_c     = ACT_DT;
            vc_c     = 'h0;
            wc_c     = WC;
          end
        end
        PYLD: begin
          lp_en_c  = 1'b0;
          if (rise_dtct_r) begin
            nstate_c = LV_E;
            if (LINE_SP_EN) begin
              sp_en_c  = 1'b1;
              dt_c     = LE_DT;
              vc_c     = 'h0;
              wc_c     = 'h0;
            end
            else begin
              sp_en_c  = 1'b0;
            end
          end
          else begin
            nstate_c = PYLD;
          end
        end
        LV_E: begin
          if (LINE_SP_EN) begin
            if (rise_dtct_r) begin
              if (line_cntr_r==ACT_NUM_LINE) begin
                nstate_c = FV_E;
                sp_en_c  = 1'b1;
                dt_c     = FE_DT;
                vc_c     = 'h0;
                wc_c     = 'h0;
              end
              else begin
                nstate_c = LV_S;
                sp_en_c  = 1'b1;
                dt_c     = LS_DT;
                vc_c     = 'h0;
                wc_c     = 'h0;
              end
            end
            else begin
              nstate_c = LV_E;
              sp_en_c  = 1'b0;
            end
          end
          else begin
            if (line_cntr_r==ACT_NUM_LINE) begin
              nstate_c = FV_E;
              sp_en_c  = 1'b1;
              dt_c     = FE_DT;
              vc_c     = 'h0;
              wc_c     = 'h0;
            end
            else begin
              nstate_c = LV_S;
              sp_en_c  = 1'b0;
            end
          end
        end
        FV_E: begin
          if (rise_dtct_r) begin
            nstate_c = FV_S;
            sp_en_c  = 1'b1;
            dt_c     = FS_DT;
            vc_c     = 'h0;
            wc_c     = 'h0;
          end
          else begin
            nstate_c = FV_E;
            sp_en_c  = 1'b0;
          end
        end
        default: begin
          nstate_c = cstate_r;
          dt_c     = dt_r   ;
          wc_c     = wc_r   ;
          vc_c     = vc_r   ;
          sp_en_c  = sp_en_r;
        end
      endcase
    end
  end // CSI2
end // PKT_ON
else begin // PKT_OFF
  always @(*) begin
    dt_c     = dt_r   ;
    wc_c     = wc_r   ;
    vc_c     = vc_r   ;
    sp_en_c  = sp_en_r;
    lp_en_c  = lp_en_r;
  end // default
  if (TX_CIL=="HARD") begin // HARD_CIL
    always @(*) begin
      nstate_c       = cstate_r;
      pkt_en_c       = pkt_en_r;
      pkt_data_c     = pkt_data_r;
      fsmctrl_rdy_c  = fsmctrl_rdy_r;
      case (cstate_r)
        IDLE: begin
          pkt_en_c  = 'h0;
          if (enable_q && ctrl_ready_r) begin
            fsmctrl_rdy_c = 'h1;
            if (rise_dtct_r) begin
              nstate_c = PKT_INIT;
            end
          end
          else begin
            nstate_c = IDLE;
          end
        end
        PKT_INIT: begin
          if (patt_mode_q==1'b1) begin
            pkt_data_c = {(DATA_WIDTH/8){BYTE_PTRN}};
          end
          else begin
            pkt_data_c = 'h0;
          end
          if (d_hs_en_i) begin
            pkt_en_c  = 'h1;
            nstate_c   = PYLD;
          end
          else begin
            pkt_en_c  = 'h0;
            nstate_c   = PKT_INIT;
          end
        end
        PYLD: begin
          if (patt_mode_q==1'b1) begin
            pkt_data_c = {(DATA_WIDTH/8){BYTE_PTRN}};
          end
          else begin
            pkt_data_c = {(DATA_WIDTH/DPHY_GEAR){pkt_cnt_r[DPHY_GEAR-1:0]}};
          end
          if (pkt_cnt_r==WC_CYLE-2) begin
            nstate_c   = PKT_DONE;
          end
          else begin
            nstate_c   = PYLD;
          end
        end
        PKT_DONE: begin
          pkt_en_c       = 'h0;
          if (rise_dtct_r) begin
            fsmctrl_rdy_c  = 'h1;
            nstate_c  = PKT_INIT;
          end
          else begin
            fsmctrl_rdy_c  = 'h0;
            nstate_c  = PKT_DONE;
          end
        end
        default: begin
          nstate_c    = cstate_r;
          pkt_en_c    = pkt_en_r;
          pkt_data_c  = pkt_data_r;
        end
      endcase
    end
  end // HARD_CIL
  else begin // SOFT_CIL
    always @(*) begin
      nstate_c       = cstate_r;
      pkt_en_c       = pkt_en_r;
      pkt_data_c     = pkt_data_r;
      fsmctrl_rdy_c  = fsmctrl_rdy_r;
      case (cstate_r)
        IDLE: begin
          pkt_en_c  = 'h0;
          if (enable_q && rise_dtct_r && ctrl_ready_r) begin
            nstate_c = SYNC;
          end
          else begin
            nstate_c = IDLE;
          end
        end
        SYNC: begin
          pkt_en_c   = 'h1;
          pkt_data_c = {(DATA_WIDTH/DPHY_GEAR){SYNC_CODE[15:16-DPHY_GEAR]}};
          nstate_c   = PKT_INIT;
        end
        PKT_INIT: begin
          if (patt_mode_q==1'b1) begin
            pkt_data_c = {(DATA_WIDTH/8){BYTE_PTRN}};
          end
          else begin
            pkt_data_c = 'h0;
          end
          nstate_c   = PYLD;
        end
        PYLD: begin
          if (patt_mode_q==1'b1) begin
            pkt_data_c = {(DATA_WIDTH/8){BYTE_PTRN}};
          end
          else begin
            pkt_data_c = {(DATA_WIDTH/DPHY_GEAR){pkt_cnt_r[DPHY_GEAR-1:0]}};
          end
          if (pkt_cnt_r==WC_CYLE-1) begin
            nstate_c   = PKT_TRAIL;
          end
          else begin
            nstate_c   = PYLD;
          end
        end
        PKT_TRAIL: begin
          pkt_data_c = {(DATA_WIDTH/DPHY_GEAR){{DPHY_GEAR{~pkt_data_r[DPHY_GEAR-1]}}}};
          nstate_c   = PKT_DONE;
        end
        PKT_DONE: begin
          pkt_en_c  = 'h0;
          if (rise_dtct_r) begin
            nstate_c  = SYNC;
          end
          else begin
            nstate_c  = PKT_DONE;
          end
        end
        default: begin
          nstate_c    = cstate_r;
          pkt_en_c    = pkt_en_r;
          pkt_data_c  = pkt_data_r;
        end
      endcase
    end
  end // SOFT_CIL
end // PKT_OFF
endgenerate

// -----------------------------------------------------------------------------
// Only used if PKT_FORMAT is OFF.
// Used to count the number of bytes sent in a packet.
// -----------------------------------------------------------------------------
always @ (posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    pkt_cnt_r <= 'h0;
  end
  else begin
    if (cnt_en_w) begin
      pkt_cnt_r <= pkt_cnt_r+1;
    end
    else begin
      pkt_cnt_r <= 'h0;
    end
  end
end

// -----------------------------------------------------------------------------
// Register to hold previous value of pkt_en_r for edge detection in
// PKTMODE=="OFF" && TX_CIL=="HARD". This is used to generate the pkten_w signal
// for correct packet enable pulse generation in non-packetized, hard CIL mode.
// -----------------------------------------------------------------------------
always @ (posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    pkt_en_q <= 'h0;
    pkten_q  <= 'h0;
  end
  else begin
    pkt_en_q <= pkt_en_r;
    pkten_q  <= pkten_w;
  end
end

// -----------------------------------------------------------------------------
// Submodule Instantiations
// -----------------------------------------------------------------------------

endmodule