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
// Module: lscc_byte_ctrlr
// Description:
//   This module controls the generation of request signals to the TX interface
//   in a MIPI D-PHY/CSI-2/DSI controller. It delays the ready_i signal by a
//   programmable number of cycles (TXRDY_WAIT) before asserting the HS clock
//   and data request outputs. The module ensures proper synchronization between
//   the enable and ready signals before initiating a transaction.
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Module Declaration and Parameters
// -----------------------------------------------------------------------------
module lscc_byte_ctrlr #(
  parameter FAMILY     = "LAV-AT", // Device family
  parameter TXRDY_WAIT = 2         // Wait cycles after TREADY assertion to 
                                   // start sending transactions
) (
  input      enable_i,         // Enable signal
  input      ready_i,          // Indicates TX is ready to accept data
  output     req2tx_ckhsen_o,  // HS clock request output
  output     req2tx_dhsen_o,   // Byte Transaction request output

  // System signals
  input      clk_i,            // System clock
  input      reset_n_i         // System reset (active low)
);

// -----------------------------------------------------------------------------
// Local Parameters
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Registers
// -----------------------------------------------------------------------------
reg [TXRDY_WAIT-1:0] ready_q;
reg                  req_ckhsen_r;
reg                  req_dhsen_r;

// -----------------------------------------------------------------------------
// Wires
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Assignments
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Output ports
assign req2tx_ckhsen_o = req_ckhsen_r;
assign req2tx_dhsen_o  = req_dhsen_r;


// -----------------------------------------------------------------------------
// Blocks
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// TX ready buffer
// Shift-register buffer to delay the ready_i signal by TXRDY_WAIT cycles.
// Used to synchronize the request generation with TX readiness.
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
// Request Clk HS
// Generates the HS clock request output (req_ckhsen_r) when enabled and 
// TX is ready. Asserted for one cycle after the ready_q delay.
// -----------------------------------------------------------------------------
always @ (posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    req_ckhsen_r <= 'h0;
  end
  else begin
    if (enable_i && ready_q[TXRDY_WAIT-1]) begin
      req_ckhsen_r <= 'h1;
    end
    else begin
      req_ckhsen_r <= 'h0;
    end
  end
end

// -----------------------------------------------------------------------------
// Request HS data
// Generates the HS data request output (req_dhsen_r) when enabled and 
// TX is ready. Asserted for one cycle after the ready_q delay.
// -----------------------------------------------------------------------------
always @ (posedge clk_i or negedge reset_n_i) begin
  if (!reset_n_i) begin
    req_dhsen_r <= 'h0;
  end
  else begin
    if (enable_i && ready_q[TXRDY_WAIT-1]) begin
      req_dhsen_r <= 'h1;
    end
    else begin
      req_dhsen_r <= 'h0;
    end
  end
end

// -----------------------------------------------------------------------------
// Submodule Instantiations
// -----------------------------------------------------------------------------

endmodule