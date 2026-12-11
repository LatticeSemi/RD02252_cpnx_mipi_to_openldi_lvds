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
// Module: lscc_dyn_ctrl
// Description:
//   Dynamic controller for LMMI transactions supporting both Tx (transmit) and
//   Rx (receive) paths. Supports four operational modes (Tx then Rx, Tx only,
//   Rx only, Rx then Tx) selectable via the CSR_ACC_MODE parameter. Manages
//   enable signals, reset sequencing, and status outputs for both Tx and Rx
//   controllers. Instantiates two lscc_lmmi_psctrl_mult modules (one for Tx,
//   one for Rx). Generates reset pulses, busy/done flags, and handles
//   transaction completion and error signaling for both directions.
//
//   Key features:
//     - Flexible mode selection for transaction sequencing
//     - Edge detection for enable and status signals
//     - Automatic reset pulse generation for Tx/Rx IP and generator
//     - Busy/done status logic with negative edge detection
//     - Parameterized for transaction limits, address/data widths, and 
//       reset timing
//------------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Module Declaration and Parameters
// -----------------------------------------------------------------------------
module lscc_dyn_ctrl #(
  parameter        FAMILY         = "LIFCL", // Device family
  parameter [1:0]  CSR_ACC_MODE   = 2'b00,   // Access mode selection
                                             // 2'b00: Tx then RX ; 
                                             // 2'b01: Tx only; 
                                             // 2'b10: Rx only;
                                             // 2'b11: Rx then Tx
  parameter        RST_AFTER_CFG    = "ON",  // Reset sequence:
                                             // "ON": Toggle corresponding Tx/Rx
                                             // reset right after LMMI Access
                                             // "OFF": Toggle Tx and Rx reset 
                                             // after both accesses are done
  parameter        TXN_LIMIT_TX     = 0,     // Number of TX transactions
  parameter        TXN_CNTWD_TX     = 4,     // TX transaction counter width
  parameter        TXN_LIMIT_RX     = 0,     // Number of RX transactions
  parameter        TXN_CNTWD_RX     = 3,     // RX transaction counter width
  parameter        ADDRWD           = 0,     // Address bus width
  parameter        DATAWD           = 1,     // Data bus width
  parameter        RST_CYCLE_COUNT  = 3,     // Number of cycles for reset pulse
  parameter        RST_CNT_WIDTH    = 2      // Counter width for reset cycles
)(
  input                               clk_i,                // System clock
  input                               reset_n_i,            // Active-low reset
  input                               en_i,                 // Enable signal 
                                                            // to start 
  input                               insert_err_i,         // Inject error 
  // Rx LMMI
  input  [(TXN_LIMIT_RX/2)*DATAWD-1:0] wrdata_rx_i,          // write data bus
  input  [(TXN_LIMIT_RX/2)*ADDRWD-1:0] addr_rx_i,            // address bus
  input                                lmmi_ready_rx_i,      // LMMI ready
  input                                lmmi_rdata_valid_rx_i,// LMMI read data
                                                             // valid
  input  [DATAWD-1:0]                  lmmi_rdata_rx_i,      // LMMI read data
  output                               lmmi_request_rx_o,    // LMMI request
  output [ADDRWD-1:0]                  lmmi_offset_rx_o,     // LMMI address 
                                                             // offset
  output                               lmmi_wr_rdn_rx_o,     // LMMI write/read 
                                                             // select
  output [DATAWD-1:0]                  lmmi_wdata_rx_o,      // LMMI write data
  output                               cmp_err_rx_o,         // compare error
  output                               cmp_done_rx_o,        // compare done
  // Tx LMMI
  input  [(TXN_LIMIT_TX/2)*DATAWD-1:0] wrdata_tx_i,          // write data bus
  input  [(TXN_LIMIT_TX/2)*ADDRWD-1:0] addr_tx_i,            // address bus
  input                                lmmi_ready_tx_i,      // LMMI ready
  input                                lmmi_rdata_valid_tx_i,// LMMI read data 
                                                             // valid
  input  [DATAWD-1:0]                  lmmi_rdata_tx_i,      // LMMI read data
  output                               lmmi_request_tx_o,    // LMMI request
  output [ADDRWD-1:0]                  lmmi_offset_tx_o,     // LMMI address 
                                                             // offset
  output                               lmmi_wr_rdn_tx_o,     // LMMI write/read 
                                                             // select
  output [DATAWD-1:0]                  lmmi_wdata_tx_o,      // LMMI write data
  output                               cmp_err_tx_o,         // compare error
  output                               cmp_done_tx_o,        // compare done
  // Reset and control outputs
  output                               rst_tx_ip_o,          // TX IP rst pulse
  output                               rst_rx_ip_o,          // RX IP rst pulse
  output                               rst_txgen_o,          // TX generator 
                                                             // rst pulse
  // Status signals
  output                               busy_o,               // Busy status
  output                               done_o                // Done status
);
// -----------------------------------------------------------------------------
// Local Parameters 	
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Registers	
// -----------------------------------------------------------------------------
// Enable control registers
reg                      enable_ctrl_tx_r;
reg                      enable_ctrl_rx_r;

// Delayed signals
reg                      en_d_r;
reg                      restart_en_d_r;
reg                      cmp_done_tx_d_r;
reg                      cmp_done_rx_d_r;
reg                      rst_rx_ip_d_r;
reg                      rst_tx_ip_d_r;
reg                      busy_r_d;

// Reset-related registers
reg                      rst_txgen_r;
reg                      rst_tx_ip_r;
reg                      rst_rx_ip_r;
reg [RST_CNT_WIDTH-1:0]  rst_rx_ip_cnt_r;
reg [RST_CNT_WIDTH-1:0]  rst_tx_ip_cnt_r;

// Status
reg                      busy_r;
reg                      done_r;

// -----------------------------------------------------------------------------
// Wires
// -----------------------------------------------------------------------------
// LMMI signals
wire                     lmmi_rst_n_w;
wire                     lmmi_request_tx_w;
wire [ADDRWD-1:0]        lmmi_offset_tx_w;
wire                     lmmi_wr_rdn_tx_w;
wire [DATAWD-1:0]        lmmi_wdata_tx_w;
wire                     cmp_err_tx_w;
wire                     cmp_done_tx_w;

wire                     lmmi_request_rx_w;
wire [ADDRWD-1:0]        lmmi_offset_rx_w;
wire                     lmmi_wr_rdn_rx_w;
wire [DATAWD-1:0]        lmmi_wdata_rx_w;
wire                     cmp_err_rx_w;
wire                     cmp_done_rx_w;

// Positive edge detection
wire                     en_rise_w;
wire                     cmp_done_tx_rise_w;
wire                     cmp_done_rx_rise_w;

// Falling edge detection
wire                     rst_rx_ip_fall_w;
wire                     rst_tx_ip_fall_w;

// Detection signal
wire                     restart_en_w;

// Trigger detection
wire                     rx_rst_trig_w;

// Mode decode
wire                     mode_tx_only_w;
wire                     mode_rx_only_w;
wire                     mode_tx_then_rx_w;
wire                     mode_rx_then_tx_w;
wire                     rst_after_cfg_w;


// -----------------------------------------------------------------------------
// Assignments
// -----------------------------------------------------------------------------
// -----------------------------------------------------------------------------
// Output ports
assign rst_tx_ip_o        = rst_tx_ip_r;
assign rst_txgen_o        = rst_txgen_r;
assign rst_rx_ip_o        = rst_rx_ip_r;
assign busy_o             = busy_r;
assign done_o             = done_r;

assign lmmi_request_tx_o  = lmmi_request_tx_w;
assign lmmi_offset_tx_o   = lmmi_offset_tx_w;
assign lmmi_wr_rdn_tx_o   = lmmi_wr_rdn_tx_w;
assign lmmi_wdata_tx_o    = lmmi_wdata_tx_w;
assign cmp_err_tx_o       = cmp_err_tx_w;
assign cmp_done_tx_o      = cmp_done_tx_w;

assign lmmi_request_rx_o  = lmmi_request_rx_w;
assign lmmi_offset_rx_o   = lmmi_offset_rx_w;
assign lmmi_wr_rdn_rx_o   = lmmi_wr_rdn_rx_w;
assign lmmi_wdata_rx_o    = lmmi_wdata_rx_w;
assign cmp_err_rx_o       = cmp_err_rx_w;
assign cmp_done_rx_o      = cmp_done_rx_w;

// -----------------------------------------------------------------------------
// Detects the positive edge of the enable signal (en_i).
assign en_rise_w = en_i & ~en_d_r;

// -----------------------------------------------------------------------------
// Detects the positive edge of cmp_done_tx_w signal.
assign cmp_done_tx_rise_w = cmp_done_tx_w & ~cmp_done_tx_d_r;

// -----------------------------------------------------------------------------
// Detects the positive edge of cmp_done_rx_w signal.
assign cmp_done_rx_rise_w = cmp_done_rx_w & ~cmp_done_rx_d_r;

// -----------------------------------------------------------------------------
// Detects the falling edge of rst_rx_ip_r signal.
assign rst_rx_ip_fall_w = ~rst_rx_ip_r & rst_rx_ip_d_r;

// -----------------------------------------------------------------------------
// Detects the falling edge of rst_tx_ip_r signal.
assign rst_tx_ip_fall_w = ~rst_tx_ip_r & rst_tx_ip_d_r;

// -----------------------------------------------------------------------------
// Mode decode logic
// - Decodes the CSR_ACC_MODE parameter into one-hot mode signals:
//     * mode_tx_only_w:      Tx only (2'b01)
//     * mode_rx_only_w:      Rx only (2'b10)
//     * mode_tx_then_rx_w:   Tx then Rx (2'b00)
//     * mode_rx_then_tx_w:   Rx then Tx (2'b11)
assign mode_tx_only_w    = (CSR_ACC_MODE == 2'b01);
assign mode_rx_only_w    = (CSR_ACC_MODE == 2'b10);
assign mode_tx_then_rx_w = (CSR_ACC_MODE == 2'b00);
assign mode_rx_then_tx_w = (CSR_ACC_MODE == 2'b11);

// -----------------------------------------------------------------------------
// This is used to control whether a reset should be asserted after 
// CSR configuration.
assign rst_after_cfg_w   = (RST_AFTER_CFG == "ON");

// -----------------------------------------------------------------------------
// Restart enable signal logic
// - Asserts restart_en_w when a new enable pulse (en_rise_w) is detected
//   and all required compare-done signals for the selected CSR_ACC_MODE 
//   are high:
//     * For modes requiring both Tx and Rx (2'b00 or 2'b11): 
//       cmp_done_tx_w & cmp_done_rx_w
//     * For Tx-only mode (2'b01): cmp_done_tx_w
//     * For Rx-only mode (2'b10): cmp_done_rx_w
assign restart_en_w = (mode_tx_then_rx_w || mode_rx_then_tx_w) ? 
       en_rise_w & cmp_done_tx_w & cmp_done_rx_w :
      (mode_tx_only_w) ? 
       en_rise_w & cmp_done_tx_w :
       en_rise_w & cmp_done_rx_w;

// -----------------------------------------------------------------------------
// Combined reset signal for LMMI submodules
// - Asserts reset (active-low) to LMMI submodules when either the main 
//   reset is asserted or a restart event is triggered (restart_en_w).
assign lmmi_rst_n_w = reset_n_i & ~restart_en_w;

// -----------------------------------------------------------------------------
// Logic for RX IP reset trigger signal (rx_rst_trig_w)
// - In Rx-then-Tx mode (mode_rx_then_tx_w) with RST_AFTER_CFG == "OFF":
//     * Triggers RX reset on the positive edge of cmp_done_tx_w (TX done).
// - In all other modes:
//     * Triggers RX reset on the positive edge of cmp_done_rx_w (RX done).
assign rx_rst_trig_w = (mode_rx_then_tx_w && !rst_after_cfg_w) ? 
                        cmp_done_tx_rise_w : cmp_done_rx_rise_w;

// -----------------------------------------------------------------------------
// Blocks
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Pipeline registers for edge detection and signal synchronization
// - Delays various control and status signals by one clock cycle to enable
//   edge detection (e.g., positive/negative edge) and to synchronize signals
//   across always blocks.
// -----------------------------------------------------------------------------
always @(posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    en_d_r           <= 1'b0;
    restart_en_d_r   <= 1'b0;
    cmp_done_tx_d_r  <= 1'b0;
    cmp_done_rx_d_r  <= 1'b0;
    rst_rx_ip_d_r    <= 1'b0;
    rst_tx_ip_d_r    <= 1'b0;
    busy_r_d         <= 1'b0;
  end 
  else begin
    en_d_r           <= en_i;
    restart_en_d_r   <= restart_en_w;
    cmp_done_tx_d_r  <= cmp_done_tx_w;
    cmp_done_rx_d_r  <= cmp_done_rx_w;
    rst_rx_ip_d_r    <= rst_rx_ip_r;
    rst_tx_ip_d_r    <= rst_tx_ip_r;
    busy_r_d         <= busy_r;
  end
end

// -----------------------------------------------------------------------------
// Logic for controlling enable_ctrl_tx_r and enable_ctrl_rx_r signals
// - Disables both TX and RX controls when restart_en_w is asserted.
// - Enables TX control for CSR_ACC_MODE 2'b00 or 2'b01 on restart or 
//   enable signal edge.
// - Enables RX control for CSR_ACC_MODE 2'b10 or 2'b11 on restart or 
//   enable signal edge.
// - In Tx-then-Rx mode (2'b00), enables RX control after TX is done.
// - In Rx-then-Tx mode (2'b11), enables TX control after RX is done.
// -----------------------------------------------------------------------------
always @(posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    enable_ctrl_tx_r <= 1'b0;
    enable_ctrl_rx_r <= 1'b0;
  end 
  else begin
    if (restart_en_w) begin
      enable_ctrl_tx_r <= 1'b0;
      enable_ctrl_rx_r <= 1'b0;
    end 
    else if (restart_en_d_r | en_rise_w) begin
      enable_ctrl_tx_r <= (mode_tx_then_rx_w || mode_tx_only_w);
      enable_ctrl_rx_r <= (mode_rx_only_w || mode_rx_then_tx_w);
    end 
    else if (cmp_done_tx_w && mode_tx_then_rx_w) begin
      enable_ctrl_rx_r <= 1'b1;
    end 
    else if (cmp_done_rx_w && mode_rx_then_tx_w) begin
      enable_ctrl_tx_r <= 1'b1;
    end 
    else begin
      enable_ctrl_tx_r <= enable_ctrl_tx_r;
      enable_ctrl_rx_r <= enable_ctrl_rx_r;
    end
  end
end

// -----------------------------------------------------------------------------
// Logic for controlling the rst_txgen_r signal
// - Handles reset pulse generation for the TX generator.
// - Sets rst_txgen_r to HIGH on the positive edge of en_i when CSR_ACC_MODE 
//   is not 2'b10 (i.e., TX is active).
// - Sets rst_txgen_r to LOW on the falling edge of rst_tx_ip_r when 
//   CSR_ACC_MODE is not 2'b10.
// - Maintains the current value of rst_txgen_r otherwise.
// - Forces rst_txgen_r to LOW for RX-only mode (mode_rx_only_w).
// -----------------------------------------------------------------------------
always @(posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    rst_txgen_r <= 1'b0;
  end 
  else begin
    if (!mode_rx_only_w) begin
      if (en_rise_w) begin
        rst_txgen_r <= 1'b1;
      end 
      else if (rst_tx_ip_fall_w) begin
        rst_txgen_r <= 1'b0;
      end 
      else begin
        rst_txgen_r <= rst_txgen_r;
      end
    end 
    else begin
      rst_txgen_r <= 1'b0;
    end
  end
end

// -----------------------------------------------------------------------------
// Logic for controlling the rst_tx_ip_r signal
// - In Tx-only mode (mode_tx_only_w) or Rx-then-Tx mode 
//   (mode_rx_then_tx_w):
//   - Asserts rst_tx_ip_r on the positive edge of cmp_done_tx_w when the 
//     counter is 0.
//   - Deasserts rst_tx_ip_r after RST_CYCLE_COUNT clock cycles.
// - In Tx-then-Rx mode (mode_tx_then_rx_w):
//   - Asserts rst_tx_ip_r on the positive edge of cmp_done_tx_w.
//   - Deasserts rst_tx_ip_r on the falling edge of rst_rx_ip_r.
// - Resets rst_tx_ip_r and rst_tx_ip_cnt_r to 0 for other CSR_ACC_MODE values.
// -----------------------------------------------------------------------------
always @(posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    rst_tx_ip_r     <= 1'b0;
    rst_tx_ip_cnt_r <= 0;
  end 
  else begin
    if (mode_tx_only_w || (mode_rx_then_tx_w && rst_after_cfg_w)) begin
      if (cmp_done_tx_rise_w && rst_tx_ip_cnt_r == 0) begin
        rst_tx_ip_r     <= 1'b1;
        rst_tx_ip_cnt_r <= 1;
      end 
      else if (rst_tx_ip_cnt_r != 0) begin
        if (rst_tx_ip_cnt_r == RST_CYCLE_COUNT) begin
          rst_tx_ip_r     <= 1'b0;
          rst_tx_ip_cnt_r <= 0;
        end 
        else begin
          rst_tx_ip_cnt_r <= rst_tx_ip_cnt_r + 1;
        end
      end
    end 
    else if ((mode_tx_then_rx_w && rst_after_cfg_w) || 
             (mode_rx_then_tx_w && !rst_after_cfg_w)) begin
      if (cmp_done_tx_rise_w) begin
        rst_tx_ip_r <= 1'b1;
      end 
      else if (rst_rx_ip_fall_w) begin
        rst_tx_ip_r <= 1'b0;
      end
    end 
    else if (mode_tx_then_rx_w && !rst_after_cfg_w) begin
      if (cmp_done_rx_rise_w) begin
        rst_tx_ip_r <= 1'b1;
      end 
      else if (rst_rx_ip_fall_w) begin
        rst_tx_ip_r <= 1'b0;
      end
    end
    else begin
      rst_tx_ip_r     <= 1'b0;
      rst_tx_ip_cnt_r <= 0;
    end
  end
end

// -----------------------------------------------------------------------------
// Logic for controlling the rst_rx_ip_r signal
// - Handles reset pulse generation for the RX IP.
// - Asserts rst_rx_ip_r on the positive edge of cmp_done_rx_w when 
//   the counter is 0.
// - Deasserts rst_rx_ip_r after RST_CYCLE_COUNT clock cycles.
// - Maintains the current value of rst_rx_ip_r otherwise.
// -----------------------------------------------------------------------------
always @(posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    rst_rx_ip_r <= 1'b0;
    rst_rx_ip_cnt_r <= 0;
  end 
  else begin
    if (rx_rst_trig_w && rst_rx_ip_cnt_r == 0) begin
      rst_rx_ip_r <= 1'b1;
      rst_rx_ip_cnt_r <= 1;
    end 
    else if (rst_rx_ip_cnt_r != 0) begin
      if (rst_rx_ip_cnt_r == RST_CYCLE_COUNT) begin
        rst_rx_ip_r <= 1'b0;
        rst_rx_ip_cnt_r <= 0;
      end 
      else begin
        rst_rx_ip_cnt_r <= rst_rx_ip_cnt_r + 1;
      end
    end
  end
end

// -----------------------------------------------------------------------------
// Logic for controlling the busy_r signal
// - Asserts busy_r when a new transaction is started 
//   (restart_en_d_r or en_rise_w).
// - Deasserts busy_r when all required compare-done signals are asserted 
//   for the selected CSR_ACC_MODE:
//     * For Tx-then-Rx (2'b00) or Rx-then-Tx (2'b11): 
//       both cmp_done_tx_w and cmp_done_rx_w
//     * For Tx-only (2'b01): cmp_done_tx_w
//     * For Rx-only (2'b10): cmp_done_rx_w
// -----------------------------------------------------------------------------
always @(posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    busy_r <= 1'b0;
  end 
  else begin
    if (restart_en_d_r || en_rise_w) begin
      busy_r <= 1'b1;
    end 
    else if (((mode_tx_then_rx_w || mode_rx_then_tx_w) && 
               cmp_done_tx_w && cmp_done_rx_w) || 
             (mode_tx_only_w && cmp_done_tx_w) || 
             (mode_rx_only_w && cmp_done_rx_w)) begin
      busy_r <= 1'b0;
    end
  end 
end

// -----------------------------------------------------------------------------
// Logic for controlling the done_r signal
// - Asserts done_r on the negative edge of busy_r (i.e., when a transaction 
//   completes).
// - Deasserts done_r on the next enable rising edge (en_rise_w).
// - Maintains the current value of done_r otherwise.
// -----------------------------------------------------------------------------
always @(posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    done_r <= 1'b0;
  end 
  else begin
    if (!busy_r && busy_r_d) begin // Negative edge detection of busy_r
      done_r <= 1'b1;
    end 
    else if (en_rise_w) begin
      done_r <= 1'b0;
    end 
    else begin
      done_r <= done_r;
    end
  end
end

// -----------------------------------------------------------------------------
// Module Instance
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Instantiate lscc_lmmi_psctrl module for TX
lscc_lmmi_psctrl_mult #(
  .DEF_VAL_ADDR      (0),
  .TXN_LIMIT         (TXN_LIMIT_TX         ),
  .TXN_CNTWD         (TXN_CNTWD_TX         ),
  .ADDRWD            (ADDRWD               ),
  .DATAWD            (DATAWD               ),
  .FAMILY            (FAMILY               )
) u_lscc_lmmi_psctrl_mult_tx (
  .lmmi_clk_i        (clk_i                ),
  .lmmi_resetn_i     (reset_n_i            ),
  .lmmi_ready_i      (lmmi_ready_tx_i      ),
  .lmmi_rdata_valid_i(lmmi_rdata_valid_tx_i),
  .lmmi_rdata_i      (lmmi_rdata_tx_i      ),
  .lmmi_request_o    (lmmi_request_tx_w    ),
  .lmmi_offset_o     (lmmi_offset_tx_w     ),
  .lmmi_wr_rdn_o     (lmmi_wr_rdn_tx_w     ),
  .lmmi_wdata_o      (lmmi_wdata_tx_w      ),
  .cmp_err_o         (cmp_err_tx_w         ),
  .cmp_done_o        (cmp_done_tx_w        ),
  .insert_err_i      (insert_err_i         ),
  .enable_i          (enable_ctrl_tx_r     ),
  .wr_data_i         (wrdata_tx_i          ),
  .addr_i            (addr_tx_i            )
);

// -----------------------------------------------------------------------------
// Instantiate lscc_lmmi_psctrl module for RX
lscc_lmmi_psctrl_mult #(
  .DEF_VAL_ADDR      (0),
  .TXN_LIMIT         (TXN_LIMIT_RX         ),
  .TXN_CNTWD         (TXN_CNTWD_RX         ),
  .ADDRWD            (ADDRWD               ),
  .DATAWD            (DATAWD               ),
  .FAMILY            (FAMILY               )
) u_lscc_lmmi_psctrl_mult_rx (
  .lmmi_clk_i        (clk_i                ),
  .lmmi_resetn_i     (reset_n_i            ),
  .lmmi_ready_i      (lmmi_ready_rx_i      ),
  .lmmi_rdata_valid_i(lmmi_rdata_valid_rx_i),
  .lmmi_rdata_i      (lmmi_rdata_rx_i      ),
  .lmmi_request_o    (lmmi_request_rx_w    ),
  .lmmi_offset_o     (lmmi_offset_rx_w     ),
  .lmmi_wr_rdn_o     (lmmi_wr_rdn_rx_w     ),
  .lmmi_wdata_o      (lmmi_wdata_rx_w      ),
  .cmp_err_o         (cmp_err_rx_w         ),
  .cmp_done_o        (cmp_done_rx_w        ),
  .insert_err_i      (insert_err_i         ),
  .enable_i          (enable_ctrl_rx_r     ),
  .wr_data_i         (wrdata_rx_i          ),
  .addr_i            (addr_rx_i            )
);

endmodule