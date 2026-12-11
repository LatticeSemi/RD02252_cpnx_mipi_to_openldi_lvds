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
`timescale 1ps/1ps

// -----------------------------------------------------------------------------
// Include Testbench Defines
// This include brings in all testbench configuration macros and parameters
// such as FAMILY, NUM_LANE, DATA_RATE, and any other testbench-specific
// settings used throughout this file.
`include "defines_tb.v"

module tb_top();

// -----------------------------------------------------------------------------
// Local Parameters
// -----------------------------------------------------------------------------
// -----------------------------------------------------------------------------
// Testbench Configuration Parameters
// These localparams are set from included defines and control the testbench
// behavior and DUT configuration.
// -----------------------------------------------------------------------------
localparam FAMILY         = `FAMILY;        // Target FPGA family
localparam DPHY_LANES     = `NUM_LANE;      // Number of D-PHY lanes to use
localparam DPHY_RATE      = `DATA_RATE;     // D-PHY data rate (in Mbps)
localparam REF_CLOCK_FREQ = 125.000000;     // Reference clock frequency (MHz)

// Derivations
// Based on 1ps/1ps
localparam integer REFCLK_HLF_PRD = (500000/REF_CLOCK_FREQ);

// -----------------------------------------------------------------------------
// RTL Simulation Mode Configuration
// When RTL_SIM is defined, manually overwrite the SIM_MODE parameter for the
// D-PHY RX instance to enable faster simulation time. Only takes effect in
// Avant with DPHY_RATE >= 1000 (IMONDELAY==ENABLED).
// Will not work in GATE-LEVEL simulations.
// -----------------------------------------------------------------------------
`ifndef GATE_SIM
  `define RX_HIER_PATH tb_top.mipi_val_top_inst.mipi_rx_inst.u_dphyrx_ip.lscc_dphy_rx_inst
  `define TB_HIER_PATH tb_top.mipi_val_top_inst
  // Manual overwrite of SIM_MODE IP parameter for RTL Sim
  defparam `RX_HIER_PATH.SIM_MODE = 1;
  // Manual overwrite of RTL_SIM TB parameter for RTL Sim
  defparam `TB_HIER_PATH.RTL_SIM  = 1;
`endif


// -----------------------------------------------------------------------------
// Registers
// -----------------------------------------------------------------------------
reg        CLK_GSR        = 0;  // Global Set/Reset clock for GSR module
reg        USER_GSR       = 1;  // User Global Set/Reset signal

reg        refclk;              // Reference clock for the design
reg        reset_n;             // Active-low reset signal
reg        test_done;           // Indicates completion of the test sequence
reg        recon_en;            // Reconfiguration enable signal
reg [1:0]  recon_numlane;       // Number of D-PHY lanes for reconfiguration
reg [1:0]  tbact_numlane;       // Number of D-PHY lanes for TB

reg        tb_csr_err  = 0;    // Indicates if a LMMI data error has occurred
reg        tb_data_err = 0;    // Indicates if data mismatch error has occurred
reg [3:0]  lane_err    = 0;    // Per-lane error flags (supports up to 4 lanes)
reg [3:0]  lane_cfg    = 0;    // Per-lane cfg flags (supports up to 4 lanes)

// -----------------------------------------------------------------------------
// Wires
// -----------------------------------------------------------------------------
// D-PHY differential clock signals
wire                  clk_p_io;        // D-PHY clock positive
wire                  clk_n_io;        // D-PHY clock negative

// D-PHY differential data signals (per lane)
wire [DPHY_LANES-1:0] d_p_io;          // D-PHY data positive
wire [DPHY_LANES-1:0] d_n_io;          // D-PHY data negative

wire                  pattmode;        // Pattern mode select

// Output status signals from DUT
wire                  dut_data_err;    // Indicates data mismatch error
wire                  dut_data_chk;    // Indicates data check performed
wire                  dut_csr_chk;     // Indicates CSR (LMMI) transfer match
wire                  dut_data_to;     // Indicates data timeout error
wire                  dut_csr_err;     // Indicates CSR data error
// For testbench
wire                  data_err;
wire                  data_chk;
wire                  csr_chk;
wire                  data_to;
wire                  csr_err;

// -----------------------------------------------------------------------------
// Assignments
// -----------------------------------------------------------------------------
// -----------------------------------------------------------------------------
// Testbench assignment
// LEDs in CPNX eval board is active LOW (lights on if 0)
// If data check is enabled, LED should light
// If data error, LED should light
assign data_err = FAMILY == "LFCPNX" ? ~dut_data_err : dut_data_err;
assign data_chk = FAMILY == "LFCPNX" ? ~dut_data_chk : dut_data_chk;
assign csr_chk  = FAMILY == "LFCPNX" ? ~dut_csr_chk : dut_csr_chk;
assign data_to  = FAMILY == "LFCPNX" ? ~dut_data_to : dut_data_to;
assign csr_err  = FAMILY == "LFCPNX" ? ~dut_csr_err : dut_csr_err;

// -----------------------------------------------------------------------------
// 0 - Increment
// 1 - Fixed, gets value from BYTE_PTRN
assign pattmode =  1'b0;

// -----------------------------------------------------------------------------
// Blocks
// -----------------------------------------------------------------------------

//-----------------------------------------------------------------------------
// Reference Clock Generation
// Generates the reference clock (refclk) with half period based on 
// REF_CLOCK_FREQ.
//-----------------------------------------------------------------------------
initial begin
  refclk         = 1;
  #2000ps refclk = 1;
  forever #(REFCLK_HLF_PRD) refclk = ~refclk;
end

//-----------------------------------------------------------------------------
// Reset Sequence Initial Block
// This block generates the reset_n signal. It holds reset_n low for an initial
// period, then asserts it high after a short delay to release reset.
//-----------------------------------------------------------------------------
initial begin
  reset_n = 1'b0;
  #2000ns  reset_n = 1'b0;
  #(REFCLK_HLF_PRD*10) reset_n = 1'b1;
end

//-----------------------------------------------------------------------------
// Recon Enabling Sequence Initial Block
// This block sequences recon_en and recon_numlane to test reconfiguration
// under different DPHY_LANES and DPHY_RATE conditions. For Avant family with
// DPHY_RATE >= 1000, additional wait is inserted for IMON lock. The sequence
// toggles recon_en and changes recon_numlane to simulate lane reconfiguration.
//
// For Avant, when SIM_MODE==1, it will typically take up to ~3ms before 
// IMONDELAY locks when DPHY_RATE >= 1000.
//
// Target number of lane is set in the middle of active transaction to mimic 
// actual HW set-up where number of lane is set-up via DIP switch before 
// triggering reconfiguration push button.
//-----------------------------------------------------------------------------
initial begin
  test_done     = 1'b0;
  recon_en      = 1'b0;
  recon_numlane = DPHY_LANES-1;
  tbact_numlane = DPHY_LANES-1;
  `ifdef RECON_EN
    if (DPHY_RATE >= 1000 && FAMILY == "LAV-AT") begin // IMON Enabled
      // Wait for IMON to lock
      `ifndef PKT_MODE_ON
        #3125000ns
        if (DPHY_LANES > 3) begin 
          recon_numlane = 2'b10; // x3 lanes
          #125000ns
          recon_en      = 1'b1;
          tbact_numlane = recon_numlane;
          #200ns
          recon_en      = 1'b0;
        end
      `endif
      #3125000ns
      if (DPHY_LANES > 2) begin 
        recon_numlane = 2'b01; // x2 lanes
        #125000ns
        recon_en      = 1'b1;
        tbact_numlane = recon_numlane;
        #200ns
        recon_en      = 1'b0;
      end
      #3125000ns
      if (DPHY_LANES > 1) begin
        recon_numlane = 2'b00; // x1 lane
        #125000ns
        recon_en      = 1'b1;
        tbact_numlane = recon_numlane;
        #200ns
        recon_en      = 1'b0;
      end
      #3125000ns
      // Configure back to default settings
      recon_numlane = DPHY_LANES-1;
      #125000ns
      // Trigger
      recon_en      = 1'b1;
      tbact_numlane = recon_numlane;
      #200ns
      recon_en      = 1'b0;
      #3250000ns
      // Test done
      test_done = 1'b1;
    end
    else begin // No IMON
      `ifndef PKT_MODE_ON
        #125000ns
        if (DPHY_LANES > 3) begin 
          recon_numlane = 2'b10; // x3 lanes
          #125000ns
          recon_en      = 1'b1;
          tbact_numlane = recon_numlane;
          #200ns
          recon_en      = 1'b0;
        end
      `endif
      #125000ns
      if (DPHY_LANES > 2) begin 
        recon_numlane = 2'b01; // x2 lanes
        #125000ns
        recon_en      = 1'b1;
        tbact_numlane = recon_numlane;
        #200ns
        recon_en      = 1'b0;
      end
      #125000ns
      if (DPHY_LANES > 1) begin
        recon_numlane = 2'b00; // x1 lane
        #125000ns
        recon_en      = 1'b1;
        tbact_numlane = recon_numlane;
        #200ns
        recon_en      = 1'b0;
      end
      #125000ns
      // Configure back to default settings
      recon_numlane = DPHY_LANES-1;
      #125000ns
      // Trigger
      recon_en      = 1'b1;
      tbact_numlane = recon_numlane;
      #200ns
      recon_en      = 1'b0;
      #250000ns
      // Test done
      test_done = 1'b1;
    end
  `else
    if (DPHY_RATE >= 1000 && FAMILY == "LAV-AT") begin
      #3500000ns;
    end
    else begin
      #500000ns;
    end
    tbact_numlane = DPHY_LANES-1;
    test_done = 1'b1;
  `endif
end


//------------------------------------------------------------------------------
// Lane Configuration Check Block
// On detection of a data check (data_chk asserted), this block sets the
// corresponding lane in lane_cfg as checked. The lane is selected based on
// tbact_numlane, indicating which D-PHY lane was active during the check.
//------------------------------------------------------------------------------
always @(posedge data_chk) begin
  lane_cfg[tbact_numlane] <= 1'b1;
end

//------------------------------------------------------------------------------
// Data Error Handling Block
// On detection of a data error (data_err asserted), this block sets the
// tb_data_err flag and marks the corresponding lane in lane_err as having
// encountered an error. The lane is selected based on tbact_numlane.
//------------------------------------------------------------------------------
always @(posedge data_err) begin
  tb_data_err             <= 1'b1;
  lane_err[tbact_numlane] <= 1'b1;
end

//------------------------------------------------------------------------------
// CSR Error Handling Block
// On detection of a CSR error (csr_err asserted), this block sets the
// tb_csr_err flag to indicate a CSR data mismatch has occurred.
//------------------------------------------------------------------------------
always @(posedge csr_err) begin
  tb_csr_err   <= 1'b1;
end

//------------------------------------------------------------------------------
// Test Result and Watchdog Timeout Block
// This initial fork block launches two parallel threads:
//   1. Test Result Check Thread:
//      - Waits for test_done to be asserted.
//      - After a short delay, checks for CSR errors, data errors, 
//        or missing data check.
//      - Displays appropriate test result messages and stops simulation.
//   2. Watchdog Timeout Thread:
//      - Waits for data timeout (data_to asserted) before test_done.
//      - If triggered, displays timeout error and stops simulation.
// The simulation stops as soon as either thread completes (join_any).
//------------------------------------------------------------------------------
initial fork
  // Thread 1: Test Result Check
  begin
    @(posedge test_done);
    #1000ns;
    $display("*****************************************************************");
    $display("TEST: Number of D-PHY Lanes Checked");
    $display("\t 0: Not Checked ; 1: Checked");
    $display("\t x1 : %d",lane_cfg[0]);
    $display("\t x2 : %d",lane_cfg[1]);
    $display("\t x3 : %d",lane_cfg[2]);
    $display("\t x4 : %d",lane_cfg[3]);
    if (tb_csr_err) begin
      $display("*****************************************************************");
      $display("TEST ERROR: CSR Data Mismatch Encountered");
      $display("*****************************************************************");
    end
    if (tb_data_err) begin
      $display("*****************************************************************");
      $display("TEST ERROR: Data Mismatch Encountered");
      $display("\t 0: No Error ; 1: No Error");
      $display("\t x1 : %d",lane_err[0]);
      $display("\t x2 : %d",lane_err[1]);
      $display("\t x3 : %d",lane_err[2]);
      $display("\t x4 : %d",lane_err[3]);
      $display("*****************************************************************");
    end
    else if (!data_chk) begin
      $display("*****************************************************************");
      $display("TEST ERROR: Data Compare was not performed.");
      $display("*****************************************************************");
    end
    else begin
      $display("*****************************************************************");
      $display("TEST PASS: No Data Mismatch Encountered");
      if (data_chk) begin
      `ifdef PKT_MODE_ON
          $display("\t ** Short and Long Packets Detected.");
      `else
          $display("\t ** Raw Packets Detected.");
      `endif
      `ifdef RECON_EN
          if (csr_chk) begin
            $display("\t ** No. of LMMI transfer matches.");
          end
      `endif
      end
      $display("*****************************************************************");
    end
    $stop;
  end

  // Thread 2: Watchdog Timeout
  begin
    wait (data_to === 1'b1 && test_done === 1'b0);
    #1000ns;
    $display("*****************************************************************");
    $display("TEST ERROR: Data Timeout");
    $display("WATCHDOG TIMEOUT: data_to asserted before test_done!");
    $display("*****************************************************************");
    $stop;
  end
join_any

// -----------------------------------------------------------------------------
// Submodule Instantiations
// -----------------------------------------------------------------------------
//------------------------------------------------------------------------------
// Global Set/Reset (GSR) Instantiation
// Instantiates the appropriate GSR module based on the target family.
// For LAV-AT family, use GSRA with USER_GSR. Otherwise, use GSR with 
// USER_GSR and CLK_GSR.
//------------------------------------------------------------------------------
`ifdef FAM_LAVAT
  GSRA GSR_INST (
    .GSR_N(USER_GSR)
  );
`else
  GSR GSR_INST (
    .GSR_N(USER_GSR),
    .CLK  (CLK_GSR)
  );
`endif

//------------------------------------------------------------------------------
// MIPI Validation Top Module Instantiation
// Instantiates the lscc_mipi_val_top module, connecting D-PHY Tx/Rx signals,
// error/status outputs, reconfiguration controls, and clock/reset.
//------------------------------------------------------------------------------
lscc_mipi_val_top mipi_val_top_inst (
  // D-PHY Tx
  .tx_clk_p_io      (clk_p_io     ),
  .tx_clk_n_io      (clk_n_io     ),
  .tx_d_p_io        (d_p_io       ),
  .tx_d_n_io        (d_n_io       ),
  // D-PHY Rx
  .rx_clk_p_io      (clk_p_io     ),
  .rx_clk_n_io      (clk_n_io     ),
  .rx_d_p_io        (d_p_io       ),
  .rx_d_n_io        (d_n_io       ),

  .data_err_o       (dut_data_err ),
  .data_chk_o       (dut_data_chk ),
  .csr_chk_o        (dut_csr_chk  ),
  .data_to_err_o    (dut_data_to  ),
  .csr_err_o        (dut_csr_err  ),
  
  .pattmode_i       (pattmode     ),
  `ifdef INSERT_ERR
    .insert_err_i   (1'b1         ),
  `else
    .insert_err_i   (1'b0         ),
  `endif
  .recon_en_n_i     (~recon_en    ),
  .recon_numlane_i  (recon_numlane),
  
  `ifdef TGTBOARD_EVAL_AVANT
    `ifdef DEBUG_ON
      .debug_o       (            ),
      .debug_sw_i    (2'b00       ), // unused
    `endif
    .refclk_eval_dis_o (),
  `endif
  `ifdef TGTBOARD_EVAL_CPNX
    `ifdef DEBUG_ON
      .debug_o      (            ),
      .debug_sw_i   (2'b00       ), // unused
    `endif
  `endif
  .refclk_i         (refclk      ),
  .reset_n_i        (reset_n     )
);


endmodule
