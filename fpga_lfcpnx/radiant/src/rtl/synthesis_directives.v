// =============================================================================
// >>>>>>>>>>>>>>>>>>>>>>>>> COPYRIGHT NOTICE <<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<
// -----------------------------------------------------------------------------
//   Copyright (c) 2022 by Lattice Semiconductor Corporation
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

///// Synthesis Directives for CertusPro-NX MIPI to LVDS RD /////

///// Directives for RX DPHY IP /////

// RxDPHY Type will be always SOFT for CertusPro-NX device

`define RX_TYPE_CSI2	             // Use RX_TYPE_CSI2 or RX_TYPE_DSI
`define	NUM_RX_LANE_4	             // select NUM_RX_LANE_1, NUM_RX_LANE_2, or NUM_RX_LANE_4
`define RX_GEAR_8	             // Always 8. Do not modify.
`define RX_CLK_MODE_HS_ONLY	     // Use when Rx clock mode is continuous or comment it
//`define RX_CLK_MODE_HS_LP	     // Use when Rx clock mode is Non-continuous or comment it

//`define USE_I2C                    // Define to use I2C slave. Applicable only if RX type CSI-2 is used

///// Define Rx data type here similar to one used in Byte to Pixel IP /////
//`define RX_RGB888
//`define RX_RAW8
//`define RX_RAW10
//`define RX_RAW12
`define RX_RAW14

///// Line buffer depth needed to cover RX pixel count for RAW8, RAW10, RAW12 or RAW14 /////
//`define LB_DEPTH_512
//`define LB_DEPTH_1024
//`define LB_DEPTH_2048
`define LB_DEPTH_4096             

///// Settings could be overwritten by I2C registers /////

//`define SW_RST_N    1'b0          // used only when USE_I2C is defined
`define SR_DELAY      8'd2
`define BAYER_PATTERN 2'b00
`define HFP           8'd2
`define HS_LENGTH     8'd2
`define VFP           6'd2
`define VS_LENGTH     6'd2
`define LEFT_TRIM     6'd0
`define H_TX_PEL      12'd1920
`define TOP_TRIM      6'd0
`define V_TX_LINE     12'd5
//////////////////////////////////////////////////////////

`define SYNC_POLARITY_POS	   // Select SYNC_POLARITY_POS or SYNC_POLARITY_NEG
`define DE_POLARITY_POS		   // Select DE_POLARITY_POS or DE_POLARITY_NEG 

///// Directives for TX LVDS IP /////

`define NUM_TX_CH_2	           // Select NUM_TX_CH_1 or NUM_TX_CH_2
`define TX_GEAR_7	           // Always 7. Do not modify
`define TX_RGB888                  // Tx LVDS video packet data type. Always RGB888. Do not modify.
`define EXT_REF_CLK	           // Always enabled to externally provide 20MHz sync clock to TxLVDS IP
                                   // This clock value must be lower than all clocks in the system

//`define SIM
