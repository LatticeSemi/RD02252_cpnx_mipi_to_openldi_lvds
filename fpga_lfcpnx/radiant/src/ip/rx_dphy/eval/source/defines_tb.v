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
//-- Force error in data compare
//`define INSERT_ERR

// -----------------------------------------------------------------------------
//-- Define when running Gate-level simulations
//`define GATE_SIM

// -----------------------------------------------------------------------------
//-- Define Device Family
`define FAM_LAVAT
//`define FAM_LFCPNX

`ifdef FAM_LAVAT
  `include "defines_avant.v"
`elsif FAM_LFCPNX
  `include "defines_cpnx.v"
`endif