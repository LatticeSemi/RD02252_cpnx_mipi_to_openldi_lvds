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
//==============================================================================
//==============================================================================
//  HWVAL MIPI - Configuration Defines
//==============================================================================
//  Edit this file to match your desired configuration.
//==============================================================================

//------------------------------------------------------------------------------
// 1. COMMON TEST SETTINGS
//------------------------------------------------------------------------------
`define TEST_PATT 8'hAA         // Test pattern (default: 8'hAA)
`define RECON_EN                // Enable lane reconfiguration 
                                // (requires LMMI_ON in IPs)

//------------------------------------------------------------------------------
// 2. BOARD SELECTION (Uncomment ONE board only)
//------------------------------------------------------------------------------
`define TGTBOARD_EVAL_AVANT      // Evaluation Board (LAVAT)

//------------------------------------------------------------------------------
// 3. COMMON IP SETTINGS
//------------------------------------------------------------------------------
`define FAMILY "LAV-AT"         // Device Family
`define FAM_LAVAT

`define DATA_RATE 800           // DPHY Rate (in Mbps)
//`define SKEWCAL_EN               //**** Comment out if data is <= 1500Mbps

// Gear selection (default: 8, uncomment for 16)
//`define GEAR_16

// Number of DPHY lanes (uncomment ONE only)
//`define NUM_LANE_1
//`define NUM_LANE_2
//`define NUM_LANE_3
`define NUM_LANE_4

// Protocol Formatter/Parser (comment out if bypassed)
`define PKT_MODE_ON             // Enable Protocol Formatter/Parser

// CRC Checking in Rx (requires PKT_MODE_ON, comment out if disabled)
`define CRC_CHK_ON

// DPHY Clock Mode (default: Continuous Clock, uncomment for HS+LP)
//`define CLK_HS_LP

//------------------------------------------------------------------------------
// 4. PROTOCOL INTERFACE
//------------------------------------------------------------------------------
`define INTF_CSI2               // Use CSI2 (comment out for DSI)

`ifdef INTF_CSI2
  `define DATA_TYPE "RAW8"
`else
  `define DATA_TYPE "RGB888"
`endif

//------------------------------------------------------------------------------
// 5. LMMI INTERFACE (Required for RECON_EN)
//------------------------------------------------------------------------------
//`define LMMI_ON               // Uncomment if interface is enabled in the IPs
`ifdef RECON_EN
  `define LMMI_ON
`endif

//------------------------------------------------------------------------------
// 6. DEBUGGING (Uncomment for debug)
//------------------------------------------------------------------------------
//`define DEBUG_ON

//------------------------------------------------------------------------------
// 7. MIPI TX SETTINGS
//------------------------------------------------------------------------------
`define TX_DPHY_IP_LATTICE      // Use Soft D-PHY (comment out for Hard D-PHY)
//`define TX_CIL_ENABLED        // Use CIL (comment out for CIL bypass)

//------------------------------------------------------------------------------
// 8. MIPI RX SETTINGS
//------------------------------------------------------------------------------
`define RX_DPHY_IP_LATTICE      // Use Soft D-PHY (comment out for Hard D-PHY)
//`define RX_CIL_ENABLED        // Use CIL (comment out for CIL bypass)

//------------------------------------------------------------------------------
// 9. DO NOT MODIFY BELOW THIS LINE
//------------------------------------------------------------------------------
`ifdef TX_DPHY_IP_LATTICE
  `define TX_ECLK_SCLK_ENABLE
  `undef TX_CIL_ENABLED
  `undef GEAR_16
`else 
  `undef CLK_HS_LP             // Hard CIL only supports HS_ONLY mode
`endif

`ifdef RX_DPHY_IP_LATTICE
  `undef RX_CIL_ENABLED
  `undef GEAR_16
`else 
  `undef CLK_HS_LP             // Hard CIL only supports HS_ONLY mode
`endif

`ifdef NUM_LANE_4
  `define NUM_LANE 4
`elsif NUM_LANE_3
  `define NUM_LANE 3
`elsif NUM_LANE_2
  `define NUM_LANE 2
`elsif NUM_LANE_1
  `define NUM_LANE 1
`endif

`ifdef GEAR_16
  `define GEAR 16
`else
  `define GEAR 8
`endif

`ifndef PKT_MODE_ON
  `undef CRC_CHK_ON           // CRC checking only applicable when Protocol Formatter/Parser is enabled
`endif

`define TINIT_ON                // Always enable TINIT