//===========================================================================
// Filename: mipi2lvds_tb.v
// Copyright(c) 2019 Lattice Semiconductor Corporation. All rights reserved. 
//===========================================================================

`timescale 1 ps / 1 ps

//`include "synthesis_directives.v"
//`include "simulation_directives.v"

`include "./tb_include/dsi_model.v"
`include "./tb_include/csi2_model.v"
`include "./tb_include/lvds_deser.v"


`ifndef NUM_FRAMES 
   `define NUM_FRAMES 1
`endif

`ifndef NUM_LINES 
   `define NUM_LINES 1080
`endif

`ifndef DSI_VACT_PAYLOAD
   `define DSI_VACT_PAYLOAD 16'h1680
`endif

`ifndef DSI_HSA_PAYLOAD
   `define DSI_HSA_PAYLOAD 16'h007A
`endif

`ifndef DSI_BLLP_PAYLOAD
   `define DSI_BLLP_PAYLOAD 16'h193A
`endif

`ifndef DSI_HBP_PAYLOAD
   `define DSI_HBP_PAYLOAD 16'h01AE
`endif

`ifndef DSI_HFP_PAYLOAD
   `define DSI_HFP_PAYLOAD 16'h0100
`endif

`ifndef DSI_VSA_LINES 
   `define DSI_VSA_LINES 5
`endif

`ifndef DSI_VBP_LINES 
   `define DSI_VBP_LINES 36
`endif

`ifndef DSI_VFP_LINES 
   `define DSI_VFP_LINES 4
`endif

`ifndef DSI_EOTP_ENABLE 
   `define DSI_EOTP_ENABLE 1
`endif

`ifndef DSI_LPS_BLLP_DURATION 
   `define DSI_LPS_BLLP_DURATION 2470000
`endif

`ifndef DSI_LPS_HBP_DURATION 
   `define DSI_LPS_HBP_DURATION 800000
`endif

`ifndef DSI_LPS_HFP_DURATION 
   `define DSI_LPS_HFP_DURATION 500000
`endif

`ifndef VIRTUAL_CHANNEL 
   `define VIRTUAL_CHANNEL 2'h0
`endif

`ifndef DPHY_DEBUG_ON 
   `define DPHY_DEBUG_ON 0
`endif

`ifndef DPHY_CLK
   `define DPHY_CLK 2244
`endif

`ifdef RX_TYPE_DSI
	`ifdef RX_RGB666_LOOSE
		`define VIDEO_DATA_TYPE 6'h2E
	`elsif RX_RGB666
		`define VIDEO_DATA_TYPE 6'h1E
	`elsif RX_RGB888
		`define VIDEO_DATA_TYPE 6'h3E
	`endif
`elsif RX_TYPE_CSI2
	`ifdef RX_RGB888
		`define VIDEO_DATA_TYPE 6'h24
	`elsif RX_RAW8
		`define VIDEO_DATA_TYPE 6'h2A
	`elsif RX_RAW10
		`define VIDEO_DATA_TYPE 6'h2B
	`elsif RX_RAW12
		`define VIDEO_DATA_TYPE 6'h2C
	`elsif RX_RAW14
		`define VIDEO_DATA_TYPE 6'h2D
	`endif
`endif

`ifndef FRAME_LPM_DELAY
   `define FRAME_LPM_DELAY 5000000 
`endif

`ifndef READY_DURATION
   `define READY_DURATION 1500000
`endif

module top();

`ifdef RX_RGB888
	parameter RX_DT = "RGB888";
	parameter vact_payload = `NUM_PIXELS*3;
	parameter raw_width = 8;	// don't care
`elsif RX_RGB666
	parameter RX_DT = "RGB666";
	parameter vact_payload = `NUM_PIXELS*18/8;
	parameter raw_width = 8;	// don't care
`elsif RX_RAW8
	parameter RX_DT = "RAW8";
	parameter vact_payload = `NUM_PIXELS;
	parameter raw_width = 8;
`elsif RX_RAW10
	parameter RX_DT = "RAW10";
	parameter vact_payload = `NUM_PIXELS*10/8;
	parameter raw_width = 10;
`elsif RX_RAW12
	parameter RX_DT = "RAW12";
	parameter vact_payload = `NUM_PIXELS*12/8;
	parameter raw_width = 12;
`elsif RX_RAW14
	parameter RX_DT = "RAW14";
	parameter vact_payload = `NUM_PIXELS*14/8;
	parameter raw_width = 14;
`endif

`ifdef RX_CLK_MODE_HS_LP
	parameter RX_CLK_MODE = "HS_LP";
`else
	parameter RX_CLK_MODE = "HS_ONLY";
`endif

`ifdef SYNC_POLARITY_NEG
	parameter SYNC_POL = "NEGATIVE";
`else
	parameter SYNC_POL = "POSITIVE";
`endif

`ifdef DE_POLARITY_NEG
	parameter DE_POL = "NEGATIVE";
`else
	parameter DE_POL = "POSITIVE";
`endif


`ifdef RX_TYPE_CSI2
	parameter RX_TYPE = "CSI2";
`else
	parameter RX_TYPE = "DSI";
`endif

`ifdef TX_RGB888
	parameter TX_DT = "RGB888";
`elsif TX_RGB666
	parameter TX_DT = "RGB666";
`endif

`ifdef RX_GEAR_16
	parameter RX_GEAR = 16;
`else
	parameter RX_GEAR = 8;
`endif

`ifdef NUM_RX_LANE_1
   `define DPHY_LANE 1
`elsif NUM_RX_LANE_2
   `define DPHY_LANE 2
`else
   `define DPHY_LANE 4 
`endif

`ifdef TX_RGB888
	parameter tx_pd_width = 8;
`elsif TX_RGB666
	parameter tx_pd_width = 6;
`endif

`ifdef NUM_TX_CH_2
	parameter NUM_TX_CH = 2;
`else
	parameter NUM_TX_CH = 1;
`endif

`ifdef TX_GEAR_14
	parameter TX_GEAR = 14;
`else
	parameter TX_GEAR = 7;
`endif

   // Design parameters
   parameter dphy_num_lane = `DPHY_LANE; //number of dphy data lanes. currently, design only supports 4 lanes
   parameter integer dphy_clk_period = `DPHY_CLK; //in ps, clock period of DPHY. 

   // Testbench parameters for video data
   parameter num_frames = `NUM_FRAMES; // number of frames
   parameter num_lines = `NUM_LINES; //number of video lines
   `ifndef DPHY_LPX
      parameter t_lpx = 74000; 
   `else
      parameter t_lpx = `DPHY_LPX; //in ps, min of 74ns
   `endif

   `ifndef DPHY_CLK_PREPARE
      parameter t_clk_prepare = 38000; //in ps, set between 38 to 95 ns
   `else
      parameter t_clk_prepare = `DPHY_CLK_PREPARE; //in ps, set between 38 to 95 ns
   `endif
   `ifndef DPHY_CLK_ZERO
      parameter t_clk_zero = 262000; //in ps, (clk_prepare + clk_zero minimum should be 300ns)
   `else
      parameter t_clk_zero = `DPHY_CLK_ZERO; //in ps, (clk_prepare + clk_zero minimum should be 300ns)
   `endif
   `ifndef DPHY_CLK_PRE
      parameter t_clk_pre = 8*(dphy_clk_period/2); // in ps, minimum of 8*UI
   `else
      parameter t_clk_pre = `DPHY_CLK_PRE;
   `endif
   `ifndef DPHY_CLK_POST
      parameter t_clk_post = (60000 + (52*dphy_clk_period/2)); // in ps, minimum of 60ns+52*UI
   `else
      parameter t_clk_post = `DPHY_CLK_POST; // in ps, minimum of 60ns+52*UI
   `endif
   `ifndef DPHY_CLK_TRAIL
      parameter t_clk_trail = 60000; //in ps, minimum of 60ns
   `else
      parameter t_clk_trail = `DPHY_CLK_TRAIL; //in ps, minimum of 60ns
   `endif
   `ifndef DPHY_HS_PREPARE
      parameter t_hs_prepare = (40000 + (4*dphy_clk_period/2)); //in ps, set between 40ns+4*UI to max of 85ns+6*UI
   `else
      parameter t_hs_prepare = `DPHY_HS_PREPARE; //in ps, set between 40ns+4*UI to max of 85ns+6*UI
   `endif
   `ifndef DPHY_HS_ZERO
      parameter t_hs_zero = ((145000 + (10*dphy_clk_period/2)) - t_hs_prepare); //in ps, hs_prepare + hs_zero minimum should be 145ns+10*UI
   `else
      parameter t_hs_zero = `DPHY_HS_ZERO; //in ps, hs_prepare + hs_zero minimum should be 145ns+10*UI
   `endif
   `ifndef DPHY_HS_TRAIL
      parameter t_hs_trail = ((60000 + (4*dphy_clk_period/2)) + (105000 + (12*dphy_clk_period/2)))/2; //in ps, minimum should be 60ns+4*UI, max should be 105ns+12*UI
   `else
      parameter t_hs_trail = `DPHY_HS_TRAIL; //in ps, minimum should be 60ns+4*UI, max should be 105ns+12*UI
   `endif
  
   `ifndef DPHY_INIT
      parameter t_init = 100000000; //in ps
   `else
      parameter t_init = `DPHY_INIT;
   `endif

`ifndef DPHY_LPS_GAP 
   parameter lps_gap = 5000000;
`else
   parameter lps_gap = `DPHY_LPS_GAP;
`endif

`ifndef DPHY_INIT_DRIVE_DELAY
   `ifdef EXT_REF_CLK
   parameter init_drive_delay = 100000;
   `else
   parameter init_drive_delay = 80000000;
   `endif
`else
   parameter init_drive_delay = `DPHY_INIT_DRIVE_DELAY;
`endif 


`ifndef LS_LE_EN
	parameter ls_le_en = 0;
`else
	parameter ls_le_en = 1;
`endif



//   parameter vact_payload = `DSI_VACT_PAYLOAD; //VACT 2-byte word count (total number of bytes of active pixels in 1 line)
   parameter hsa_payload = `DSI_HSA_PAYLOAD; //HSA 2-byte word count (number of bytes of payload, see MIPI DSI spec v1.1 figure 30), used for Non-burst sync pulse
   parameter bllp_payload = `DSI_BLLP_PAYLOAD; //BLLP 2-byte word count (number of bytes of payload, see MIPI DSI spec v1.1 figure 30), used for HS_ONLY mode
   parameter hbp_payload = `DSI_HBP_PAYLOAD; //HBP 2-byte word count (number of bytes of payload, see MIPI DSI spec v1.1 figure 30), used for HS_ONLY mode and HS_LP Non-burst sync pulse
   parameter hfp_payload = `DSI_HFP_PAYLOAD; //HFP 2-byte word count (number of bytes of payload, see MIPI DSI spec v1.1 figure 30), used for HS_ONLY mode and HS_LP Non-burst sync pulse
   parameter lps_bllp_duration = `DSI_LPS_BLLP_DURATION; // in ps, used for HS_LP mode, this pertains to the LP-11 state duration for blanking
   parameter lps_hbp_duration = `DSI_LPS_HBP_DURATION; // in ps, used for HS_LP Non-burst sync events and burst mode, this pertains to the LP-11 state duration for horizontal back porch
   parameter lps_hfp_duration = `DSI_LPS_HFP_DURATION; // in ps, used for HS_LP Non-burst sync events and burst mode, this pertains to the LP-11 state duration for horizontal front porch
   parameter virtual_channel = `VIRTUAL_CHANNEL; // virtual channel ID. example: 2'h0 
   parameter video_data_type = `VIDEO_DATA_TYPE; // video data type DI. example: 6'h3E = RGB888 
   parameter vsa_lines = `DSI_VSA_LINES; // number of VSA lines, see MIPI DSI spec v1.1 figure 30
   parameter vbp_lines = `DSI_VBP_LINES; // number of VBP lines, see MIPI DSI spec v1.1 figure 30
   parameter vfp_lines = `DSI_VFP_LINES; // number of VFP lines, see MIPI DSI spec v1.1 figure 30
   parameter eotp_enable = `DSI_EOTP_ENABLE; // to enable/disable EOTP packet
   parameter debug_on = `DPHY_DEBUG_ON; // for enabling/disabling DPHY data debug messages
   parameter frame_gap = `FRAME_LPM_DELAY; //delay between frames (in ps)
   parameter ready_duration = `READY_DURATION; //duration of ready_o assertion when miscellaneous signals are disabled (in ps)


   `ifdef REF_CLK
      parameter refclk_period = `REF_CLK;
   `endif

   real dphy_clk;
   reg dphy_clk_i;
 
   //DUT input ports
   reg resetn;
   reg refclk_i;
   wire clk_ch0_p_i;
   wire clk_ch0_n_i;
   wire d0_ch0_p_i;
   wire d0_ch0_n_i;
   wire d1_ch0_p_i;
   wire d1_ch0_n_i;
   wire d2_ch0_p_i;
   wire d2_ch0_n_i;
   wire d3_ch0_p_i;
   wire d3_ch0_n_i;

   wire clk_ch0_p_i_w;
   wire clk_ch0_n_i_w;
   wire d0_ch0_p_i_w;
   wire d0_ch0_n_i_w;
   wire d1_ch0_p_i_w;
   wire d1_ch0_n_i_w;
   wire d2_ch0_p_i_w;
   wire d2_ch0_n_i_w;
   wire d3_ch0_p_i_w;
   wire d3_ch0_n_i_w;
 
   assign clk_ch0_p_i_w = clk_ch0_p_i;
   assign clk_ch0_n_i_w = clk_ch0_n_i;
   assign d0_ch0_p_i_w = d0_ch0_p_i;
   assign d0_ch0_n_i_w = d0_ch0_n_i;
   assign d1_ch0_p_i_w = d1_ch0_p_i;
   assign d1_ch0_n_i_w = d1_ch0_n_i;
   assign d2_ch0_p_i_w = d2_ch0_p_i;
   assign d2_ch0_n_i_w = d2_ch0_n_i;
   assign d3_ch0_p_i_w = d3_ch0_p_i;
   assign d3_ch0_n_i_w = d3_ch0_n_i;
   
   //DUT port output
   wire clk_ch0_p_o_w;
   wire d0_ch0_p_o_w;
   wire d1_ch0_p_o_w;
   wire d2_ch0_p_o_w;
   wire d3_ch0_p_o_w;
   wire clk_ch1_p_o_w;
   wire d0_ch1_p_o_w;
   wire d1_ch1_p_o_w;
   wire d2_ch1_p_o_w;
   wire d3_ch1_p_o_w;
   wire ready_o_w;
   wire pll_lock_w;

wire tx0_des_clk, tx0_des_vs, tx0_des_hs, tx0_des_de;
wire tx1_des_clk, tx1_des_vs, tx1_des_hs, tx1_des_de;

`ifdef TX_RGB888
	wire [7:0] tx0_des_r, tx0_des_g, tx0_des_b;
	wire [7:0] tx1_des_r, tx1_des_g, tx1_des_b;
`else
	wire [5:0] tx0_des_r, tx0_des_g, tx0_des_b;
	wire [5:0] tx1_des_r, tx1_des_g, tx1_des_b;
	wire [1:0] dummy0_r, dummy0_g, dummy0_b; 
	wire [1:0] dummy1_r, dummy1_g, dummy1_b; 
`endif



`ifdef RX_TYPE_CSI2
	`ifdef USE_I2C
		parameter THSD = 625000;
		//parameter SLAVE_ADDR = {`I2C_SLAVE_ADR_MSB, 2'b10};
		parameter SLAVE_ADDR = 7'h1D;
		parameter [12:0] I2C_H_TX_PEL = `I2C_H_TX_PEL;
		parameter [11:0] I2C_V_TX_LINE = `I2C_V_TX_LINE;
		tri1	scl, sda;
		reg		scl_tb, sda_tb;
		assign scl = scl_tb;
		assign sda = sda_tb;
		`include "./tb_include/i2c_tasks.v"

		reg [7:0]	i2c_reg_0_data = {7'd0, `I2C_SW_RST_N};
		reg [7:0]	i2c_reg_1_data = {3'd0, `I2C_SR_DELAY};
		reg [7:0]	i2c_reg_2_data = {6'd0, `I2C_BAYER_PATTERN};
		reg [7:0]	i2c_reg_3_data = `I2C_HFP;
		reg [7:0]	i2c_reg_4_data = `I2C_HS_LENGTH;
		reg [7:0]	i2c_reg_5_data = {2'd0, `I2C_VFP};
		reg [7:0]	i2c_reg_6_data = {2'd0, `I2C_VS_LENGTH};
		reg [7:0]	i2c_reg_7_data = {2'd0, `I2C_LEFT_TRIM};
		reg [7:0]	i2c_reg_8_data = I2C_H_TX_PEL[7:0];
		reg [7:0]	i2c_reg_9_data = {3'd0, I2C_H_TX_PEL[12:8]};
		reg [7:0]	i2c_reg_a_data = {2'd0, `I2C_TOP_TRIM};
		reg [7:0]	i2c_reg_b_data = I2C_V_TX_LINE[7:0];
		reg [7:0]	i2c_reg_c_data = {4'd0, I2C_V_TX_LINE[11:8]};
	`endif
`endif

`ifdef RX_TYPE_DSI
	`include "./tb_include/lvds_checker_dsi.v"
`elsif RX_TYPE_CSI2
	`include "./tb_include/lvds_checker_csi2.v"
`endif

always #(dphy_clk/2) dphy_clk_i = ~dphy_clk_i;

initial begin
	$timeformat(-12,0,"",10);
	resetn = 1;
	refclk_i = 0;
	dphy_clk_i = 0;
	if(`DPHY_CLK%2 > 0) begin
		dphy_clk = `DPHY_CLK - 1;
	end
	else begin
		dphy_clk = `DPHY_CLK;
	end
	//#(50000);
	#(dphy_clk_period*8*23);
	resetn = 0; //reset at start of sim

	$display("%0t TEST START\n",$realtime);
//      #(dphy_clk_period*8*3);
	#(dphy_clk_period*8*23);
	resetn = 1;
	`ifdef RX_TYPE_CSI2
		`ifdef USE_I2C
			$display("I2C Register Write by Host");
			I2C_REG_WR_MULTI (4'd13, 8'h0, {i2c_reg_c_data, i2c_reg_b_data, i2c_reg_a_data, i2c_reg_9_data,
											i2c_reg_8_data, i2c_reg_7_data, i2c_reg_6_data, i2c_reg_5_data,
											i2c_reg_4_data, i2c_reg_3_data, i2c_reg_2_data, i2c_reg_1_data,
											i2c_reg_0_data});
			$display("I2C Register Write Done");
			#3000
			I2C_REG_WR_MULTI (4'd1, 8'h0, 8'h01);	// release SW reset
			$display("Software Reset release by I2C Register Write");
		`endif
	`endif

	if(dut.tx_rdy == 0) begin 
		@(posedge dut.tx_rdy);
	end
	$display("%t tx_rdy asserted\n", $time);
	`ifdef RX_TYPE_DSI
		`ifdef RX_CLK_MODE_HS_ONLY
			if (mipi_rx.dphy_clk_start == 0) begin
				@(posedge mipi_rx.dphy_clk_start);
			end
		`endif
	`endif
	$display("%t MIPI D-PHY Clock begins...\n", $time);
	//#100000
	#1000_000;
	mipi_rx.dphy_active = 1;
//      `ifdef NUM_RX_CH_2
//         dsi_ch1.dphy_active = 1;
//      `endif

	$display("%t Activating DSI/CSI-2 model\n", $time);
//      `ifdef NUM_RX_CH_1
	@(negedge mipi_rx.dphy_active);
//      `else
//         @(negedge (mipi_rx.dphy_active && dsi_ch1.dphy_active));
//      `endif
	#100000;

	`ifdef RX_TYPE_CSI2
		if (NUM_TX_CH == 1) begin
			`ifdef USE_I2C
				if (tx0_de_pel_cnt == (`NUM_FRAMES - 1) * `I2C_H_TX_PEL * `I2C_V_TX_LINE) begin
					$display("Total pixels checked were %0d = %0d Frames x %0d x pels x %0d lines : all matched !!!!!", tx0_de_pel_cnt, `NUM_FRAMES-1, `I2C_H_TX_PEL, `I2C_V_TX_LINE);
					$display("\n### SIMULATION_PASSED ###\n");
				end
				else begin
					$display("Total pixels checked were %0d != %0d Frames x %0d x pels x %0d lines : count mismatch !!!!!", tx0_de_pel_cnt, `NUM_FRAMES-1, `I2C_H_TX_PEL, `I2C_V_TX_LINE);
					$display("\n### SIMULATION_FAILED ###\n");
				end
			`else
				if (tx0_de_pel_cnt == (`NUM_FRAMES - 1) * `H_TX_PEL * `V_TX_LINE) begin
					$display("Total pixels checked were %0d = %0d Frames x %0d x pels x %0d lines : all matched !!!!!", tx0_de_pel_cnt, `NUM_FRAMES-1, `H_TX_PEL, `V_TX_LINE);
					$display("\n### SIMULATION_PASSED ###\n");
				end
				else begin
					$display("Total pixels checked was %0d != %0d Frames x %0d x pels x %0d lines : count mismatch !!!!!", tx0_de_pel_cnt, `NUM_FRAMES-1, `H_TX_PEL, `V_TX_LINE);
					$display("\n### SIMULATION_FAILED ###\n");
				end
			`endif
		end
		else if (NUM_TX_CH == 2) begin
			`ifdef USE_I2C
				if ((tx0_de_pel_cnt + tx1_de_pel_cnt) == (`NUM_FRAMES - 1) * `I2C_H_TX_PEL * `I2C_V_TX_LINE) begin
					$display("Total pixels checked were %0d = %0d Frames x %0d x pels x %0d lines : all matched !!!!!", (tx0_de_pel_cnt+tx1_de_pel_cnt), `NUM_FRAMES-1, `I2C_H_TX_PEL, `I2C_V_TX_LINE);
					$display("\n### SIMULATION_PASSED ###\n");
				end
				else begin
					$display("Total pixels checked were %0d != %0d Frames x %0d x pels x %0d lines : count mismatch !!!!!", (tx0_de_pel_cnt+tx1_de_pel_cnt), `NUM_FRAMES-1, `I2C_H_TX_PEL, `I2C_V_TX_LINE);
					$display("\n### SIMULATION_FAILED ###\n");
				end
			`else
				if ((tx0_de_pel_cnt+tx1_de_pel_cnt) == (`NUM_FRAMES - 1) * `H_TX_PEL * `V_TX_LINE) begin
					$display("Total pixels checked were %0d = %0d Frames x %0d x pels x %0d lines : all matched !!!!!", (tx0_de_pel_cnt+tx1_de_pel_cnt), `NUM_FRAMES-1, `H_TX_PEL, `V_TX_LINE);
					$display("\n### SIMULATION_PASSED ###\n");
				end
				else begin
					$display("Total pixels checked were %0d != %0d Frames x %0d x pels x %0d lines : count mismatch !!!!!", (tx0_de_pel_cnt+tx1_de_pel_cnt), `NUM_FRAMES-1, `H_TX_PEL, `V_TX_LINE);
					$display("\n### SIMULATION_FAILED ###\n");
				end
			`endif
		end
	`else	// DSI
		if (NUM_TX_CH == 1) begin
			if (tx0_de_pel_cnt == `NUM_FRAMES * `NUM_PIXELS * `NUM_LINES) begin
				$display("Total pixels checked were %0d = %0d Frames x %0d x pels x %0d lines : all matched !!!!!", tx0_de_pel_cnt, `NUM_FRAMES, `NUM_PIXELS, `NUM_LINES);
				$display("\n### SIMULATION_PASSED ###\n");
			end
			else begin
				$display("Total pixels checked was %0d != %0d Frames x %0d x pels x %0d lines : count mismatch !!!!!", tx0_de_pel_cnt, `NUM_FRAMES, `NUM_PIXELS, `NUM_LINES);
				$display("\n### SIMULATION_FAILED ###\n");
			end
		end
		else if (NUM_TX_CH == 2) begin
			if ((tx0_de_pel_cnt + tx1_de_pel_cnt) == `NUM_FRAMES * `NUM_PIXELS * `NUM_LINES) begin
				$display("Total pixels checked were %0d = %0d Frames x %0d x pels x %0d lines : all matched !!!!!", (tx0_de_pel_cnt + tx1_de_pel_cnt), `NUM_FRAMES, `NUM_PIXELS, `NUM_LINES);
				$display("\n### SIMULATION_PASSED ###\n");
			end
			else begin
				$display("Total pixels checked was %0d != %0d Frames x %0d x pels x %0d lines : count mismatch !!!!!", (tx0_de_pel_cnt + tx1_de_pel_cnt), `NUM_FRAMES, `NUM_PIXELS, `NUM_LINES);
				$display("\n### SIMULATION_FAILED ###\n");
			end
		end
	`endif

	$display("%0t TEST END\n",$realtime);
	$stop;
end

`ifdef RX_CLK_MODE_HS_LP
	`ifdef REF_CLK
		always #(refclk_period/2) refclk_i =~ refclk_i; 
	`else
		`ifdef RX_GEAR_16
			always #(dphy_clk*4) refclk_i =~ refclk_i;    
		`else      
			always #(dphy_clk*2) refclk_i =~ refclk_i;    
		`endif
	`endif
`elsif EXT_REF_CLK
	`ifdef REF_CLK
		always #(refclk_period/2) refclk_i =~ refclk_i; 
	`else
		`ifdef RX_GEAR_16
			always #(dphy_clk*4) refclk_i =~ refclk_i;    
		`else      
			always #(dphy_clk*2) refclk_i =~ refclk_i;    
		`endif
	`endif
`endif


PUR PUR_INST(resetn);

`ifdef RX_TYPE_DSI
	dsi_model #(
		.dphy_num_lane     (dphy_num_lane    ), 
		.dphy_clk_period   (dphy_clk_period  ),
		.num_frames        (num_frames       ),
		.num_lines         (num_lines        ),   
		.t_lpx             (t_lpx            ),  
		.t_clk_prepare     (t_clk_prepare    ),  
		.t_clk_zero        (t_clk_zero       ),  
		.t_clk_pre         (t_clk_pre        ),  
		.t_clk_post        (t_clk_post       ),  
		.t_clk_trail       (t_clk_trail      ),  
		.t_hs_prepare      (t_hs_prepare     ),  
		.t_hs_zero         (t_hs_zero        ),  
		.t_hs_trail        (t_hs_trail       ), 
		.t_init            (t_init           ), 
		.hsa_payload       (hsa_payload      ),
		.bllp_payload      (bllp_payload     ),
		.hbp_payload       (hbp_payload      ),
		.hfp_payload       (hfp_payload      ),
		.lps_bllp_duration (lps_bllp_duration),
		.lps_hfp_duration  (lps_hfp_duration ),
		.lps_hbp_duration  (lps_hbp_duration ),
		.vact_payload      (vact_payload     ),
		.virtual_channel   (virtual_channel  ),
		.video_data_type   (video_data_type  ),
		.vsa_lines         (vsa_lines        ),
		.vbp_lines         (vbp_lines        ),
		.vfp_lines         (vfp_lines        ),
		.eotp_enable       (eotp_enable      ),
		.frame_gap         (frame_gap        ),
		.debug_on          (debug_on         )  
	) mipi_rx (
		.resetn		(resetn),
		.clk_p_i	(clk_ch0_p_i),
		.clk_n_i	(clk_ch0_n_i),
		.d0_p_io	(d0_ch0_p_i),
		.d0_n_io	(d0_ch0_n_i),
		.d1_p_i		(d1_ch0_p_i),
		.d1_n_i		(d1_ch0_n_i),
		.d2_p_i		(d2_ch0_p_i),
		.d2_n_i		(d2_ch0_n_i),
		.d3_p_i		(d3_ch0_p_i),
		.d3_n_i		(d3_ch0_n_i)
	);
`elsif RX_TYPE_CSI2
	wire [dphy_num_lane-1:0] ch0_do_p_i, ch0_do_n_i;
	assign d0_ch0_p_i = ch0_do_p_i[0];
	assign d0_ch0_n_i = ch0_do_n_i[0];
	`ifndef NUM_RX_LANE_1
		assign d1_ch0_p_i = ch0_do_p_i[1];
		assign d1_ch0_n_i = ch0_do_n_i[1];
		`ifdef NUM_RX_LANE_4
			assign d2_ch0_p_i = ch0_do_p_i[2];
			assign d2_ch0_n_i = ch0_do_n_i[2];
			assign d3_ch0_p_i = ch0_do_p_i[3];
			assign d3_ch0_n_i = ch0_do_n_i[3];
		`endif
	`endif

	csi2_model #(
		.vc_mode			("PASS_THROUGH"),  
		.clk_mode			(RX_CLK_MODE),
		.num_lines			(num_lines),  
		.num_pixels			(`NUM_PIXELS),  
		.num_payload		(vact_payload),  
		.num_frames			(num_frames),
		.active_dphy_lanes	(dphy_num_lane),  
		.dphy_clk_period	(dphy_clk_period),  
		.data_type			(video_data_type),
		.raw_width			(raw_width),
		.tx_pd_width		(tx_pd_width),
	`ifdef USE_I2C
		.bayer_pattern		(`I2C_BAYER_PATTERN),
	`else
		.bayer_pattern		(`BAYER_PATTERN),
	`endif
		.frame_counter		("OFF"),
		.frame_count_max	(2),
		.t_lpx				(t_lpx            ),  
		.t_clk_prepare		(t_clk_prepare    ),  
		.t_clk_zero			(t_clk_zero       ),  
		.t_clk_trail		(t_clk_trail      ),  
		.t_clk_pre			(t_clk_pre        ),
		.t_clk_post			(t_clk_post       ),
		.t_hs_prepare		(t_hs_prepare     ),  
		.t_hs_zero			(t_hs_zero        ),  
		.t_hs_trail			(t_hs_trail       ),  
		.lps_gap			(lps_gap          ),  
		.frame_gap			(frame_gap        ),
		.init_drive_delay	(init_drive_delay),
		.dphy_ch			(0),
		.dphy_vc			(virtual_channel),
		.new_vc				(1),
		.long_even_line_en	(0),
		.ls_le_en			(ls_le_en),
		.fnum_embed			("OFF"),
		.fnum_max			(2),
		.debug				(debug_on)
	) mipi_rx (
		.refclk_i		(dphy_clk_i),
		.resetn			(resetn),
	`ifndef RX_CLK_MODE_HS_ONLY
		.clk_p_i		(clk_ch0_p_i),
		.clk_n_i		(clk_ch0_n_i),
		.cont_clk_p_i	(),
		.cont_clk_n_i	(),
	`else
		.clk_p_i		(),
		.clk_n_i		(),
		.cont_clk_p_i	(clk_ch0_p_i),
		.cont_clk_n_i	(clk_ch0_n_i),
	`endif
		.do_p_i			(ch0_do_p_i),
		.do_n_i			(ch0_do_n_i)
	);
`endif


mipi2lvds_LFCPNX dut (
`ifdef RX_TYPE_CSI2
	`ifdef USE_I2C
	.scl(scl),
	.sda(sda),
	`endif
`endif
   // reference clock and reset
`ifdef RX_CLK_MODE_HS_LP
	.ref_clk_i(refclk_i),
`elsif EXT_REF_CLK
	.ref_clk_i(refclk_i),
`endif
	.reset_n_i(resetn), 
   // DPHY interface 
	.rx_clk_p_i	(clk_ch0_p_i_w), 
	.rx_clk_n_i	(clk_ch0_n_i_w),
	.rx_d0_p_i	(d0_ch0_p_i_w),
	.rx_d0_n_i	(d0_ch0_n_i_w),
`ifndef NUM_RX_LANE_1
	.rx_d1_p_i	(d1_ch0_p_i_w),
	.rx_d1_n_i	(d1_ch0_n_i_w),
	`ifdef NUM_RX_LANE_4
	.rx_d2_p_i	(d2_ch0_p_i_w),
	.rx_d2_n_i	(d2_ch0_n_i_w),
	.rx_d3_p_i	(d3_ch0_p_i_w),
	.rx_d3_n_i	(d3_ch0_n_i_w),
	`endif
`endif
/*  
  `ifdef NUM_RX_CH_2      
   .clk_ch1_p_i(clk_ch1_p_i_w), 
   .clk_ch1_n_i(clk_ch1_n_i_w),
   .d0_ch1_p_i(d0_ch1_p_i_w),
   .d0_ch1_n_i(d0_ch1_n_i_w),
   .d1_ch1_p_i(d1_ch1_p_i_w),
   .d1_ch1_n_i(d1_ch1_n_i_w),
   .d2_ch1_p_i(d2_ch1_p_i_w),
   .d2_ch1_n_i(d2_ch1_n_i_w),
   .d3_ch1_p_i(d3_ch1_p_i_w),
   .d3_ch1_n_i(d3_ch1_n_i_w),
  `endif
*/
    // LVDS output 
	.tx0_d0_p_o		(d0_ch0_p_o_w),
	.tx0_d1_p_o		(d1_ch0_p_o_w),
	.tx0_d2_p_o		(d2_ch0_p_o_w),
`ifdef TX_RGB888
	.tx0_d3_p_o		(d3_ch0_p_o_w),
`endif
`ifdef NUM_TX_CH_2
	.tx1_clk_p_o	(clk_ch1_p_o_w),
	.tx1_d0_p_o		(d0_ch1_p_o_w),
	.tx1_d1_p_o		(d1_ch1_p_o_w),
	.tx1_d2_p_o		(d2_ch1_p_o_w),
	`ifdef TX_RGB888
	.tx1_d3_p_o		(d3_ch1_p_o_w),
	`endif
`endif
	.tx0_clk_p_o	(clk_ch0_p_o_w)
);

lvds_deser #(
	.RX_TYPE			(RX_TYPE),
	.RX_DT				(RX_DT),
	.TX_DT				(TX_DT),
	.RX_GEAR			(RX_GEAR),
	.TX_GEAR			(TX_GEAR),
	.NUM_TX_CH			(NUM_TX_CH),
	.RX_LANE_COUNT		(`DPHY_LANE),
	.sync_polarity		(SYNC_POL),
//	.de_polarity		(DE_POL),
	.dphy_num_lane     (dphy_num_lane    ), 
	.dphy_clk_period   (dphy_clk_period  )
) lvds_deser (
	.reset_n		(resetn),
	.tx0_lvds_clk	(clk_ch0_p_o_w),
	.tx0_d0_p		(d0_ch0_p_o_w),
	.tx0_d1_p		(d1_ch0_p_o_w),
	.tx0_d2_p		(d2_ch0_p_o_w),
	.tx0_d3_p		(d3_ch0_p_o_w),
	.tx1_lvds_clk	(clk_ch1_p_o_w),
	.tx1_d0_p		(d0_ch1_p_o_w),
	.tx1_d1_p		(d1_ch1_p_o_w),
	.tx1_d2_p		(d2_ch1_p_o_w),
	.tx1_d3_p		(d3_ch1_p_o_w),
	.tx0_des_clk	(tx0_des_clk),
	.tx0_des_vs		(tx0_des_vs),
	.tx0_des_hs		(tx0_des_hs),
	.tx0_des_de		(tx0_des_de),
`ifdef TX_RGB888
	.tx0_des_r		(tx0_des_r),
	.tx0_des_g		(tx0_des_g),
	.tx0_des_b		(tx0_des_b),
`else // RX_RGB666
	.tx0_des_r		({dummy0_r, tx0_des_r}),
	.tx0_des_g		({dummy0_g, tx0_des_g}),
	.tx0_des_b		({dummy0_b, tx0_des_b}),
`endif
	.tx1_des_clk	(tx1_des_clk),
	.tx1_des_vs		(tx1_des_vs),
	.tx1_des_hs		(tx1_des_hs),
	.tx1_des_de		(tx1_des_de),
`ifdef TX_RGB888
	.tx1_des_r		(tx1_des_r),
	.tx1_des_g		(tx1_des_g),
	.tx1_des_b		(tx1_des_b)
`else // RX_RGB666
	.tx1_des_r		({dummy1_r, tx1_des_r}),
	.tx1_des_g		({dummy1_g, tx1_des_g}),
	.tx1_des_b		({dummy1_b, tx1_des_b})
`endif
);

endmodule

