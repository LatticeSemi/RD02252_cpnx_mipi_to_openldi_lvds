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
// Module: lscc_lmmi_psctrl_mult
// Description:
// This module implements a pseudo LMMI CSR interface for testing RW register 
// access in hardware. It performs WRITE and READ operations to a set of 
// predefined addresses and data values, toggling between WRITE and READ 
// transactions. The module includes a state machine to manage transaction 
// flow and a comparator to verify READ data against expected values. 
// It is designed for basic hardware validation, with exhaustive testing 
// delegated to UVM verification.
//------------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Module Declaration and Parameters
// -----------------------------------------------------------------------------
module lscc_lmmi_psctrl_mult #(
  parameter ADDRWD        = 8,       // Width of the address bus
  parameter DATAWD        = 8,       // Width of the data bus
  parameter TXN_LIMIT     = 3,       // Maximum number of transactions allowed
  parameter TXN_CNTWD     = 3,       // Width of the transaction count register
  parameter DEF_VAL_ADDR  = 0,       // Default value for address initialization
  parameter FAMILY        = "LAV-AT" // Target device family
) (
  // Clock and Reset
  input                             lmmi_clk_i,         // Clock 
  input                             lmmi_resetn_i,      // Active-low reset 
  // LMMI Interface Signals
  input  [(TXN_LIMIT/2)*DATAWD-1:0] wr_data_i,          // Initial write data
  input  [(TXN_LIMIT/2)*ADDRWD-1:0] addr_i,             // Initial addresses 
  input                             lmmi_ready_i,       // Indicates readiness 
                                                        // for next transaction
  input                             lmmi_rdata_valid_i, // Valid read data flag
  input  [DATAWD-1:0]               lmmi_rdata_i,       // Read data 
  output                            lmmi_request_o,     // Request signal 
  output [ADDRWD-1:0]               lmmi_offset_o,      // Address offset
  output                            lmmi_wr_rdn_o,      // Write/Read control
                                                        // (1: Write, 0: Read)
  output [DATAWD-1:0]               lmmi_wdata_o,       // Write data

  // System Signals
  output                            cmp_err_o,           // Error flag for 
                                                         // comparison mismatch
  output                            cmp_done_o,          // Flag indicating 
                                                         // comp completion
  input                             insert_err_i,        // Signal to insert 
                                                         // intentional error 
                                                         // for testing
  input                             enable_i             // Enable signal for 
                                                         // module operation
);

// -----------------------------------------------------------------------------
// Local Parameters
// -----------------------------------------------------------------------------
// State Machine
localparam STATE_WD = 3; // Number of bits required to encode all FSM states
localparam IDLE     = 0; // FSM state: Idle, waiting for enable
localparam SETUP    = 1; // FSM state: Setup, prepare transaction
localparam TXFR     = 2; // FSM state: Transfer, issue request
localparam POST_RD  = 3; // FSM state: Post-read, wait for read data
localparam POST_WR  = 4; // FSM state: Post-write, wait for write completion
localparam TXN_DONE = 5; // FSM state: All transactions done

// -----------------------------------------------------------------------------
// Registers
// -----------------------------------------------------------------------------
reg                            wr_rdn_r;   // Write/Read control register
reg [ADDRWD-1:0]               req_addr_r; // Current request address
reg [DATAWD-1:0]               req_data_r; // Current request data

reg [TXN_CNTWD-1:0]            txn_cnt_r;  // Transaction counter

reg [STATE_WD-1:0]             nstate_c;   // Next state for FSM 
reg [STATE_WD-1:0]             cstate_r;   // Current state for FSM 

reg                            enable_q;   // Synchronized enable signal

reg                            req_en_r;   // Comparator enable register
reg                            cmp_err_r;  // Sticky error flag 
reg                            cmp_done_r; // All comparisons done
reg [(TXN_LIMIT/2)*DATAWD-1:0] exp_dbuf_r; // Expected data buffer

reg                            req_c;      // Next request signal 
reg                            req_r;      // Registered request signal
reg                            wren_c;     // Next write enable
reg                            wren_r;     // Registered write enable
reg [ADDRWD-1:0]               addr_c;     // Next address 
reg [ADDRWD-1:0]               addr_r;     // Registered address
reg [DATAWD-1:0]               wdata_c;    // Next write data 
reg [DATAWD-1:0]               wdata_r;    // Registered write data
reg [DATAWD-1:0]               rdata_c;    // Next read data 
reg [DATAWD-1:0]               rdata_r;    // Registered read data
reg                            rdvld_c;    // Next read valid flag 
reg                            rdvld_r;    // Registered read valid flag

reg [(TXN_LIMIT/2)*DATAWD-1:0] wr_data_r;  // Internal register to store WR_DATA
reg [(TXN_LIMIT/2)*ADDRWD-1:0] wr_addr_r;  // Internal register to store WR_ADDR

// -----------------------------------------------------------------------------
// Wires
// -----------------------------------------------------------------------------
// -----------------------------------------------------------------------------
// Rising edge detect for enable signal
wire init_rise_w;

wire disable_w;

// -----------------------------------------------------------------------------
// Assignments
// -----------------------------------------------------------------------------
// -----------------------------------------------------------------------------
// Output port
assign lmmi_request_o = req_r;
assign lmmi_offset_o  = addr_r;
assign lmmi_wr_rdn_o  = wren_r;
assign lmmi_wdata_o   = wdata_r;
assign cmp_err_o      = cmp_err_r;
assign cmp_done_o     = cmp_done_r;

// -----------------------------------------------------------------------------
// Block: Posedge detect of enable
// This logic detects the rising edge of the enable signal to initialize
// internal registers and state machines at the start of a new test sequence.
assign init_rise_w = (enable_i & ~enable_q);

// -----------------------------------------------------------------------------
// Module disabled
assign disable_w = !(enable_i && enable_q);

// -----------------------------------------------------------------------------
// Blocks
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// Block: Enable signal synchronization
// This block synchronizes the enable signal with the clock domain and detects 
// its rising edge for initialization purposes.
// -----------------------------------------------------------------------------
always @ (posedge lmmi_clk_i or negedge lmmi_resetn_i) begin
  if (!lmmi_resetn_i) begin
    enable_q    <= 'h0;
  end
  else begin
    enable_q    <= enable_i;
  end
end

// -----------------------------------------------------------------------------
// Block: Transaction counter
// This block increments the transaction counter on each valid request and 
// resets it when the enable signal is deasserted or during reset.
// -----------------------------------------------------------------------------
always @ (posedge lmmi_clk_i or negedge lmmi_resetn_i) begin
  if (!lmmi_resetn_i) begin
    txn_cnt_r <= 'h0;
  end
  else begin
    if (disable_w) begin
      txn_cnt_r <= 'h0;
    end
    else if (req_r) begin
      txn_cnt_r <= txn_cnt_r+1;
    end
    else begin
      txn_cnt_r <= txn_cnt_r;
    end
  end
end

// -----------------------------------------------------------------------------
// Block: Write/Read toggle logic
// This block toggles between WRITE and READ operations based on the 
// transaction sequence and initializes the operation to WRITE during 
// reset or initialization.
// -----------------------------------------------------------------------------
always @ (posedge lmmi_clk_i or negedge lmmi_resetn_i) begin
  if (!lmmi_resetn_i) begin
    wr_rdn_r <= 'h0; // Reset to WRITE operation
  end
  else begin
    if (init_rise_w) begin
      wr_rdn_r <= 'h1; // Initialize to WRITE
    end
    else if (req_r) begin
      wr_rdn_r <= ~wr_rdn_r; // Toggle between WRITE and READ
    end
  end
end

// -----------------------------------------------------------------------------
// Block: Write data and address management
// This block manages the write data and address registers, initializing them 
// during reset or rising edge detection.
// -----------------------------------------------------------------------------
always @ (posedge lmmi_clk_i or negedge lmmi_resetn_i) begin
  if (!lmmi_resetn_i) begin
    wr_addr_r  <= 'h0;
    req_addr_r <= 'h0; 
    req_data_r <= 'h0;  
    wr_data_r  <= 'h0;
  end
  else begin
    // Initialize
    if (init_rise_w) begin
      req_addr_r <= addr_i[ADDRWD-1:0];
      wr_addr_r  <= addr_i >> ADDRWD; 
      req_data_r <= wr_data_i[DATAWD-1:0]; 
      wr_data_r  <= wr_data_i >> DATAWD;
    end
    // Update address after READ,
    else if (req_r && !wr_rdn_r) begin
      req_addr_r <= wr_addr_r[ADDRWD-1:0]; 
      wr_addr_r  <= wr_addr_r >> ADDRWD; 
      req_data_r <= wr_data_r[DATAWD-1:0]; 
      wr_data_r  <= wr_data_r >> DATAWD;
    end
  end
end

// -----------------------------------------------------------------------------
// Block: State machine registers
// This block updates the current state and associated signals based on the 
// next state logic and the enable signal.
// -----------------------------------------------------------------------------
always @ (posedge lmmi_clk_i or negedge lmmi_resetn_i) begin
  if (!lmmi_resetn_i) begin
    cstate_r      <= IDLE;
    req_r         <= 'h0;
    wren_r        <= 'h0;
    addr_r        <= 'h0;
    wdata_r       <= 'h0;
    rdata_r       <= 'h0;
    rdvld_r       <= 'h0;
  end
  else begin
    cstate_r      <= disable_w ? IDLE : nstate_c;
    req_r         <= req_c;
    wren_r        <= wren_c;
    addr_r        <= addr_c;
    wdata_r       <= wdata_c;
    rdata_r       <= rdata_c;
    rdvld_r       <= rdvld_c;
  end
end


// -----------------------------------------------------------------------------
// Block: Main State Machine (Combinational Logic)
// This always block implements the main state machine controlling the transaction
// flow for the LMMI pseudo CSR interface. It determines when to issue requests,
// whether the operation is a WRITE or READ, and manages the transitions between
// the following states:
//   - IDLE: Waits for enable signal to start a new test sequence.
//   - SETUP: Prepares the next transaction (sets up address, data, and type).
//   - TXFR: Issues the request and waits for the operation to start.
//   - POST_WR: Waits for the write operation to complete.
//   - POST_RD: Waits for the read data to become valid and captures it.
//   - TXN_DONE: Indicates all transactions are complete and waits for reset.
// The state machine ensures that the module alternates between WRITE and READ
// operations, tracks transaction progress, and handles completion and reset.
// -----------------------------------------------------------------------------
always @(*) begin
  nstate_c = cstate_r;
  req_c    = req_r;
  wren_c   = wren_r;
  addr_c   = addr_r;
  wdata_c  = wdata_r;
  rdata_c  = rdata_r;
  rdvld_c  = rdvld_r;

  case (cstate_r)
    IDLE: begin
      req_c   = 'h0;
      wren_c  = 'h0;
      rdvld_c = 'h0;
      if (enable_q) begin
        nstate_c = SETUP;
      end
    end
    SETUP: begin
      req_c    = 1'b1;
      wren_c   = wr_rdn_r;
      addr_c   = req_addr_r;
      wdata_c  = req_data_r;
      nstate_c = TXFR;
    end
    TXFR: begin
      req_c    = 'h0;
      wren_c   = 'h0;
      if (wr_rdn_r) begin
        nstate_c = POST_WR;
      end
      else begin
        nstate_c = POST_RD;
      end
    end
    POST_WR: begin
      if (lmmi_ready_i) begin
        if (txn_cnt_r < TXN_LIMIT) begin
          nstate_c = IDLE;
        end
        else begin
          nstate_c = TXN_DONE;
        end
      end
      else begin
        nstate_c = POST_WR;
      end
    end
    POST_RD: begin
      if (lmmi_rdata_valid_i) begin
        rdata_c  = lmmi_rdata_i;
        rdvld_c  = 1'b1;
        if (lmmi_ready_i) begin
          if (txn_cnt_r < TXN_LIMIT) begin
            nstate_c = IDLE;
          end
          else begin
            nstate_c = TXN_DONE;
          end
        end
      end
      else begin
        nstate_c = POST_RD;
      end
    end
    TXN_DONE: begin
      req_c   = 'h0;
      wren_c  = 'h0;
      rdvld_c = 'h0;
      if (txn_cnt_r == 0) begin
        nstate_c = IDLE;
      end
      else begin
        nstate_c = TXN_DONE;
      end
    end
    default: begin
      nstate_c = cstate_r;   
    end
  endcase 
end

// -----------------------------------------------------------------------------
// Block: Comparator enable and expected data buffer management
// This block enables the comparator during READ transactions and updates the 
// expected data buffer based on the transaction sequence.
// -----------------------------------------------------------------------------
always @ (posedge lmmi_clk_i or negedge lmmi_resetn_i) begin
  if (!lmmi_resetn_i) begin
    req_en_r     <= 'h0;
    exp_dbuf_r   <= 'h0;
  end
  else begin
    if (lmmi_ready_i) begin
      // Enable compare every READ
      if (req_r && !wren_r && txn_cnt_r[0]) begin
        req_en_r    <= 'h1;
      end
      else if (rdvld_r) begin
        req_en_r   <= 'h0;
        if (insert_err_i) begin
          exp_dbuf_r <= exp_dbuf_r;
        end
        else begin
          exp_dbuf_r <= exp_dbuf_r >> DATAWD;
        end
      end
      else if (txn_cnt_r==1) begin
        exp_dbuf_r <= wr_data_i;
      end
    end
  end
end

// -----------------------------------------------------------------------------
// Block: Error flag management
// This block sets a sticky error flag if the read data does not match the 
// expected data during a valid comparison.
// -----------------------------------------------------------------------------
always @ (posedge lmmi_clk_i or negedge lmmi_resetn_i) begin
  if (!lmmi_resetn_i) begin
    cmp_err_r    <= 'h0;
  end
  else begin
    if (req_en_r && rdvld_r && |(rdata_r^exp_dbuf_r[DATAWD-1:0])) begin
      cmp_err_r <= 1'b1;
    end
    else begin
      cmp_err_r <= cmp_err_r;
    end
  end
end

// -----------------------------------------------------------------------------
// Block: Compare done flag management
// This block sets a flag indicating that all transactions are complete and 
// comparison is finished.
// -----------------------------------------------------------------------------
always @ (posedge lmmi_clk_i or negedge lmmi_resetn_i) begin
  if (!lmmi_resetn_i) begin
    cmp_done_r    <= 'h0;
  end
  else begin
    if (disable_w) begin
      cmp_done_r <= 1'b0;
    end
    else if (req_en_r && rdvld_r && txn_cnt_r>=TXN_LIMIT) begin
      cmp_done_r <= 1'b1;
    end
    else begin
      cmp_done_r <= cmp_done_r;
    end
  end
end

// -----------------------------------------------------------------------------
// Submodule Instantiations
// -----------------------------------------------------------------------------

endmodule