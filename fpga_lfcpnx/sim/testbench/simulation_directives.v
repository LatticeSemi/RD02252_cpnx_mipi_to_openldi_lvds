
///// Simulation Directives for CertusPro-NX MIPI to LVDS RD /////

`define SIM

//////////////////////

`define NUM_FRAMES 3

`define NUM_LINES  5

`define NUM_PIXELS 1920

///// DSI Control parameters /////

`define DSI_HSA_PAYLOAD       16'h007A

`define DSI_BLLP_PAYLOAD      16'h193A

`define DSI_HBP_PAYLOAD       16'h01AE

`define DSI_HFP_PAYLOAD       16'h0100

`define DSI_VSA_LINES         5

`define DSI_VBP_LINES         6

`define DSI_VFP_LINES         4

`define DSI_EOTP_ENABLE       1

`define DSI_LPS_BLLP_DURATION 2470000

`define DSI_LPS_HBP_DURATION  800000

`define DSI_LPS_HFP_DURATION  500000

///// CSI-2 Control parameter /////

`define DPHY_LPS_GAP    5000000

`define VIRTUAL_CHANNEL 2'h0

`define DPHY_DEBUG_ON   0

`define DPHY_CLK 10000	          // Rx Clock period in (ps) as per line rate 200 Mbps 

`define REF_CLK 50000	          // Reference clock in (ps) for 20 MHz. Also used as sync clock used for TxLVDS

`define FRAME_LPM_DELAY 160000000 // gap between Frames

`define READY_DURATION  1500000

///// For CSI-2 only. Used only if USE_I2C is defined from synthesis directives /////

//`define I2C_SW_RST_N        1'b0
//`define I2C_SR_DELAY        8'd2
//`define I2C_BAYER_PATTERN   2'b00
//`define I2C_TOP_TRIM        6'd0
//`define I2C_V_TX_LINE       12'd5
//`define I2C_LEFT_TRIM       6'd0
//`define I2C_H_TX_PEL        13'd1920
//`define I2C_VFP             6'd2
//`define I2C_VS_LENGTH       6'd2
//`define I2C_HFP             8'd2
//`define I2C_HS_LENGTH       8'd2

/////////////////////////////////////////////////
