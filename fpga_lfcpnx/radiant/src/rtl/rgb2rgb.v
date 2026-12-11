//   ==================================================================
//   >>>>>>>>>>>>>>>>>>>>>>> COPYRIGHT NOTICE <<<<<<<<<<<<<<<<<<<<<<<<<
//   ------------------------------------------------------------------
//   Copyright (c) 2014 by Lattice Semiconductor Corporation
//   ALL RIGHTS RESERVED 
//   ------------------------------------------------------------------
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
//   --------------------------------------------------------------------
//
//                  Lattice SG Pte. Ltd.
//                  101 Thomson Road, United Square #07-02 
//                  Singapore 307591
//
//
//                  TEL: 1-800-Lattice (USA and Canada)
//                       +65-6631-2000 (Singapore)
//                       +1-503-268-8001 (other locations)
//
//                  web: http://www.latticesemi.com/
//                  email: techsupport@latticesemi.com
//
//   --------------------------------------------------------------------

`timescale 1 ns / 1 ps

module rgb2rgb #(
	parameter RX_PD_BUS_WIDTH = 24,	// equivalent to RGB888
	parameter LB_DEPTH = 2048,
	parameter NUM_TX_CH = 1,		// 2 pixels per cycle in case of NUM_TX_CH 2
	parameter TX_GEAR = 14,			// 2 pixels per cycle in case of TX_GEAR 14
	parameter TX_PD_BUS_WIDTH = 24	// equivalent to RGB888 or 666
)(
	input			reset_pixel_n_i,
	input			clk_pixel_i,
	input [7:0]		sr_delay_i,	
	input [5:0]		top_trim_i,
	input [11:0]	v_tx_line_i,
	input [5:0]		left_trim_i,
	input [11:0]	h_tx_pel_i,
	input [5:0]		vfp_i,
	input [5:0]		vs_length_i,
	input [7:0]		hfp_i,
	input [7:0]		hs_length_i,
	input			fv_i,
	input			lv_i,
	input [RX_PD_BUS_WIDTH*TX_GEAR*NUM_TX_CH/7-1:0]	pd_i,
	output 			vsync_o,
	output 			hsync_o,
	output 			de_o,
	output [TX_PD_BUS_WIDTH-1:0]	pd0_o,
	output [TX_PD_BUS_WIDTH-1:0]	pd1_o	// TX GEAR 14 or NUMTX_CH 2 only
);

localparam FIFO_WIDTH = RX_PD_BUS_WIDTH*TX_GEAR*NUM_TX_CH/7;
localparam H_DEPTH = $clog2(LB_DEPTH*7/TX_GEAR/NUM_TX_CH);
localparam FIFO_DEPTH = LB_DEPTH*7/TX_GEAR/NUM_TX_CH;
localparam TX_PIX_WIDTH = TX_PD_BUS_WIDTH/3;

wire						sr_rd_rdy;
reg							r_sr_we, r_sr_re;
reg [7:0]					r_sr_cnt;
reg							r_fv_dly, r_lv_dly;	// active high
reg							r_lv;
reg							r_process_rdy, r_hcnt_rdy;
reg							r_vb_period;
reg [H_DEPTH+1:0]			r_h_cnt;
reg							r_hb_cnt_full_rdy;
reg [H_DEPTH:0]				r_hb_cnt_full;
reg [H_DEPTH+1:0]			r_lv_cnt_full;
reg							r_1st_line, r_1st_pixel;
reg							r_edge_top_rdy, r_edge_top;
reg [RX_PD_BUS_WIDTH-1:0]	r_pd0, r_pd1;
reg [TX_PD_BUS_WIDTH-1:0]	r_pd1_d;
reg [FIFO_WIDTH-1:0]		r_pd_dly;
reg							r_de_p, r_de, r_de_p_d;
reg							r_hsync, r_vsync;
reg [7:0]					r_vb_cnt;
reg							r_pel_hloc, r_pel_vloc;
reg							r_vsout_rdy, r_vout_rdy;
reg [13:0]					r_h_pel_cnt;
reg [12:0]					r_v_line_cnt;
reg							r_valid_line;
reg							r_v_end;

wire [FIFO_WIDTH-1:0]	pd_dly;

assign vsync_o = r_vsync;
assign hsync_o = r_hsync;
assign de_o = r_vout_rdy ? r_de : 0;
assign pd0_o = r_de ? (((TX_GEAR == 14) | (NUM_TX_CH == 2)) & left_trim_i[0]) ? r_pd1_d : r_pd0 : 0;


wire fv_dly, lv_dly;

wire [5:0] left_trim;
wire [11:0] h_tx_pel;

generate
	if ((TX_GEAR == 14) | (NUM_TX_CH == 2)) begin
		assign pd1_o =  r_de ? (left_trim_i[0]) ? r_pd0 : r_pd1 : 0;
		assign left_trim = (left_trim_i >> 1) + left_trim_i[0];	// need an additional shift in case of odd pixel trim with TX_GEAR_14
		assign h_tx_pel = h_tx_pel_i >> 1;	// h_tx_pel_i must be even number for TX_GEAR 14
	end
	else begin
		assign pd1_o = 0;	// TX_GEAR 7
		assign left_trim = left_trim_i;
		assign h_tx_pel = h_tx_pel_i;
	end
endgenerate

wire	w_lv_bgn_org = ~r_lv & lv_i;
wire	w_fv_bgn = ~r_fv_dly & fv_dly;
wire	w_fv_end = r_fv_dly & (~fv_dly);
wire	w_lv_bgn = ~r_lv_dly & lv_dly;
wire	w_lv_end = r_lv_dly & (~lv_dly);

///// FIFO for Shift Register /////
pmi_fifo_dc #(
	.pmi_data_width_w		(FIFO_WIDTH+2),
	.pmi_data_width_r		(FIFO_WIDTH+2),
	.pmi_data_depth_w		(16),
	.pmi_data_depth_r		(16),
	.pmi_almost_full_flag	(10),
	.pmi_almost_empty_flag	(1),
	.pmi_regmode			("noreg"),
	.pmi_resetmode			("async"),
	.pmi_family				("LIFCL"),
	.pmi_implementation		("EBR")
) sr_buf (
	.WrClock		(clk_pixel_i),
	.RdClock		(clk_pixel_i),
	.Data			({fv_i, lv_i, pd_i}),
	.WrEn			(r_sr_we),
	.RdEn			(r_sr_re),
	.Reset			(~reset_pixel_n_i), // active high reset
	.RPReset		(~reset_pixel_n_i),
	.Q				({fv_dly, lv_dly, pd_dly}),
	.Empty			(sr_empty),
	.Full			(sr_full),
	.AlmostEmpty	(),
	.AlmostFull		(sr_rd_rdy)
);


///// Shift Register Control /////
always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_sr_we <= 0;
	end
	else begin
		r_sr_we <= 1;
	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_sr_cnt <= 8'd2;
	end
	else if (r_sr_we ^ r_sr_re) begin
		r_sr_cnt <= r_sr_cnt + 1;
	end
	else begin
		r_sr_cnt <= 8'd2;
	end
end


always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_sr_re <= 0;
	end
	else if (r_sr_cnt == sr_delay_i) begin
		r_sr_re <= r_sr_we;
	end
//	else begin
//		r_sr_re <= r_sr_re;
//	end
end


always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_fv_dly <= 0;
		r_lv_dly <= 0;
		r_lv <= 0;
	end
	else begin
		r_fv_dly <= fv_dly;
		r_lv_dly <= lv_dly;
		r_lv <= lv_i;
	end
end

///// Frame Proces Control /////
always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_process_rdy <= 0;
	end
	else if (w_fv_bgn) begin
		r_process_rdy <= 1;
	end
//	else begin
//		r_process_rdy <= r_process_rdy;
//	end
end

///// Edge Control /////
always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_edge_top_rdy <= 0;
	end
	else if (w_fv_bgn) begin
		r_edge_top_rdy <= 1;
	end
	else if (w_lv_end) begin
		r_edge_top_rdy <= 0;
	end
//	else begin
//		r_edge_top_rdy <= r_edge_top_rdy;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_edge_top <= 0;
	end
	else if (r_edge_top_rdy & w_lv_end) begin
		r_edge_top <= 1;
	end
	else if (w_lv_end) begin
		r_edge_top <= 0;
	end
//	else begin
//		r_edge_top <= r_edge_top;
//	end
end

///// Horizontal Control /////
always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_hcnt_rdy <= 0;
	end
	else if (fv_dly & w_lv_end) begin
		r_hcnt_rdy <= 1;
	end
//	else begin
//		r_hcnt_rdy <= r_hcnt_rdy;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_h_cnt <= 0;
	end
	else if (w_lv_end) begin
		r_h_cnt <= 0;
	end
	else if (r_vb_period & (r_h_cnt == r_lv_cnt_full)) begin
		r_h_cnt <= 0;
	end
	else if (r_hcnt_rdy) begin
		r_h_cnt <= r_h_cnt + 1;
	end
//	else begin
//		r_h_cnt <= r_h_cnt;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_hb_cnt_full <= 0;
		r_hb_cnt_full_rdy <= 0;
	end
	else if (r_edge_top & w_lv_bgn) begin
		r_hb_cnt_full <= r_h_cnt;
		r_hb_cnt_full_rdy <= 1;
	end
//	else begin
//		r_hb_cnt_full <= r_hb_cnt_full;
//		r_hb_cnt_full_rdy <= r_hb_cnt_full_rdy;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_lv_cnt_full <= 0;
	end
	else if (r_edge_top & w_lv_end) begin
		r_lv_cnt_full <= r_h_cnt;
	end
//	else begin
//		r_lv_cnt_full <= r_lv_cnt_full;
//	end
end

///// Vertical Control /////
always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_v_end <= 0;
	end
	else if (~r_v_end & r_hb_cnt_full_rdy & (r_h_cnt == {1'b0, r_hb_cnt_full}) & (~lv_i)) begin	// no more new line
		r_v_end <= 1;
	end
	else if (lv_i) begin
		r_v_end <= 0;
	end
//	else begin
//		r_v_end <= r_v_end;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_vb_period <= 0;
	end
	else if (~r_v_end & r_hb_cnt_full_rdy & (r_h_cnt == {1'b0, r_hb_cnt_full}) & (~lv_i)) begin	// no more new line
		r_vb_period <= 1;
	end
	else if (lv_dly) begin
		r_vb_period <= 0;
	end
//	else begin
//		r_vb_period <= r_vb_period;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_pd_dly <= 0;
	end
	else begin
		r_pd_dly <= pd_dly;
	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_pd0 <= 0;
	end
	else begin
		r_pd0 <= r_pd_dly[RX_PD_BUS_WIDTH-1:0];
	end
end

generate
	if ((TX_GEAR == 14) | (NUM_TX_CH == 2)) begin
		always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
			if (~reset_pixel_n_i) begin
				r_pd1 <= 0;
				r_pd1_d <= 0;
			end
			else begin
				r_pd1 <= r_pd_dly[RX_PD_BUS_WIDTH*2-1:RX_PD_BUS_WIDTH];
				r_pd1_d <= r_pd1;
			end
		end
	end
endgenerate


always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_v_line_cnt <= 0;
	end
	else if (r_edge_top_rdy) begin
		r_v_line_cnt <= 0;
	end
	else if (w_lv_bgn) begin
		r_v_line_cnt <= r_v_line_cnt + 1;
	end
//	else begin
//		r_v_line_cnt <= r_v_line_cnt;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_valid_line <= 0;
	end
	else if (r_v_line_cnt == (top_trim_i + v_tx_line_i)) begin
		r_valid_line <= 0;
	end
	else if (r_v_line_cnt == {6'd0, top_trim_i}) begin
		r_valid_line <= 1;
	end
//	else begin
//		r_valid_line <= r_valid_line;
//	end
end


always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_de_p <= 0;
		r_de_p_d <= 0;
	end
	else begin
		r_de_p <= r_process_rdy & lv_dly;
		r_de_p_d <= r_de_p;
	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_h_pel_cnt <= 0;
	end
	else if (~r_de_p) begin
		r_h_pel_cnt <= 0;
	end
	else begin
		r_h_pel_cnt <= r_h_pel_cnt + 1;
	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_de <= 0;
	end
	else if (r_h_pel_cnt == (left_trim + h_tx_pel)) begin
		r_de <= 0;
	end
	else if (r_valid_line & (r_h_pel_cnt == {6'd0, left_trim})) begin
		r_de <= r_de_p;
	end
//	else begin
//		r_de <= r_de;
//	end
end


always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_hsync <= 0;
	end
	else if ((r_h_cnt == hfp_i) & (~lv_i)) begin
		r_hsync <= 1;
	end
	else if (r_h_cnt == (hfp_i + hs_length_i)) begin
		r_hsync <= 0;
	end
//	else begin
//		r_hsync <= r_hsync;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_vb_cnt <= 0;
	end
	else if (r_de_p) begin
		r_vb_cnt <= 0;
	end
	else if (r_h_cnt == hfp_i) begin
		r_vb_cnt <=r_vb_cnt + 1;
	end
//	else begin
//		r_vb_cnt <=r_vb_cnt;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_vsout_rdy <= 0;
	end
	else if (r_v_end) begin
		r_vsout_rdy <= 1;
	end
//	else begin
//		r_vsout_rdy <= r_vsout_rdy;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_vsync <= 0;
	end
	else if (r_h_cnt == hfp_i) begin
		if (r_vb_cnt == vfp_i) begin
			r_vsync <= 1;
		end
		else if (r_vb_cnt == (vfp_i + vs_length_i)) begin
			r_vsync <= 0;
		end
	end
//	else begin
//		r_vsync <= r_vsync;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_vout_rdy <= 0;
	end
	else if (r_vsout_rdy & r_vsync) begin
		r_vout_rdy <= 1;
	end
//	else begin
//		r_vout_rdy <= r_vout_rdy;
//	end
end


endmodule
