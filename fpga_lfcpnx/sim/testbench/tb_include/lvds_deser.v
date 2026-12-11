//===========================================================================
// Filename: lvds_checker.v
// Copyright(c) 2019 Lattice Semiconductor Corporation. All rights reserved. 
//===========================================================================
`timescale 1 ps / 1 ps

module lvds_deser #(
   // Design parameters
	parameter RX_TYPE = "DSI",
	parameter RX_DT = "RGB888",
	parameter TX_DT = "RGB888",
	parameter RX_GEAR = 16,
	parameter TX_GEAR = 14,
	parameter NUM_TX_CH = 2,
	parameter RX_LANE_COUNT = 4,
	parameter sync_polarity = "POSITIVE",	// POSITIVE or NEGATIVE
//	parameter de_polarity = "POSITIVE",	// POSITIVE or NEGATIVE
	parameter dphy_num_lane = 4, //number of dphy data lanes. 
	parameter dphy_clk_period = 1683 //in ps, clock period of DPHY. 
)(
	input	reset_n,
	input	tx0_lvds_clk,
	input	tx0_d0_p,
	input	tx0_d1_p,
	input	tx0_d2_p,
	input	tx0_d3_p,
	input	tx1_lvds_clk,
	input	tx1_d0_p,
	input	tx1_d1_p,
	input	tx1_d2_p,
	input	tx1_d3_p,
	output wire	tx0_des_clk,
	output wire	tx0_des_vs,
	output wire	tx0_des_hs,
	output wire	tx0_des_de,
	output wire	[7:0] tx0_des_r,
	output wire	[7:0] tx0_des_g,
	output wire	[7:0] tx0_des_b,
	output wire	tx1_des_clk,
	output wire	tx1_des_vs,
	output wire	tx1_des_hs,
	output wire	tx1_des_de,
	output wire	[7:0] tx1_des_r,
	output wire	[7:0] tx1_des_g,
	output wire	[7:0] tx1_des_b
);

parameter CLK_SHIFT_UNIT = ((RX_TYPE == "DSI") & (TX_DT == "RGB888")) ? dphy_clk_period*(RX_GEAR/2)*24*NUM_TX_CH*TX_GEAR/RX_LANE_COUNT/RX_GEAR/TX_GEAR/14 :
							((RX_TYPE == "DSI") & (TX_DT == "RGB666")) ? dphy_clk_period*(RX_GEAR/2)*18*NUM_TX_CH*TX_GEAR/RX_LANE_COUNT/RX_GEAR/TX_GEAR/14 :
							((RX_TYPE == "CSI2") & (RX_DT == "RGB888") & (TX_DT == "RGB888")) ? dphy_clk_period*(RX_GEAR/2)*24*NUM_TX_CH*TX_GEAR/RX_LANE_COUNT/RX_GEAR/TX_GEAR/14 :
							((RX_TYPE == "CSI2") & (RX_DT == "RAW8") & (TX_DT == "RGB888")) ? dphy_clk_period*(RX_GEAR/2)*8*NUM_TX_CH*TX_GEAR/RX_LANE_COUNT/RX_GEAR/TX_GEAR/14 :
							((RX_TYPE == "CSI2") & (RX_DT == "RAW10") & (TX_DT == "RGB888")) ? dphy_clk_period*(RX_GEAR/2)*10*NUM_TX_CH*TX_GEAR/RX_LANE_COUNT/RX_GEAR/TX_GEAR/14 :
							((RX_TYPE == "CSI2") & (RX_DT == "RAW12") & (TX_DT == "RGB888")) ? dphy_clk_period*(RX_GEAR/2)*12*NUM_TX_CH*TX_GEAR/RX_LANE_COUNT/RX_GEAR/TX_GEAR/14 :
							((RX_TYPE == "CSI2") & (RX_DT == "RAW14") & (TX_DT == "RGB888")) ? dphy_clk_period*(RX_GEAR/2)*14*NUM_TX_CH*TX_GEAR/RX_LANE_COUNT/RX_GEAR/TX_GEAR/14 :
							0;


//parameter CLK_SHIFT_UNIT = ((RX_TYPE == "DSI") & (TX_DT == "RGB888")) ? dphy_clk_period*(RX_GEAR/2)*24*NUM_TX_CH*TX_GEAR/RX_LANE_COUNT/RX_GEAR/TX_GEAR/14 :
//							((RX_TYPE == "DSI") & (TX_DT == "RGB666")) ? dphy_clk_period*(RX_GEAR/2)*18*NUM_TX_CH*TX_GEAR/RX_LANE_COUNT/RX_GEAR/TX_GEAR/14 :
//							((RX_TYPE == "CSI2") & (RX_DT == "RGB888") & (TX_DT == "RGB888")) ? dphy_clk_period*(RX_GEAR/2)*24*NUM_TX_CH*TX_GEAR/RX_LANE_COUNT/RX_GEAR/TX_GEAR/14 :
//							((RX_TYPE == "CSI2") & (RX_DT == "RAW8") & (TX_DT == "RGB888")) ? dphy_clk_period*(RX_GEAR/2)*8*NUM_TX_CH*TX_GEAR/RX_LANE_COUNT/RX_GEAR/TX_GEAR/14 :
//							((RX_TYPE == "CSI2") & (RX_DT == "RAW10") & (TX_DT == "RGB888")) ? dphy_clk_period*(RX_GEAR/2)*10*NUM_TX_CH*TX_GEAR/RX_LANE_COUNT/RX_GEAR/TX_GEAR/14 :
//							((RX_TYPE == "CSI2") & (RX_DT == "RAW12") & (TX_DT == "RGB888")) ? dphy_clk_period*(RX_GEAR/2)*12*TX_GEAR/RX_LANE_COUNT/RX_GEAR/TX_GEAR/14 :
//							0;

wire [6:0] tx0_lvds_clk_s;
wire [6:0] tx1_lvds_clk_s;
reg [6:0] tx0_lane0_sd, tx0_lane1_sd, tx0_lane2_sd, tx0_lane3_sd;
reg [6:0] tx1_lane0_sd, tx1_lane1_sd, tx1_lane2_sd, tx1_lane3_sd;

wire tx0_des_clk_1;
wire tx0_des_clk_2;
wire tx0_des_clk_3;
wire tx1_des_clk_1;
wire tx1_des_clk_2;
wire tx1_des_clk_3;

//assign #(CLK_SHIFT_UNIT*4) tx0_des_clk = tx0_lvds_clk;
//assign #(CLK_SHIFT_UNIT*4) tx1_des_clk = tx1_lvds_clk;

assign #(CLK_SHIFT_UNIT) tx0_des_clk_1 = tx0_lvds_clk  ;
assign #(CLK_SHIFT_UNIT) tx0_des_clk_2 = tx0_des_clk_1 ;
assign #(CLK_SHIFT_UNIT) tx0_des_clk_3 = tx0_des_clk_2 ;
assign #(CLK_SHIFT_UNIT) tx0_des_clk   = tx0_des_clk_3 ;

assign #(CLK_SHIFT_UNIT) tx1_des_clk_1 = tx1_lvds_clk  ;
assign #(CLK_SHIFT_UNIT) tx1_des_clk_2 = tx1_des_clk_1 ;
assign #(CLK_SHIFT_UNIT) tx1_des_clk_3 = tx1_des_clk_2 ;
assign #(CLK_SHIFT_UNIT) tx1_des_clk   = tx1_des_clk_3 ;


assign tx0_des_de = tx0_lane2_sd[0];
assign tx0_des_vs = tx0_lane2_sd[1];
assign tx0_des_hs = tx0_lane2_sd[2];
assign tx0_des_r = {tx0_lane3_sd[5], tx0_lane3_sd[6], tx0_lane0_sd[1], tx0_lane0_sd[2], tx0_lane0_sd[3], tx0_lane0_sd[4], tx0_lane0_sd[5], tx0_lane0_sd[6]};  
assign tx0_des_g = {tx0_lane3_sd[3], tx0_lane3_sd[4], tx0_lane1_sd[2], tx0_lane1_sd[3], tx0_lane1_sd[4], tx0_lane1_sd[5], tx0_lane1_sd[6], tx0_lane0_sd[0]};  
assign tx0_des_b = {tx0_lane3_sd[1], tx0_lane3_sd[2], tx0_lane2_sd[3], tx0_lane2_sd[4], tx0_lane2_sd[5], tx0_lane2_sd[6], tx0_lane1_sd[0], tx0_lane1_sd[1]};  
reg tx0_prev_vs, tx0_prev_hs;

assign tx1_des_de = tx0_lane2_sd[0];	// FIX: shared de/vs/hs come from CH0 (per fpdlink_tx IP monitor); CH1 d2 lane carries color, not control
assign tx1_des_vs = tx0_lane2_sd[1];	// FIX: shared control from CH0
assign tx1_des_hs = tx0_lane2_sd[2];	// FIX: shared control from CH0
assign tx1_des_r = {tx1_lane3_sd[5], tx1_lane3_sd[6], tx1_lane0_sd[1], tx1_lane0_sd[2], tx1_lane0_sd[3], tx1_lane0_sd[4], tx1_lane0_sd[5], tx1_lane0_sd[6]};  
assign tx1_des_g = {tx1_lane3_sd[3], tx1_lane3_sd[4], tx1_lane1_sd[2], tx1_lane1_sd[3], tx1_lane1_sd[4], tx1_lane1_sd[5], tx1_lane1_sd[6], tx1_lane0_sd[0]};  
assign tx1_des_b = {tx1_lane3_sd[1], tx1_lane3_sd[2], tx1_lane2_sd[3], tx1_lane2_sd[4], tx1_lane2_sd[5], tx1_lane2_sd[6], tx1_lane1_sd[0], tx1_lane1_sd[1]};  
reg tx1_prev_vs, tx1_prev_hs;

wire tx0_lvds_clk_s_1;
wire tx0_lvds_clk_s_2;
wire tx0_lvds_clk_s_3;
wire tx0_lvds_clk_s_4;
wire [6:0] tx0_lvds_clk_s_5;

wire tx1_lvds_clk_s_1;
wire tx1_lvds_clk_s_2;
wire tx1_lvds_clk_s_3;
wire tx1_lvds_clk_s_4;
wire [6:0] tx1_lvds_clk_s_5;

assign tx0_des_vsync = tx0_des_vs;

genvar i;
generate
	//assign  #(CLK_SHIFT_UNIT*5) tx0_lvds_clk_s[0] = tx0_lvds_clk; 
	//assign  #(CLK_SHIFT_UNIT*5) tx1_lvds_clk_s[0] = tx1_lvds_clk; 

	assign  #(CLK_SHIFT_UNIT) tx0_lvds_clk_s_1  = tx0_lvds_clk; 
	assign  #(CLK_SHIFT_UNIT) tx0_lvds_clk_s_2  = tx0_lvds_clk_s_1; 
	assign  #(CLK_SHIFT_UNIT) tx0_lvds_clk_s_3  = tx0_lvds_clk_s_2; 
	assign  #(CLK_SHIFT_UNIT) tx0_lvds_clk_s_4  = tx0_lvds_clk_s_3; 
	assign  #(CLK_SHIFT_UNIT) tx0_lvds_clk_s[0] = tx0_lvds_clk_s_4; 
	
	assign  #(CLK_SHIFT_UNIT) tx1_lvds_clk_s_1  = tx1_lvds_clk; 
	assign  #(CLK_SHIFT_UNIT) tx1_lvds_clk_s_2  = tx1_lvds_clk_s_1; 
	assign  #(CLK_SHIFT_UNIT) tx1_lvds_clk_s_3  = tx1_lvds_clk_s_2; 
	assign  #(CLK_SHIFT_UNIT) tx1_lvds_clk_s_4  = tx1_lvds_clk_s_3; 
	assign  #(CLK_SHIFT_UNIT) tx1_lvds_clk_s[0] = tx1_lvds_clk_s_4; 

	for (i=1;i<7;i=i+1) begin
		//assign  #(CLK_SHIFT_UNIT*2) tx0_lvds_clk_s[i] = tx0_lvds_clk_s[i-1];
		//assign  #(CLK_SHIFT_UNIT*2) tx1_lvds_clk_s[i] = tx1_lvds_clk_s[i-1];

	        assign  #(CLK_SHIFT_UNIT) tx0_lvds_clk_s_5[i] = tx0_lvds_clk_s[i-1];
	        assign  #(CLK_SHIFT_UNIT) tx0_lvds_clk_s[i] = tx0_lvds_clk_s_5[i];

	        assign  #(CLK_SHIFT_UNIT) tx1_lvds_clk_s_5[i] = tx1_lvds_clk_s[i-1];
	        assign  #(CLK_SHIFT_UNIT) tx1_lvds_clk_s[i] = tx1_lvds_clk_s_5[i];
	end
endgenerate

generate
	for (i=0;i<7;i=i+1) begin
		always @(posedge tx0_lvds_clk_s[i] or negedge reset_n) begin
			if (~reset_n) begin
				tx0_lane0_sd[i] <= (sync_polarity == "POSITIVE") ? 0 : 1;
				tx0_lane1_sd[i] <= (sync_polarity == "POSITIVE") ? 0 : 1;
				tx0_lane2_sd[i] <= (sync_polarity == "POSITIVE") ? 0 : 1;
				tx0_lane3_sd[i] <= (sync_polarity == "POSITIVE") ? 0 : 1;
			end
			else begin
				tx0_lane0_sd[i] <= tx0_d0_p;
				tx0_lane1_sd[i] <= tx0_d1_p;
				tx0_lane2_sd[i] <= tx0_d2_p;
				tx0_lane3_sd[i] <= tx0_d3_p;
			end
		end
		always @(posedge tx1_lvds_clk_s[i] or negedge reset_n) begin
			if (~reset_n) begin
				tx1_lane0_sd[i] <= (sync_polarity == "POSITIVE") ? 0 : 1;
				tx1_lane1_sd[i] <= (sync_polarity == "POSITIVE") ? 0 : 1;
				tx1_lane2_sd[i] <= (sync_polarity == "POSITIVE") ? 0 : 1;
				tx1_lane3_sd[i] <= (sync_polarity == "POSITIVE") ? 0 : 1;
			end
			else begin
				tx1_lane0_sd[i] <= tx1_d0_p;
				tx1_lane1_sd[i] <= tx1_d1_p;
				tx1_lane2_sd[i] <= tx1_d2_p;
				tx1_lane3_sd[i] <= tx1_d3_p;
			end
		end
	end
endgenerate


always @(posedge tx0_lvds_clk_s[1] or negedge reset_n) begin
	if (~reset_n) begin
		tx0_prev_vs <= (sync_polarity == "POSITIVE") ? 0 : 1;
	end
	else begin
		tx0_prev_vs <= tx0_des_vs;
	end
end

always @(posedge tx0_lvds_clk_s[2] or negedge reset_n) begin
	if (~reset_n) begin
		tx0_prev_hs <= (sync_polarity == "POSITIVE") ? 0 : 1;
	end
	else begin
		tx0_prev_hs <= tx0_des_hs;
	end
end

always @(posedge tx1_lvds_clk_s[1] or negedge reset_n) begin
	if (~reset_n) begin
		tx1_prev_vs <= (sync_polarity == "POSITIVE") ? 0 : 1;
	end
	else begin
		tx1_prev_vs <= tx1_des_vs;
	end
end

always @(posedge tx1_lvds_clk_s[2] or negedge reset_n) begin
	if (~reset_n) begin
		tx1_prev_hs <= (sync_polarity == "POSITIVE") ? 0 : 1;
	end
	else begin
		tx1_prev_hs <= tx1_des_hs;
	end
end


endmodule
