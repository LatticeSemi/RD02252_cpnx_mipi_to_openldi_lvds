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

`timescale 1 ps / 1 ps

module raw2rgb #(
	parameter RX_PD_BUS_WIDTH = 8,	// equivalent to RAW8, 10, or 12
	parameter LB_DEPTH = 2048,
	parameter NUM_TX_CH = 1,		// 2 pixels per cycle in case of NUM_TX_CH 2
	parameter TX_GEAR = 14,			// 2 pixels per cycle in case of TX_GEAR 14
	parameter V_TX_LINE = 1080,
	parameter TX_PD_BUS_WIDTH = 24	// equivalent to RGB888 or 666
)(
	input			reset_pixel_n_i,
	input			clk_pixel_i,
	input [1:0] 	bayer_pattern_i,	// 00:RG..., 01:GR..., 10:GB..., 11:BG...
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
	output [TX_PD_BUS_WIDTH-1:0]	pd1_o	// TX GEAR 14 or NUM_TX_CH 2 only
);

localparam FIFO_WIDTH = RX_PD_BUS_WIDTH*TX_GEAR*NUM_TX_CH/7;
localparam H_DEPTH = $clog2(LB_DEPTH*7/TX_GEAR/NUM_TX_CH);	// ceiling of log2, OK?????
localparam FIFO_DEPTH = LB_DEPTH*7/TX_GEAR/NUM_TX_CH;
localparam SUM2_BUS_WIDTH = RX_PD_BUS_WIDTH+2;
localparam SUM4_BUS_WIDTH = RX_PD_BUS_WIDTH+3;
localparam TX_PIX_WIDTH = TX_PD_BUS_WIDTH/3;

reg							r_fv_dly, r_lv_dly;	// active high
reg							r_lv;
reg							r_process_rdy, r_hcnt_rdy;
reg							r_vb_period;
reg [H_DEPTH:0]				r_h_cnt;
reg							r_hb_cnt_full_rdy;
//reg [H_DEPTH-2:0]			r_hb_cnt_full;
reg [H_DEPTH-1:0]			r_hb_cnt_full;
reg [H_DEPTH:0]				r_lv_cnt_full;
reg							r_ext_line_done, r_extra_lv, r_extra_lv_d;
reg							r_1st_line, r_1st_pixel;
reg							r_edge_top, r_edge_bottom, r_edge_left, r_edge_right;
reg [RX_PD_BUS_WIDTH-1:0]	r_pd0_cr, r_pd0_tr;
reg [RX_PD_BUS_WIDTH-1:0]	r_pd0_br, r_pd0_bl, r_pd0_bc, r_pd0_c, r_pd0_cl, r_pd0_tc, r_pd0_tl;
reg [TX_PD_BUS_WIDTH/3-1:0]	r_pd0_r, r_pd0_g, r_pd0_b;
reg [TX_PD_BUS_WIDTH/3-1:0]	r_pd1_r_d, r_pd1_g_d, r_pd1_b_d;
reg [RX_PD_BUS_WIDTH-1:0]	r_pd1_cr, r_pd1_tr;
reg [RX_PD_BUS_WIDTH-1:0]	r_pd1_br, r_pd1_bl, r_pd1_bc, r_pd1_c, r_pd1_cl, r_pd1_tc, r_pd1_tl;
reg [TX_PD_BUS_WIDTH/3-1:0]	r_pd1_r, r_pd1_g, r_pd1_b;
reg [FIFO_WIDTH-1:0]		r_pd01_b, r_pd01_c, r_pd01_t;
reg							r_de_p, r_de, r_de_p_d;
reg							r_hsync, r_vsync;
reg [7:0]					r_vb_cnt;
reg							r_vsout_rdy, r_vout_rdy;
reg [11:0]					r_h_pel_cnt;
reg [11:0]					r_v_line_cnt;
reg							r_valid_line;

wire [FIFO_WIDTH-1:0]	lb0_wd, lb1_wd, lb0_rd, lb1_rd;
reg [FIFO_WIDTH-1:0] r_lb0_rd, r_lb1_rd;

reg r_fv_gen_rdy;
reg [H_DEPTH:0]	r_fv_dly_cnt;
reg [H_DEPTH:0]	r_fv_dly_full;
reg	r_fv_out;


assign vsync_o = r_vsync;
assign hsync_o = r_hsync;
assign de_o = r_vout_rdy ? r_de : 0;
assign pd0_o = r_de ? (((TX_GEAR == 14) | (NUM_TX_CH == 2)) & left_trim_i[0]) ? 
						{r_pd1_r_d, r_pd1_g_d, r_pd1_b_d} : {r_pd0_r, r_pd0_g, r_pd0_b} : 0;


wire fv_dly, lv_dly;
wire [FIFO_WIDTH-1:0] pd_dly;
reg [FIFO_WIDTH-1:0] r_pd_dly, r_pd_dly_d;

wire [5:0] left_trim;
wire [11:0] h_tx_pel;

generate
	if ((TX_GEAR == 14) | (NUM_TX_CH == 2)) begin
		assign lb0_wd = r_pd_dly;
		assign lb1_wd = lb0_rd;
		assign pd1_o =  r_de ? (left_trim_i[0]) ? {r_pd0_r, r_pd0_g, r_pd0_b} : {r_pd1_r, r_pd1_g, r_pd1_b} : 0;
		assign left_trim = (left_trim_i >> 1) + left_trim_i[0];	// need an additional shift in case of odd pixel trim with TX_GEAR_14
		assign h_tx_pel = h_tx_pel_i >> 1;	// h_tx_pel_i must be even number for TX_GEAR 14 or NUM_TX_CH = 2
	end
	else begin
		always @(*) begin
			r_pd0_cr <= r_lb0_rd[RX_PD_BUS_WIDTH-1:0];	// TX_GEAR_7
			r_pd0_tr <= r_lb1_rd[RX_PD_BUS_WIDTH-1:0];	// TX_GEAR_7
		end
		assign lb0_wd = r_pd_dly;
		assign lb1_wd = lb0_rd;
		assign pd1_o = 0;	// TX_GEAR 7
		assign left_trim = left_trim_i;
		assign h_tx_pel = h_tx_pel_i;
	end
endgenerate

wire	w_lv_bgn_org = ~r_lv & lv_i;
wire	w_fv_bgn = ~r_fv_dly & fv_dly;
wire	w_fv_end = r_fv_dly & (~fv_dly);
wire	w_extra_lv_end = ~r_extra_lv & r_extra_lv_d;


reg	fv_d1, lv_d1;
reg [RX_PD_BUS_WIDTH*TX_GEAR*NUM_TX_CH/7-1:0]	pd_d1;
wire [RX_PD_BUS_WIDTH*TX_GEAR*NUM_TX_CH/7-1:0]	pd_i_delay;

assign fv_dly = fv_d1;
assign lv_dly = lv_d1;
assign pd_dly = pd_d1;

reg r_lv_bgn, r_lv_end;
reg r_extra_lv_bgn, r_extra_lv_end;

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_lv_bgn <= 0;
		r_lv_end <= 0;
		r_extra_lv_bgn <= 0;
		r_extra_lv_end <= 0;
	end
	else begin
		r_lv_bgn <= ~r_lv_dly & lv_dly;
		r_lv_end <= r_lv_dly & (~lv_dly);
		r_extra_lv_bgn <= r_extra_lv & (~r_extra_lv_d);
		r_extra_lv_end <= ~r_extra_lv & r_extra_lv_d;
	end
end

assign #5 pd_i_delay = pd_i;	// added to avoid Modelsim simulation issue!!!

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		fv_d1 <= 0;
		lv_d1 <= 0;
		pd_d1 <= 0;
	end
	else begin
		fv_d1 <= fv_i;
		lv_d1 <= lv_i;
//		pd_d1 <= #1 pd_i;
//		pd_d1 <= pd_i;
		pd_d1 <= pd_i_delay;
	end
end


///// line buffer for center /////
//pmi_fifo_dc #(
//	.pmi_data_width_w		(FIFO_WIDTH),
//	.pmi_data_width_r		(FIFO_WIDTH),
//	.pmi_data_depth_w		(FIFO_DEPTH),
//	.pmi_data_depth_r		(FIFO_DEPTH),
//	.pmi_almost_full_flag	(FIFO_DEPTH-10),
//	.pmi_almost_empty_flag	(1),
//	.pmi_regmode			("noreg"),
//	.pmi_resetmode			("async"),
//	.pmi_family				("LIFCL"),
//	.pmi_implementation		("EBR")
//) line_buf0 (
//	.WrClock		(clk_pixel_i),
//	.RdClock		(clk_pixel_i),
//	.Data			(lb0_wd),
//	.WrEn			(r_lv_dly),
//	.RdEn			(((~r_1st_line & lv_dly) | r_extra_lv) & (~r_process_rdy)),
//	.Reset			(w_fv_bgn), // high reset assertion
//	.RPReset		(w_fv_bgn),
//	.Q				(lb0_rd),
//	.Empty			(lb0_empty),
//	.Full			(lb0_full),
//	.AlmostEmpty	(),
//	.AlmostFull		()
//);
//
/////// line buffer for top /////
//pmi_fifo_dc #(
//	.pmi_data_width_w		(FIFO_WIDTH),
//	.pmi_data_width_r		(FIFO_WIDTH),
//	.pmi_data_depth_w		(FIFO_DEPTH),
//	.pmi_data_depth_r		(FIFO_DEPTH),
//	.pmi_almost_full_flag	(FIFO_DEPTH-10),
//	.pmi_almost_empty_flag	(1),
//	.pmi_regmode			("noreg"),
//	.pmi_resetmode			("async"),
//	.pmi_family				("LIFCL"),
//	.pmi_implementation		("EBR")
//) line_buf1 (
//	.WrClock		(clk_pixel_i),
//	.RdClock		(clk_pixel_i),
//	.Data			(lb1_wd),
//	.WrEn			((~r_1st_line & r_lv_dly) & (~r_process_rdy)),
//	.RdEn			((~(r_1st_line | r_edge_top) & lv_dly) | r_extra_lv),
//	.Reset			(w_fv_bgn), // high reset assertion
//	.RPReset		(w_fv_bgn),
//	.Q				(lb1_rd),
//	.Empty			(lb1_empty),
//	.Full			(lb1_full),
//	.AlmostEmpty	(),
//	.AlmostFull		()
//);

///// line buffer for center /////
pmi_fifo #(
	.pmi_data_width			(FIFO_WIDTH),
	.pmi_data_depth			(FIFO_DEPTH),
	.pmi_full_flag			(FIFO_DEPTH),
	.pmi_empty_flag			(0),
	.pmi_almost_full_flag	(FIFO_DEPTH-10),
	.pmi_almost_empty_flag	(1),
	.pmi_regmode			("noreg"),
	.pmi_family				("LIFCL"),
	.module_type			("pmi_fifo"),
	.pmi_implementation		("EBR")
) line_buf0 (
	.Clock			(clk_pixel_i),
	.Data			(lb0_wd),
	.WrEn			(r_lv_dly),
	.RdEn			(((~r_1st_line & lv_dly) | r_extra_lv) & (~r_process_rdy)),
	.Reset			(w_fv_bgn), // high reset assertion
	.Q				(lb0_rd),
	.Empty			(lb0_empty),
	.Full			(lb0_full),
	.AlmostEmpty	(),
	.AlmostFull		()
);

///// line buffer for top /////
pmi_fifo #(
	.pmi_data_width			(FIFO_WIDTH),
	.pmi_data_depth			(FIFO_DEPTH),
	.pmi_full_flag			(FIFO_DEPTH),
	.pmi_empty_flag			(0),
	.pmi_almost_full_flag	(FIFO_DEPTH-10),
	.pmi_almost_empty_flag	(1),
	.pmi_regmode			("noreg"),
	.pmi_family				("LIFCL"),
	.module_type			("pmi_fifo"),
	.pmi_implementation		("EBR")
) line_buf1 (
	.Clock			(clk_pixel_i),
	.Data			(lb1_wd),
	.WrEn			((~r_1st_line & r_lv_dly) & (~r_process_rdy)),
	.RdEn			((~(r_1st_line | r_edge_top) & lv_dly) | r_extra_lv),
	.Reset			(w_fv_bgn), // high reset assertion
	.Q				(lb1_rd),
	.Empty			(lb1_empty),
	.Full			(lb1_full),
	.AlmostEmpty	(),
	.AlmostFull		()
);

///// Better to put external FF rather than using reg mode of FIFO /////
always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_lb0_rd <= 0;
		r_lb1_rd <= 0;
	end
	else begin
		r_lb0_rd <= lb0_rd;
		r_lb1_rd <= lb1_rd;
	end
end
////////////////////////////////////////////////////////////////////////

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
	else if (r_lv_bgn) begin
		r_process_rdy <= 0;
	end
//	else begin
//		r_process_rdy <= r_process_rdy;
//	end
end

///// Edge Condition Detection /////
always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_1st_line <= 0;
	end
	else if (r_lv_bgn) begin
		r_1st_line <= r_process_rdy;
	end
	else if (w_lv_bgn_org) begin
		r_1st_line <= 0;
	end
//	else begin
//		r_1st_line <= r_1st_line;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_edge_top <= 0;
	end
	else if (w_fv_bgn) begin
		r_edge_top <= 1;
	end
	else if (~r_de_p & r_de_p_d) begin
		r_edge_top <= 0;
	end
//	else begin
//		r_edge_top <= r_edge_top;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_1st_pixel <= 0;
		r_edge_left <= 0;
	end
	else begin
		r_1st_pixel <= (r_lv_bgn | r_extra_lv_bgn);
		r_edge_left <= r_1st_pixel;
	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_edge_right <= 0;
	end
	else begin
		r_edge_right <= r_lv_end | r_extra_lv_end;	// need to add for the extra line
	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_edge_bottom <= 0;
	end
	else if (r_extra_lv_bgn) begin
		r_edge_bottom <= 1;
	end
	else if (~r_de_p & r_de_p_d) begin
		r_edge_bottom <= 0;
	end
//	else begin
//		r_edge_bottom <= r_edge_bottom;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_hcnt_rdy <= 0;
	end
	else if (fv_dly & r_lv_end) begin
		r_hcnt_rdy <= 1;
	end
//	else begin
//		r_hcnt_rdy <= r_hcnt_rdy;
//	end
end

reg r_hcnt_rdy_d;

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_hcnt_rdy_d <= 0;
	end
	else begin
		r_hcnt_rdy_d <= r_hcnt_rdy;
	end
end

///// extra lv generateion after checking the H blanking period /////
always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_h_cnt <= 0;
	end
	else if (r_edge_right) begin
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
	else if (~r_process_rdy & r_hcnt_rdy & r_edge_top & r_lv_bgn) begin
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
	else if (r_edge_top & r_lv_end) begin
		r_lv_cnt_full <= r_h_cnt;
	end
//	else begin
//		r_lv_cnt_full <= r_lv_cnt_full;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_ext_line_done <= 1;
	end
	else if (w_fv_bgn | r_extra_lv) begin
		r_ext_line_done <= 1;
	end
	else if (r_lv_bgn) begin
		r_ext_line_done <= 0;
	end
//	else begin
//		r_ext_line_done <= r_ext_line_done;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_extra_lv <= 0;
	end
	//else if (~r_ext_line_done & r_hb_cnt_full_rdy & (r_h_cnt == {1'b0, r_hb_cnt_full}) & (~lv_i)) begin	// no more new line
	else if (~r_ext_line_done & r_hb_cnt_full_rdy & (r_h_cnt == {1'b0, r_hb_cnt_full}) & (~lv_i) & (r_v_line_cnt == (V_TX_LINE-2))) begin	// no more new line
		r_extra_lv <= 1;
	end
	else if (r_h_cnt == r_lv_cnt_full) begin
		r_extra_lv <= 0;
	end
//	else begin
//		r_extra_lv <= r_extra_lv;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_extra_lv_d <= 0;
	end
	else begin
		r_extra_lv_d <= r_extra_lv;
	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_vb_period <= 0;
	end
	else if (r_extra_lv_end) begin
		r_vb_period <= 1;
	end
	else if (lv_dly) begin	// OK?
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

reg [SUM2_BUS_WIDTH-1:0]	w_pd0_sum2_lr, w_pd0_sum2_tb;
reg [SUM4_BUS_WIDTH-1:0]	w_pd0_sum4_hv, w_pd0_sum4_cr;
wire [RX_PD_BUS_WIDTH:0]	w_pd0_cc_ext;
wire [TX_PIX_WIDTH-1:0]		w_pd0_cc;
wire [SUM2_BUS_WIDTH-2:0]	w_pd0_s2_lr;
wire [SUM2_BUS_WIDTH-2:0]	w_pd0_s2_tb;
wire [SUM4_BUS_WIDTH-2:0]	w_pd0_s4_hv;
wire [SUM4_BUS_WIDTH-2:0]	w_pd0_s4_cr;

generate
	if ((TX_GEAR == 7) & (NUM_TX_CH == 1)) begin
///// 3 x 3 matrix data setting /////
		always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
			if (~reset_pixel_n_i) begin
				r_pd0_br <= 0;
				r_pd0_bl <= 0;
				r_pd0_bc <= 0;
				r_pd0_cl <= 0;
				r_pd0_c <= 0;
				r_pd0_tl <= 0;
				r_pd0_tc <= 0;
			end
			else begin
				r_pd0_br <= r_pd_dly[RX_PD_BUS_WIDTH-1:0];	// TX_GEAR_7
				r_pd0_bl <= r_pd0_bc;
				r_pd0_bc <= r_pd0_br;
				r_pd0_cl <= r_pd0_c;
				r_pd0_c <= r_pd0_cr;
				r_pd0_tl <= r_pd0_tc;
				r_pd0_tc <= r_pd0_tr;
			end
		end

		///// clipping when overflow happens, useful only for RAW10 & RAW12, redundant for RAW8 /////
		assign w_pd0_cc_ext = r_pd0_c + (6'd32 >> (14-RX_PD_BUS_WIDTH));
		assign w_pd0_cc = w_pd0_cc_ext[RX_PD_BUS_WIDTH] ? {TX_PIX_WIDTH{1'b1}} : w_pd0_cc_ext[RX_PD_BUS_WIDTH-1:RX_PD_BUS_WIDTH-TX_PIX_WIDTH];	// this coding style can be applied to RGB666
		assign w_pd0_s2_lr = w_pd0_sum2_lr[SUM2_BUS_WIDTH-1] ? {(SUM2_BUS_WIDTH-1){1'b1}} : w_pd0_sum2_lr[SUM2_BUS_WIDTH-2:0];
		assign w_pd0_s2_tb = w_pd0_sum2_tb[SUM2_BUS_WIDTH-1] ? {(SUM2_BUS_WIDTH-1){1'b1}} : w_pd0_sum2_tb[SUM2_BUS_WIDTH-2:0];
		assign w_pd0_s4_hv = w_pd0_sum4_hv[SUM4_BUS_WIDTH-1] ? {(SUM4_BUS_WIDTH-1){1'b1}} : w_pd0_sum4_hv[SUM4_BUS_WIDTH-2:0];
		assign w_pd0_s4_cr = w_pd0_sum4_cr[SUM4_BUS_WIDTH-1] ? {(SUM4_BUS_WIDTH-1){1'b1}} : w_pd0_sum4_cr[SUM4_BUS_WIDTH-2:0];

		///// sum2, sum4 variations for all edge conditions /////
		always @(*) begin
			case ({r_edge_top, r_edge_bottom, r_edge_left, r_edge_right})
				4'b1000 : begin	// top edge
					w_pd0_sum2_lr = r_pd0_cl + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum2_tb = r_pd0_bc + r_pd0_bc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum4_hv = r_pd0_bc + r_pd0_bc + r_pd0_cl + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-7);
					w_pd0_sum4_cr = r_pd0_bl + r_pd0_br + r_pd0_bl + r_pd0_br + 2**(RX_PD_BUS_WIDTH-7);
				end
				4'b1010 : begin	// top & left edge
					w_pd0_sum2_lr = r_pd0_cr + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum2_tb = r_pd0_bc + r_pd0_bc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum4_hv = r_pd0_bc + r_pd0_bc + r_pd0_cr + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-7);
					w_pd0_sum4_cr = r_pd0_br + r_pd0_br + r_pd0_br + r_pd0_br + 2**(RX_PD_BUS_WIDTH-7);
				end
				4'b1001 : begin	// top & right edge
					w_pd0_sum2_lr = r_pd0_cl + r_pd0_cl + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum2_tb = r_pd0_bc + r_pd0_bc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum4_hv = r_pd0_bc + r_pd0_bc + r_pd0_cl + r_pd0_cl + 2**(RX_PD_BUS_WIDTH-7);
					w_pd0_sum4_cr = r_pd0_bl + r_pd0_bl + r_pd0_bl + r_pd0_bl + 2**(RX_PD_BUS_WIDTH-7);
				end
				4'b0100 : begin // bottom edge
					w_pd0_sum2_lr = r_pd0_cl + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum2_tb = r_pd0_tc + r_pd0_tc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum4_hv = r_pd0_tc + r_pd0_tc + r_pd0_cl + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-7);
					w_pd0_sum4_cr = r_pd0_tl + r_pd0_tr + r_pd0_tl + r_pd0_tr + 2**(RX_PD_BUS_WIDTH-7);
				end
				4'b0110 : begin // bottom & left edge
					w_pd0_sum2_lr = r_pd0_cr + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum2_tb = r_pd0_tc + r_pd0_tc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum4_hv = r_pd0_tc + r_pd0_tc + r_pd0_cr + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-7);
					w_pd0_sum4_cr = r_pd0_tr + r_pd0_tr + r_pd0_tr + r_pd0_tr + 2**(RX_PD_BUS_WIDTH-7);
				end
				4'b0101 : begin // bottom & right edge
					w_pd0_sum2_lr = r_pd0_cl + r_pd0_cl + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum2_tb = r_pd0_tc + r_pd0_tc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum4_hv = r_pd0_tc + r_pd0_tc + r_pd0_cl + r_pd0_cl + 2**(RX_PD_BUS_WIDTH-7);
					w_pd0_sum4_cr = r_pd0_tl + r_pd0_tl + r_pd0_tl + r_pd0_tl + 2**(RX_PD_BUS_WIDTH-7);
				end
				4'b0010 : begin	// left edge
					w_pd0_sum2_lr = r_pd0_cr + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum2_tb = r_pd0_tc + r_pd0_bc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum4_hv = r_pd0_tc + r_pd0_bc + r_pd0_cr + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-7);
					w_pd0_sum4_cr = r_pd0_tr + r_pd0_tr + r_pd0_br + r_pd0_br + 2**(RX_PD_BUS_WIDTH-7);
				end
				4'b0001 : begin	// right edge
					w_pd0_sum2_lr = r_pd0_cl + r_pd0_cl + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum2_tb = r_pd0_tc + r_pd0_bc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum4_hv = r_pd0_tc + r_pd0_bc + r_pd0_cl + r_pd0_cl + 2**(RX_PD_BUS_WIDTH-7);
					w_pd0_sum4_cr = r_pd0_tl + r_pd0_tl + r_pd0_bl + r_pd0_bl + 2**(RX_PD_BUS_WIDTH-7);
				end
				default : begin	// no-edge
					w_pd0_sum2_lr = r_pd0_cl + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum2_tb = r_pd0_tc + r_pd0_bc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum4_hv = r_pd0_tc + r_pd0_bc + r_pd0_cl + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-7);
					w_pd0_sum4_cr = r_pd0_tl + r_pd0_tr + r_pd0_bl + r_pd0_br + 2**(RX_PD_BUS_WIDTH-7);
				end
			endcase
		end


		///// Final RGB data conversion according to Bayer Pattern and H/V positions  /////
		always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
			if (~reset_pixel_n_i) begin
				r_pd0_r <= 0;
				r_pd0_g <= 0;
				r_pd0_b <= 0;
			end
			else begin
				case ({bayer_pattern_i, r_h_pel_cnt[0], r_v_line_cnt[0]})
					4'b00_00 : begin r_pd0_r <= w_pd0_cc; 							r_pd0_g <= w_pd0_s4_hv >> (RX_PD_BUS_WIDTH-6); 	r_pd0_b <= w_pd0_s4_cr >> (RX_PD_BUS_WIDTH-6); 	end
					4'b00_10 : begin r_pd0_r <= w_pd0_s2_lr >> (RX_PD_BUS_WIDTH-7); r_pd0_g <= w_pd0_cc; 							r_pd0_b <= w_pd0_s2_tb >> (RX_PD_BUS_WIDTH-7); 	end
					4'b00_01 : begin r_pd0_r <= w_pd0_s2_tb >> (RX_PD_BUS_WIDTH-7); r_pd0_g <= w_pd0_cc; 							r_pd0_b <= w_pd0_s2_lr >> (RX_PD_BUS_WIDTH-7); 	end
					4'b00_11 : begin r_pd0_r <= w_pd0_s4_cr >> (RX_PD_BUS_WIDTH-6); r_pd0_g <= w_pd0_s4_hv >> (RX_PD_BUS_WIDTH-6); 	r_pd0_b <= w_pd0_cc; 							end

					4'b01_00 : begin r_pd0_r <= w_pd0_s2_lr >> (RX_PD_BUS_WIDTH-7); r_pd0_g <= w_pd0_cc; 							r_pd0_b <= w_pd0_s2_tb >> (RX_PD_BUS_WIDTH-7); 	end
					4'b01_10 : begin r_pd0_r <= w_pd0_cc; 							r_pd0_g <= w_pd0_s4_hv >> (RX_PD_BUS_WIDTH-6); 	r_pd0_b <= w_pd0_s4_cr >> (RX_PD_BUS_WIDTH-6); 	end
					4'b01_01 : begin r_pd0_r <= w_pd0_s4_cr >> (RX_PD_BUS_WIDTH-6); r_pd0_g <= w_pd0_s4_hv >> (RX_PD_BUS_WIDTH-6); 	r_pd0_b <= w_pd0_cc; 							end
					4'b01_11 : begin r_pd0_r <= w_pd0_s2_tb >> (RX_PD_BUS_WIDTH-7); r_pd0_g <= w_pd0_cc; 							r_pd0_b <= w_pd0_s2_lr >> (RX_PD_BUS_WIDTH-7); 	end

					4'b10_00 : begin r_pd0_r <= w_pd0_s2_tb >> (RX_PD_BUS_WIDTH-7); r_pd0_g <= w_pd0_cc; 							r_pd0_b <= w_pd0_s2_lr >> (RX_PD_BUS_WIDTH-7); 	end
					4'b10_10 : begin r_pd0_r <= w_pd0_s4_cr >> (RX_PD_BUS_WIDTH-6); r_pd0_g <= w_pd0_s4_hv >> (RX_PD_BUS_WIDTH-6); 	r_pd0_b <= w_pd0_cc; 							end
					4'b10_01 : begin r_pd0_r <= w_pd0_cc; 							r_pd0_g <= w_pd0_s4_hv >> (RX_PD_BUS_WIDTH-6); 	r_pd0_b <= w_pd0_s4_cr >> (RX_PD_BUS_WIDTH-6); 	end
					4'b10_11 : begin r_pd0_r <= w_pd0_s2_lr >> (RX_PD_BUS_WIDTH-7); r_pd0_g <= w_pd0_cc; 							r_pd0_b <= w_pd0_s2_tb >> (RX_PD_BUS_WIDTH-7); 	end

					4'b11_00 : begin r_pd0_r <= w_pd0_s4_cr >> (RX_PD_BUS_WIDTH-6); r_pd0_g <= w_pd0_s4_hv >> (RX_PD_BUS_WIDTH-6); 	r_pd0_b <= w_pd0_cc; 							end
					4'b11_10 : begin r_pd0_r <= w_pd0_s2_tb >> (RX_PD_BUS_WIDTH-7); r_pd0_g <= w_pd0_cc; 							r_pd0_b <= w_pd0_s2_lr >> (RX_PD_BUS_WIDTH-7); 	end
					4'b11_01 : begin r_pd0_r <= w_pd0_s2_lr >> (RX_PD_BUS_WIDTH-7); r_pd0_g <= w_pd0_cc; 							r_pd0_b <= w_pd0_s2_tb >> (RX_PD_BUS_WIDTH-7); 	end
					4'b11_11 : begin r_pd0_r <= w_pd0_cc; 							r_pd0_g <= w_pd0_s4_hv >> (RX_PD_BUS_WIDTH-6); 	r_pd0_b <= w_pd0_s4_cr >> (RX_PD_BUS_WIDTH-6);	end
				endcase
			end
		end
	end
	else begin // TX_GEAR 14 or NUM_TX_CH 2

		always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
			if (~reset_pixel_n_i) begin
				r_pd_dly_d <= 0;
				r_pd01_b <= 0;
				r_pd01_c <= 0;
				r_pd01_t <= 0;
				r_pd0_bl <= 0;
				r_pd0_cl <= 0;
				r_pd0_tl <= 0;
			end
			else begin
				r_pd_dly_d <= r_pd_dly;
				r_pd01_b <= r_pd_dly_d;
				r_pd01_c <= r_lb0_rd;
				r_pd01_t <= r_lb1_rd;
				r_pd0_bl <= r_pd01_b[RX_PD_BUS_WIDTH*2-1:RX_PD_BUS_WIDTH];
				r_pd0_cl <= r_pd01_c[RX_PD_BUS_WIDTH*2-1:RX_PD_BUS_WIDTH];
				r_pd0_tl <= r_pd01_t[RX_PD_BUS_WIDTH*2-1:RX_PD_BUS_WIDTH];
			end
		end

		always @(*) begin
			r_pd0_br <= r_pd01_b[RX_PD_BUS_WIDTH*2-1:RX_PD_BUS_WIDTH];
			r_pd0_bc <= r_pd01_b[RX_PD_BUS_WIDTH-1:0];
//			r_pd0_bl <= r_pd01_b[RX_PD_BUS_WIDTH*2-1:RX_PD_BUS_WIDTH];
			r_pd0_cr <= r_pd01_c[RX_PD_BUS_WIDTH*2-1:RX_PD_BUS_WIDTH];
			r_pd0_c <= r_pd01_c[RX_PD_BUS_WIDTH-1:0];
//			r_pd0_cl <= r_pd01_c[RX_PD_BUS_WIDTH*2-1:RX_PD_BUS_WIDTH];
			r_pd0_tr <= r_pd01_t[RX_PD_BUS_WIDTH*2-1:RX_PD_BUS_WIDTH];
			r_pd0_tc <= r_pd01_t[RX_PD_BUS_WIDTH-1:0];
//			r_pd0_tl <= r_pd01_t[RX_PD_BUS_WIDTH*2-1:RX_PD_BUS_WIDTH];

			r_pd1_br <= r_pd_dly_d[RX_PD_BUS_WIDTH-1:0];
			r_pd1_bc <= r_pd01_b[RX_PD_BUS_WIDTH*2-1:RX_PD_BUS_WIDTH];
			r_pd1_bl <= r_pd01_b[RX_PD_BUS_WIDTH-1:0];
			r_pd1_cr <= r_lb0_rd[RX_PD_BUS_WIDTH-1:0];
			r_pd1_c <= r_pd01_c[RX_PD_BUS_WIDTH*2-1:RX_PD_BUS_WIDTH];
			r_pd1_cl <= r_pd01_c[RX_PD_BUS_WIDTH-1:0];
			r_pd1_tr <= r_lb1_rd[RX_PD_BUS_WIDTH-1:0];
			r_pd1_tc <= r_pd01_t[RX_PD_BUS_WIDTH*2-1:RX_PD_BUS_WIDTH];
			r_pd1_tl <= r_pd01_t[RX_PD_BUS_WIDTH-1:0];
		end

		reg [SUM2_BUS_WIDTH-1:0]	w_pd1_sum2_lr, w_pd1_sum2_tb;
		reg [SUM4_BUS_WIDTH-1:0]	w_pd1_sum4_hv, w_pd1_sum4_cr;
		///// clipping when overflow happens, useful only for RAW10 & RAW12, redundant for RAW8 /////
		assign w_pd0_cc_ext = r_pd0_c + (6'd32 >> (14-RX_PD_BUS_WIDTH));
		assign w_pd0_cc = w_pd0_cc_ext[RX_PD_BUS_WIDTH] ? {TX_PIX_WIDTH{1'b1}} : w_pd0_cc_ext[RX_PD_BUS_WIDTH-1:RX_PD_BUS_WIDTH-TX_PIX_WIDTH];	// this coding style can be applied to RGB666
		assign w_pd0_s2_lr = w_pd0_sum2_lr[SUM2_BUS_WIDTH-1] ? {(SUM2_BUS_WIDTH-1){1'b1}} : w_pd0_sum2_lr[SUM2_BUS_WIDTH-2:0];
		assign w_pd0_s2_tb = w_pd0_sum2_tb[SUM2_BUS_WIDTH-1] ? {(SUM2_BUS_WIDTH-1){1'b1}} : w_pd0_sum2_tb[SUM2_BUS_WIDTH-2:0];
		assign w_pd0_s4_hv = w_pd0_sum4_hv[SUM4_BUS_WIDTH-1] ? {(SUM4_BUS_WIDTH-1){1'b1}} : w_pd0_sum4_hv[SUM4_BUS_WIDTH-2:0];
		assign w_pd0_s4_cr = w_pd0_sum4_cr[SUM4_BUS_WIDTH-1] ? {(SUM4_BUS_WIDTH-1){1'b1}} : w_pd0_sum4_cr[SUM4_BUS_WIDTH-2:0];
		wire [RX_PD_BUS_WIDTH:0]	w_pd1_cc_ext = r_pd1_c + (6'd32 >> (14-RX_PD_BUS_WIDTH));
		wire [TX_PIX_WIDTH-1:0]		w_pd1_cc = w_pd1_cc_ext[RX_PD_BUS_WIDTH] ? {TX_PIX_WIDTH{1'b1}} : w_pd1_cc_ext[RX_PD_BUS_WIDTH-1:RX_PD_BUS_WIDTH-TX_PIX_WIDTH];	// can be applied to RGB666
		wire [SUM2_BUS_WIDTH-2:0]	w_pd1_s2_lr = w_pd1_sum2_lr[SUM2_BUS_WIDTH-1] ? {(SUM2_BUS_WIDTH-1){1'b1}} : w_pd1_sum2_lr[SUM2_BUS_WIDTH-2:0];
		wire [SUM2_BUS_WIDTH-2:0]	w_pd1_s2_tb = w_pd1_sum2_tb[SUM2_BUS_WIDTH-1] ? {(SUM2_BUS_WIDTH-1){1'b1}} : w_pd1_sum2_tb[SUM2_BUS_WIDTH-2:0];
		wire [SUM4_BUS_WIDTH-2:0]	w_pd1_s4_hv = w_pd1_sum4_hv[SUM4_BUS_WIDTH-1] ? {(SUM4_BUS_WIDTH-1){1'b1}} : w_pd1_sum4_hv[SUM4_BUS_WIDTH-2:0];
		wire [SUM4_BUS_WIDTH-2:0]	w_pd1_s4_cr = w_pd1_sum4_cr[SUM4_BUS_WIDTH-1] ? {(SUM4_BUS_WIDTH-1){1'b1}} : w_pd1_sum4_cr[SUM4_BUS_WIDTH-2:0];
		

		always @(*) begin
			casex ({r_edge_top, r_edge_bottom, r_edge_left, r_edge_right})
				4'b100x : begin	// top edge
					w_pd0_sum2_lr = r_pd0_cl + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum2_tb = r_pd0_bc + r_pd0_bc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum4_hv = r_pd0_bc + r_pd0_bc + r_pd0_cl + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-7);
					w_pd0_sum4_cr = r_pd0_bl + r_pd0_br + r_pd0_bl + r_pd0_br + 2**(RX_PD_BUS_WIDTH-7);
				end
				4'b1010 : begin	// top & left edge
					w_pd0_sum2_lr = r_pd0_cr + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum2_tb = r_pd0_bc + r_pd0_bc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum4_hv = r_pd0_bc + r_pd0_bc + r_pd0_cr + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-7);
					w_pd0_sum4_cr = r_pd0_br + r_pd0_br + r_pd0_br + r_pd0_br + 2**(RX_PD_BUS_WIDTH-7);
				end
//				4'b1001 : begin	// top & right edge
//					w_pd0_sum2_lr = r_pd0_cl + r_pd0_cl + 2**(RX_PD_BUS_WIDTH-8);
//					w_pd0_sum2_tb = r_pd0_bc + r_pd0_bc + 2**(RX_PD_BUS_WIDTH-8);
//					w_pd0_sum4_hv = r_pd0_bc + r_pd0_bc + r_pd0_cl + r_pd0_cl + 2**(RX_PD_BUS_WIDTH-7);
//					w_pd0_sum4_cr = r_pd0_bl + r_pd0_bl + r_pd0_bl + r_pd0_bl + 2**(RX_PD_BUS_WIDTH-7);
//				end
				4'b010x : begin // bottom edge
					w_pd0_sum2_lr = r_pd0_cl + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum2_tb = r_pd0_tc + r_pd0_tc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum4_hv = r_pd0_tc + r_pd0_tc + r_pd0_cl + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-7);
					w_pd0_sum4_cr = r_pd0_tl + r_pd0_tr + r_pd0_tl + r_pd0_tr + 2**(RX_PD_BUS_WIDTH-7);
				end
				4'b0110 : begin // bottom & left edge
					w_pd0_sum2_lr = r_pd0_cr + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum2_tb = r_pd0_tc + r_pd0_tc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum4_hv = r_pd0_tc + r_pd0_tc + r_pd0_cr + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-7);
					w_pd0_sum4_cr = r_pd0_tr + r_pd0_tr + r_pd0_tr + r_pd0_tr + 2**(RX_PD_BUS_WIDTH-7);
				end
//				4'b0101 : begin // bottom & right edge
//					w_pd0_sum2_lr = r_pd0_cl + r_pd0_cl + 2**(RX_PD_BUS_WIDTH-8);
//					w_pd0_sum2_tb = r_pd0_tc + r_pd0_tc + 2**(RX_PD_BUS_WIDTH-8);
//					w_pd0_sum4_hv = r_pd0_tc + r_pd0_tc + r_pd0_cl + r_pd0_cl + 2**(RX_PD_BUS_WIDTH-7);
//					w_pd0_sum4_cr = r_pd0_tl + r_pd0_tl + r_pd0_tl + r_pd0_tl + 2**(RX_PD_BUS_WIDTH-7);
//				end
				4'b0010 : begin	// left edge
					w_pd0_sum2_lr = r_pd0_cr + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum2_tb = r_pd0_tc + r_pd0_bc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum4_hv = r_pd0_tc + r_pd0_bc + r_pd0_cr + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-7);
					w_pd0_sum4_cr = r_pd0_tr + r_pd0_tr + r_pd0_br + r_pd0_br + 2**(RX_PD_BUS_WIDTH-7);
				end
//				4'b0001 : begin	// right edge
//					w_pd0_sum2_lr = r_pd0_cl + r_pd0_cl + 2**(RX_PD_BUS_WIDTH-8);
//					w_pd0_sum2_tb = r_pd0_tc + r_pd0_bc + 2**(RX_PD_BUS_WIDTH-8);
//					w_pd0_sum4_hv = r_pd0_tc + r_pd0_bc + r_pd0_cl + r_pd0_cl + 2**(RX_PD_BUS_WIDTH-7);
//					w_pd0_sum4_cr = r_pd0_tl + r_pd0_tl + r_pd0_bl + r_pd0_bl + 2**(RX_PD_BUS_WIDTH-7);
//				end
				default : begin	// no-edge
					w_pd0_sum2_lr = r_pd0_cl + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum2_tb = r_pd0_tc + r_pd0_bc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd0_sum4_hv = r_pd0_tc + r_pd0_bc + r_pd0_cl + r_pd0_cr + 2**(RX_PD_BUS_WIDTH-7);
					w_pd0_sum4_cr = r_pd0_tl + r_pd0_tr + r_pd0_bl + r_pd0_br + 2**(RX_PD_BUS_WIDTH-7);
				end
			endcase
		end

		always @(*) begin
			casex ({r_edge_top, r_edge_bottom, r_edge_left, r_edge_right})
				4'b10x0 : begin	// top edge
					w_pd1_sum2_lr = r_pd1_cl + r_pd1_cr + 2**(RX_PD_BUS_WIDTH-8);
					w_pd1_sum2_tb = r_pd1_bc + r_pd1_bc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd1_sum4_hv = r_pd1_bc + r_pd1_bc + r_pd1_cl + r_pd1_cr + 2**(RX_PD_BUS_WIDTH-7);
					w_pd1_sum4_cr = r_pd1_bl + r_pd1_br + r_pd1_bl + r_pd1_br + 2**(RX_PD_BUS_WIDTH-7);
				end
//				4'b1010 : begin	// top & left edge
//					w_pd1_sum2_lr = r_pd1_cr + r_pd1_cr + 2**(RX_PD_BUS_WIDTH-8);
//					w_pd1_sum2_tb = r_pd1_bc + r_pd1_bc + 2**(RX_PD_BUS_WIDTH-8);
//					w_pd1_sum4_hv = r_pd1_bc + r_pd1_bc + r_pd1_cr + r_pd1_cr + 2**(RX_PD_BUS_WIDTH-7);
//					w_pd1_sum4_cr = r_pd1_br + r_pd1_br + r_pd1_br + r_pd1_br + 2**(RX_PD_BUS_WIDTH-7);
//				end
				4'b10x1 : begin	// top & right edge
					w_pd1_sum2_lr = r_pd1_cl + r_pd1_cl + 2**(RX_PD_BUS_WIDTH-8);
					w_pd1_sum2_tb = r_pd1_bc + r_pd1_bc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd1_sum4_hv = r_pd1_bc + r_pd1_bc + r_pd1_cl + r_pd1_cl + 2**(RX_PD_BUS_WIDTH-7);
					w_pd1_sum4_cr = r_pd1_bl + r_pd1_bl + r_pd1_bl + r_pd1_bl + 2**(RX_PD_BUS_WIDTH-7);
				end
				4'b01x0 : begin // bottom edge
					w_pd1_sum2_lr = r_pd1_cl + r_pd1_cr + 2**(RX_PD_BUS_WIDTH-8);
					w_pd1_sum2_tb = r_pd1_tc + r_pd1_tc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd1_sum4_hv = r_pd1_tc + r_pd1_tc + r_pd1_cl + r_pd1_cr + 2**(RX_PD_BUS_WIDTH-7);
					w_pd1_sum4_cr = r_pd1_tl + r_pd1_tr + r_pd1_tl + r_pd1_tr + 2**(RX_PD_BUS_WIDTH-7);
				end
//				4'b0110 : begin // bottom & left edge
//					w_pd1_sum2_lr = r_pd1_cr + r_pd1_cr + 2**(RX_PD_BUS_WIDTH-8);
//					w_pd1_sum2_tb = r_pd1_tc + r_pd1_tc + 2**(RX_PD_BUS_WIDTH-8);
//					w_pd1_sum4_hv = r_pd1_tc + r_pd1_tc + r_pd1_cr + r_pd1_cr + 2**(RX_PD_BUS_WIDTH-7);
//					w_pd1_sum4_cr = r_pd1_tr + r_pd1_tr + r_pd1_tr + r_pd1_tr + 2**(RX_PD_BUS_WIDTH-7);
//				end
				4'b01x1 : begin // bottom & right edge
					w_pd1_sum2_lr = r_pd1_cl + r_pd1_cl + 2**(RX_PD_BUS_WIDTH-8);
					w_pd1_sum2_tb = r_pd1_tc + r_pd1_tc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd1_sum4_hv = r_pd1_tc + r_pd1_tc + r_pd1_cl + r_pd1_cl + 2**(RX_PD_BUS_WIDTH-7);
					w_pd1_sum4_cr = r_pd1_tl + r_pd1_tl + r_pd1_tl + r_pd1_tl + 2**(RX_PD_BUS_WIDTH-7);
				end
//				4'b0010 : begin	// left edge
//					w_pd1_sum2_lr = r_pd1_cr + r_pd1_cr + 2**(RX_PD_BUS_WIDTH-8);
//					w_pd1_sum2_tb = r_pd1_tc + r_pd1_bc + 2**(RX_PD_BUS_WIDTH-8);
//					w_pd1_sum4_hv = r_pd1_tc + r_pd1_bc + r_pd1_cr + r_pd1_cr + 2**(RX_PD_BUS_WIDTH-7);
//					w_pd1_sum4_cr = r_pd1_tr + r_pd1_tr + r_pd1_br + r_pd1_br + 2**(RX_PD_BUS_WIDTH-7);
//				end
				4'b00x1 : begin	// right edge
					w_pd1_sum2_lr = r_pd1_cl + r_pd1_cl + 2**(RX_PD_BUS_WIDTH-8);
					w_pd1_sum2_tb = r_pd1_tc + r_pd1_bc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd1_sum4_hv = r_pd1_tc + r_pd1_bc + r_pd1_cl + r_pd1_cl + 2**(RX_PD_BUS_WIDTH-7);
					w_pd1_sum4_cr = r_pd1_tl + r_pd1_tl + r_pd1_bl + r_pd1_bl + 2**(RX_PD_BUS_WIDTH-7);
				end
				default : begin	// no-edge
					w_pd1_sum2_lr = r_pd1_cl + r_pd1_cr + 2**(RX_PD_BUS_WIDTH-8);
					w_pd1_sum2_tb = r_pd1_tc + r_pd1_bc + 2**(RX_PD_BUS_WIDTH-8);
					w_pd1_sum4_hv = r_pd1_tc + r_pd1_bc + r_pd1_cl + r_pd1_cr + 2**(RX_PD_BUS_WIDTH-7);
					w_pd1_sum4_cr = r_pd1_tl + r_pd1_tr + r_pd1_bl + r_pd1_br + 2**(RX_PD_BUS_WIDTH-7);
				end
			endcase
		end

		///// Final RGB data conversion according to Bayer Pattern and H/V positions  /////
		always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
			if (~reset_pixel_n_i) begin
				r_pd0_r <= 0;
				r_pd0_g <= 0;
				r_pd0_b <= 0;
			end
			else begin
				case ({bayer_pattern_i, r_v_line_cnt[0]})	// odd pixel location only
					3'b00_0 : begin r_pd0_r <= w_pd0_cc; 							r_pd0_g <= w_pd0_s4_hv >> (RX_PD_BUS_WIDTH-6);	r_pd0_b <= w_pd0_s4_cr >> (RX_PD_BUS_WIDTH-6); 	end
					3'b00_1 : begin r_pd0_r <= w_pd0_s2_tb >> (RX_PD_BUS_WIDTH-7); 	r_pd0_g <= w_pd0_cc; 							r_pd0_b <= w_pd0_s2_lr >> (RX_PD_BUS_WIDTH-7); 	end
					3'b01_0 : begin r_pd0_r <= w_pd0_s2_lr >> (RX_PD_BUS_WIDTH-7); 	r_pd0_g <= w_pd0_cc; 							r_pd0_b <= w_pd0_s2_tb >> (RX_PD_BUS_WIDTH-7); 	end
					3'b01_1 : begin r_pd0_r <= w_pd0_s4_cr >> (RX_PD_BUS_WIDTH-6); 	r_pd0_g <= w_pd0_s4_hv >> (RX_PD_BUS_WIDTH-6);	r_pd0_b <= w_pd0_cc; 							end
					3'b10_0 : begin r_pd0_r <= w_pd0_s2_tb >> (RX_PD_BUS_WIDTH-7); 	r_pd0_g <= w_pd0_cc; 							r_pd0_b <= w_pd0_s2_lr >> (RX_PD_BUS_WIDTH-7); 	end
					3'b10_1 : begin r_pd0_r <= w_pd0_cc; 							r_pd0_g <= w_pd0_s4_hv >> (RX_PD_BUS_WIDTH-6);	r_pd0_b <= w_pd0_s4_cr >> (RX_PD_BUS_WIDTH-6); 	end
					3'b11_0 : begin r_pd0_r <= w_pd0_s4_cr >> (RX_PD_BUS_WIDTH-6); 	r_pd0_g <= w_pd0_s4_hv >> (RX_PD_BUS_WIDTH-6);	r_pd0_b <= w_pd0_cc; 							end
					3'b11_1 : begin r_pd0_r <= w_pd0_s2_lr >> (RX_PD_BUS_WIDTH-7); 	r_pd0_g <= w_pd0_cc; 							r_pd0_b <= w_pd0_s2_tb >> (RX_PD_BUS_WIDTH-7); 	end
				endcase
			end
		end

		always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
			if (~reset_pixel_n_i) begin
				r_pd1_r <= 0;
				r_pd1_g <= 0;
				r_pd1_b <= 0;
			end
			else begin
				case ({bayer_pattern_i, r_v_line_cnt[0]})	// even pixel location only
					3'b00_0 : begin r_pd1_r <= w_pd1_s2_lr >> (RX_PD_BUS_WIDTH-7);	r_pd1_g <= w_pd1_cc; 							r_pd1_b <= w_pd1_s2_tb >> (RX_PD_BUS_WIDTH-7); 	end
					3'b00_1 : begin r_pd1_r <= w_pd1_s4_cr >> (RX_PD_BUS_WIDTH-6);	r_pd1_g <= w_pd1_s4_hv >> (RX_PD_BUS_WIDTH-6);	r_pd1_b <= w_pd1_cc; 							end
					3'b01_0 : begin r_pd1_r <= w_pd1_cc; 							r_pd1_g <= w_pd1_s4_hv >> (RX_PD_BUS_WIDTH-6);	r_pd1_b <= w_pd1_s4_cr >> (RX_PD_BUS_WIDTH-6); 	end
					3'b01_1 : begin r_pd1_r <= w_pd1_s2_tb >> (RX_PD_BUS_WIDTH-7);	r_pd1_g <= w_pd1_cc; 							r_pd1_b <= w_pd1_s2_lr >> (RX_PD_BUS_WIDTH-7); 	end
					3'b10_0 : begin r_pd1_r <= w_pd1_s4_cr >> (RX_PD_BUS_WIDTH-6);	r_pd1_g <= w_pd1_s4_hv >> (RX_PD_BUS_WIDTH-6);	r_pd1_b <= w_pd1_cc; 							end
					3'b10_1 : begin r_pd1_r <= w_pd1_s2_lr >> (RX_PD_BUS_WIDTH-7);	r_pd1_g <= w_pd1_cc; 							r_pd1_b <= w_pd1_s2_tb >> (RX_PD_BUS_WIDTH-7); 	end
					3'b11_0 : begin r_pd1_r <= w_pd1_s2_tb >> (RX_PD_BUS_WIDTH-7);	r_pd1_g <= w_pd1_cc; 							r_pd1_b <= w_pd1_s2_lr >> (RX_PD_BUS_WIDTH-7); 	end
					3'b11_1 : begin r_pd1_r <= w_pd1_cc; 							r_pd1_g <= w_pd1_s4_hv >> (RX_PD_BUS_WIDTH-6);	r_pd1_b <= w_pd1_s4_cr >> (RX_PD_BUS_WIDTH-6);	end
				endcase
			end
		end

		always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin	// required only for odd pixel trimming
			if (~reset_pixel_n_i) begin
				r_pd1_r_d <= 0;
				r_pd1_g_d <= 0;
				r_pd1_b_d <= 0;
			end
			else begin
				r_pd1_r_d <= r_pd1_r;
				r_pd1_g_d <= r_pd1_g;
				r_pd1_b_d <= r_pd1_b;
			end
		end
	end
endgenerate



always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin	//////////////////////////
	if (~reset_pixel_n_i) begin
		r_v_line_cnt <= 0;
	end
	else if (r_edge_top) begin
		r_v_line_cnt <= 0;
	end
	else if (r_lv_bgn | r_extra_lv_bgn) begin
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

reg r_de_pp;

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin	///////////////////////////////
	if (~reset_pixel_n_i) begin
		r_de_pp <= 0;
		r_de_p <= 0;
		r_de_p_d <= 0;
	end
	else begin
		r_de_pp <= (~r_process_rdy & (~r_1st_line & r_lv_dly)) | r_extra_lv_d;
		r_de_p <= r_de_pp;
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
//	else if (r_valid_line & (r_h_pel_cnt == {6'd0, left_trim})) begin
	else if (r_fv_out & (r_h_pel_cnt == {6'd0, left_trim})) begin
		r_de <= r_de_p;
	end
//	else begin
//		r_de <= r_de;
//	end
end


always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin	/////////////////////////
	if (~reset_pixel_n_i) begin
		r_hsync <= 0;
	end
	else if ((r_h_cnt == {{(H_DEPTH-7){1'b0}}, hfp_i}) & (~lv_i)) begin
		r_hsync <= 1;
	end
	else if (r_h_cnt == {{(H_DEPTH-8){1'b0}}, (hfp_i + hs_length_i)}) begin
		r_hsync <= 0;
	end
//	else begin
//		r_hsync <= r_hsync;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin	////////////////////////////////
	if (~reset_pixel_n_i) begin
		r_vb_cnt <= 0;
	end
	else if (r_de_p) begin
		r_vb_cnt <= 0;
	end
	else if (r_h_cnt == {{(H_DEPTH-7){1'b0}}, hfp_i}) begin
		r_vb_cnt <=r_vb_cnt + 1;
	end
//	else begin
//		r_vb_cnt <=r_vb_cnt;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin	//////////////////////////////////
	if (~reset_pixel_n_i) begin
		r_vsout_rdy <= 0;
	end
	else if (r_extra_lv_end) begin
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
	else if (r_h_cnt == {{(H_DEPTH-7){1'b0}}, hfp_i}) begin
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




///// new logic to generate fv_o 20191016 MT /////
wire w_fv_bgn_det = ~fv_d1 & fv_i;		// fv_i rising detect
wire w_fv_end_det = fv_d1 & (~fv_i);	// fv_i falling detect

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_fv_gen_rdy <= 0;
		r_fv_dly_full <= 0;
	end
	else if (w_fv_end) begin
		r_fv_gen_rdy <= 1;
		r_fv_dly_full <= r_lv_cnt_full + 5;	// add some process delay
	end
//	else begin
//		r_fv_gen_rdy <= r_fv_gen_rdy;
//		r_fv_dly_full <= r_fv_dly_full;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_fv_dly_cnt <= 0;
	end
	else if (r_fv_dly_cnt == r_fv_dly_full) begin
		r_fv_dly_cnt <= 0;
	end
	else if (r_fv_gen_rdy & ((w_fv_bgn_det | w_fv_end_det) | (r_fv_dly_cnt != 0))) begin
		r_fv_dly_cnt <= r_fv_dly_cnt + 1;
	end
//	else begin
//		r_fv_dly_cnt <= r_fv_dly_cnt;
//	end
end

always @(posedge clk_pixel_i or negedge reset_pixel_n_i) begin
	if (~reset_pixel_n_i) begin
		r_fv_out <= 0;
	end
	else if (~r_fv_gen_rdy) begin
		r_fv_out <= 0;
	end
	else if (r_fv_dly_cnt == r_fv_dly_full) begin
		r_fv_out <= fv_i;
	end
//	else begin
//		r_fv_out <= r_fv_out;
//	end
end




endmodule
