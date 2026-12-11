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

module mipi2lvds_LFCPNX 
//-----------------------------------------------------------------------------
// PORT DECLARATIONS
//-----------------------------------------------------------------------------
(
	input 	reset_n_i,
`ifdef RX_TYPE_CSI2
	`ifdef USE_I2C
	inout	scl,
	inout	sda,
	`endif
`endif
`ifdef EXT_REF_CLK
	input 	ref_clk_i, // for tx
`endif
	inout 	rx_clk_p_i,
	inout 	rx_clk_n_i,
	inout 	rx_d0_p_i,
	inout 	rx_d0_n_i,
`ifndef NUM_RX_LANE_1 // 2 or 4 lanes
	inout 	rx_d1_p_i,
	inout 	rx_d1_n_i,
`endif
`ifdef NUM_RX_LANE_4 // 4 lanes
	inout 	rx_d2_p_i,
	inout 	rx_d2_n_i,
	inout 	rx_d3_p_i,
	inout 	rx_d3_n_i,
`endif
`ifdef NUM_TX_CH_2
	output tx1_d0_p_o,
	output tx1_d1_p_o,
	output tx1_d2_p_o,
	`ifdef TX_RGB888 // 4 lanes 
	output tx1_d3_p_o,
	`endif
	output tx1_clk_p_o,
`endif
	output tx0_d0_p_o,
	output tx0_d1_p_o,
	output tx0_d2_p_o,
`ifdef TX_RGB888 // 4 lanes 
	output tx0_d3_p_o,
`endif
	output tx0_clk_p_o
);


//-----------------------------------------------------------------------------
// LOCAL PARAMETERS
//-----------------------------------------------------------------------------	
`ifdef RX_RGB888
	parameter RX_PD_BUS_WIDTH = 24;
`elsif RX_RGB666
	parameter RX_PD_BUS_WIDTH = 18;
`elsif RX_RAW8
	parameter RX_PD_BUS_WIDTH = 8;
`elsif RX_RAW10
	parameter RX_PD_BUS_WIDTH = 10;
`elsif RX_RAW12
	parameter RX_PD_BUS_WIDTH = 12;
`elsif RX_RAW14
	parameter RX_PD_BUS_WIDTH = 14;
`endif
`ifdef NUM_RX_LANE_1
	parameter RX_LANE_COUNT = 1;
	wire [RX_LANE_COUNT - 1:0] rx_d_p_i ;
	wire [RX_LANE_COUNT - 1:0] rx_d_n_i ;
`elsif NUM_RX_LANE_2
	parameter RX_LANE_COUNT = 2;
	wire [RX_LANE_COUNT - 1:0] rx_d_p_i ;
	wire [RX_LANE_COUNT - 1:0] rx_d_n_i ;
`elsif NUM_RX_LANE_4
	parameter RX_LANE_COUNT = 4;
	wire [RX_LANE_COUNT - 1:0] rx_d_p_i ;
	wire [RX_LANE_COUNT - 1:0] rx_d_n_i ;
`endif

`ifdef NUM_RX_LANE_1
	assign rx_d_p_i = rx_d0_p_i;
	assign rx_d_n_i = rx_d0_n_i;
`elsif NUM_RX_LANE_2
	assign rx_d_p_i = {rx_d1_p_i,rx_d0_p_i};
	assign rx_d_n_i = {rx_d1_n_i,rx_d0_n_i};
`elsif NUM_RX_LANE_4
	assign rx_d_p_i = {rx_d3_p_i,rx_d2_p_i,rx_d1_p_i,rx_d0_p_i};
	assign rx_d_n_i = {rx_d3_n_i,rx_d2_n_i,rx_d1_n_i,rx_d0_n_i};
`endif

`ifdef RX_GEAR_8
	parameter RX_GEAR = 8; // DPHY Rx Clock Gear. Always 8 will be used, 16 not supported.
`elsif RX_GEAR_16
	parameter RX_GEAR = 16; // DPHY Rx Clock Gear
`endif

`ifdef LB_DEPTH_512
	parameter LB_DEPTH = 512;
`elsif LB_DEPTH_1024
	parameter LB_DEPTH = 1024;
`elsif LB_DEPTH_2048
	parameter LB_DEPTH = 2048;
`elsif LB_DEPTH_4096
	parameter LB_DEPTH = 4096;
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

`ifdef NUM_TX_CH_2 
	parameter NUM_TX_CH = 2;
`else
	parameter NUM_TX_CH = 1;
`endif

`ifdef TX_GEAR_14
	parameter TX_GEAR = 14;		 // DPHY Tx Clock Gear
`else
	parameter TX_GEAR = 7;		 // DPHY Tx Clock Gear. Always 7 will be used. 14 not supported
`endif

`ifdef TX_RGB888
	parameter TX_PD_BUS_WIDTH = 24;  // Always RGB888 will be used. RGB666 not supported
`elsif TX_RGB666
	parameter TX_PD_BUS_WIDTH = 18;
`endif

`ifdef SW_RST_N
	parameter SW_RST_N = `SW_RST_N;
`else
	parameter SW_RST_N = 1'b1;
`endif

`ifdef SR_DELAY
	parameter SR_DELAY = `SR_DELAY;
`else
	parameter SR_DELAY = 8'd10;
`endif

`ifdef BAYER_PATTERN
	parameter BAYER_PATTERN = `BAYER_PATTERN;
`else
	parameter BAYER_PATTERN = 2'b00;
`endif

`ifdef LEFT_TRIM 
	parameter LEFT_TRIM = `LEFT_TRIM;
`else
	parameter LEFT_TRIM = 6'd0;
`endif

`ifdef H_TX_PEL 
	parameter [11:0] H_TX_PEL = `H_TX_PEL;
`else
	parameter [11:0] H_TX_PEL = 12'd1920;
`endif

`ifdef TOP_TRIM 
	parameter TOP_TRIM = `TOP_TRIM;
`else
	parameter TOP_TRIM = 6'd0;
`endif

`ifdef V_TX_LINE 
	parameter [11:0] V_TX_LINE = `V_TX_LINE;
`else
	parameter [11:0] V_TX_LINE = 12'd1080;
`endif

`ifdef VFP
	parameter VFP = `VFP;
`else
	parameter VFP = 6'd2;
`endif

`ifdef VS_LENGTH
	parameter VS_LENGTH = `VS_LENGTH;
`else
	parameter VS_LENGTH = 6'd2;
`endif

`ifdef HFP
	parameter HFP = `HFP;
`else
	parameter HFP = 6'd4;
`endif

`ifdef HS_LENGTH
	parameter HS_LENGTH = `HS_LENGTH;
`else
	parameter HS_LENGTH = 8'd8;
`endif


//-----------------------------------------------------------------------------
// WIRE and REGISTER DECLARATIONS
//-----------------------------------------------------------------------------
`ifdef RX_TYPE_DSI
	`ifdef RX_RGB888
		wire [5:0] ref_dt = 6'h3E;
	`elsif RX_RGB666
		wire [5:0] ref_dt = 6'h1E;
	`endif
`elsif RX_TYPE_CSI2
	`ifdef RX_RGB888
		wire [5:0] ref_dt = 6'h24;
	`elsif RX_RAW8
		wire [5:0] ref_dt = 6'h2A;
	`elsif RX_RAW10
		wire [5:0] ref_dt = 6'h2B;
	`elsif RX_RAW12
		wire [5:0] ref_dt = 6'h2C;
	`elsif RX_RAW14
		wire [5:0] ref_dt = 6'h2D;
	`endif
`endif

wire rx_clk_byte_fr, rx_clk_byte_hs, rx_clk_lp_ctrl, rx_reset_lp_n;
reg rx_reset_byte_fr_n_meta, rx_reset_byte_fr_n_sync;
wire pll_lvds_sync_clk;
wire lvds_sync_clk;

wire rx_payload_en, rx_sp_en, rx_lp_en, rx_lp_av_en;
wire [RX_LANE_COUNT*RX_GEAR-1:0]	rx_payload;
wire [5:0]	rx_dt;
wire [15:0]	rx_wc;
`ifdef NUM_RX_LANE_4
	`ifdef RX_GEAR_16
wire rx_sp2_en, rx_lp2_en, rx_lp2_av_en;
wire [5:0]	rx_dt2;
wire [15:0]	rx_wc2;
	`endif
`endif
wire clk_pixel;

wire [RX_PD_BUS_WIDTH*NUM_TX_CH*TX_GEAR/7-1:0]	pd;

wire [TX_PD_BUS_WIDTH-1:0] tx0_pix_data;
wire [TX_PD_BUS_WIDTH-1:0] tx1_pix_data;
wire [TX_PD_BUS_WIDTH-1:0] tx2_pix_data;
wire [TX_PD_BUS_WIDTH-1:0] tx3_pix_data;

wire int_rst_n;

`ifdef RX_TYPE_CSI2
wire [7:0]	sr_delay;
wire [1:0]	bayer_pattern;
wire [7:0]	hfp, hs_length;
wire [5:0]	vfp, vs_length;
wire [5:0]	left_trim;
wire [11:0]	h_tx_pel;
wire [5:0]	top_trim;
wire [11:0]	v_tx_line;
	`ifdef USE_I2C
wire		sw_rst_n;
assign int_rst_n = reset_n_i & sw_rst_n;
	`else
assign int_rst_n = reset_n_i;
	`endif
`else
assign int_rst_n = reset_n_i;
`endif

wire	tx_vsync, tx_hsync, tx_de;
wire	tx_vsync_pol, tx_hsync_pol, tx_de_pol;

`ifdef RX_CLK_MODE_HS_LP
wire pll_byte_clk;
`endif
wire sync_clk;
wire pll_eclk;
wire tx_eclk = pll_eclk;
wire pll_lock;
//wire pll_lock_1;
//wire pll_lock_2;

///// Debug signals /////
wire rx_hs_d_en, rx_hs_sync, rx_term_clk_en;
wire [1:0] rx_lp_hs_state_clk, rx_lp_hs_state_d;
wire [1:0] p_odd, read_cycle;
wire [3:0] write_cycle;
wire mem_we, mem_re;
wire [2:0] mem_radr;

`ifdef RX_CLK_MODE_HS_ONLY
	assign rx_clk_byte_fr = rx_clk_byte_hs;
	assign rx_clk_lp_ctrl = 1'b1;
	assign rx_reset_lp_n = 1'b1;
`else
// User must provide the continuous RX byte clock from ref_clk_i or somewhere
	assign rx_clk_byte_fr = pll_byte_clk;	// continuous clock as fast as rx_clk_byte_hs
	assign rx_clk_lp_ctrl = pll_byte_clk;	// > 20 MHz
	reg rx_reset_lp_n_meta, rx_reset_lp_n_sync;
	assign rx_reset_lp_n = rx_reset_lp_n_sync;

	always @(posedge rx_clk_lp_ctrl or negedge int_rst_n) begin
		if (~int_rst_n) begin
			rx_reset_lp_n_meta <= 0;
			rx_reset_lp_n_sync <= 0;
		end
		else begin
			rx_reset_lp_n_meta <= int_rst_n;
			rx_reset_lp_n_sync <= rx_reset_lp_n_meta;
		end
	end
`endif

reg reset_pixel_n_meta, reset_pixel_n_sync;

always @(posedge clk_pixel or negedge int_rst_n) begin
	if (~int_rst_n) begin
		reset_pixel_n_meta <= 0;
		reset_pixel_n_sync <= 0;
	end
	else begin
		reset_pixel_n_meta <= int_rst_n;
		reset_pixel_n_sync <= reset_pixel_n_meta;
	end
end

assign lvds_sync_clk = ref_clk_i;

/*synthesis translate_off*/
GSR GSR_INST (1'b1, ref_clk_i);
/*synthesis translate_on*/

/////////////////////////////////////////////////////////////////////////////
///// Oscillator instantiation - v1.3.0                                 /////
///// Always used to generate 75MHz sync_clk for Rx SOFT DPHY           /////
/////////////////////////////////////////////////////////////////////////////
	
   int_osc int_osc_inst 
   (
   .hf_out_en_i (1'b1    ), 
   .hf_clk_out_o(sync_clk)
   ) ;

/////////////////////////////////////////////////////////////////////////////
///// GPLL instantiation - v1.1.1                                       /////
///// User has to modify this if necessary                              /////
/////////////////////////////////////////////////////////////////////////////
`ifdef EXT_REF_CLK
	`ifdef RX_CLK_MODE_HS_LP
		int_gpll pll_inst (
			.rstn_i (reset_n_i   ),
			.clki_i	(ref_clk_i   ),	 // ref clock
			.clkop_o(pll_eclk    ),  // tx edge clock
			.clkos_o(pll_byte_clk),	 // byte clock
			.lock_o	(pll_lock    )
		);


	`elsif RX_CLK_MODE_HS_ONLY

		int_gpll pll_inst (
			.rstn_i (reset_n_i),
			.clki_i	(ref_clk_i),	
			.clkop_o(pll_eclk ),
			.lock_o	(pll_lock )
		);
	`endif
`elsif RX_CLK_MODE_HS_ONLY
	int_gpll pll_inst (
		.rstn_i (reset_n_i     ),
		.clki_i	(rx_clk_byte_fr),
		.clkop_o(pll_eclk      ),
		.lock_o	(pll_lock      )
	);
`endif


/////////////////////////////////////////////////////////////////////////////

// tx pll is already locked before the rx can start data transfer
always @(posedge rx_clk_byte_fr or negedge int_rst_n) begin
	if (~int_rst_n) begin
		rx_reset_byte_fr_n_meta <= 0;
		rx_reset_byte_fr_n_sync <= 0;
	end
	else begin
		rx_reset_byte_fr_n_meta <= int_rst_n;
		rx_reset_byte_fr_n_sync <= rx_reset_byte_fr_n_meta;
	end
end

/////////////////////////////////////////////////////////////////////////////
///// I2C Slave Module and related reset logic, used only for CSI-2 and /////
///// requires dynamic configuration                                    /////
/////////////////////////////////////////////////////////////////////////////

`ifdef RX_TYPE_CSI2
	`ifdef USE_I2C
///// self reset logic when reset_n_i is active /////
reg	r_rst_ff0 = 0;
reg	r_rst_ff1 = 0;
wire	r_i2c_rst;
//reg	r_i2c_rst = 0;
reg	r_i2c_rst_done = 0;

wire w_rst_ff01_rst = r_i2c_rst | reset_n_i;

always @(posedge sync_clk or negedge reset_n_i) begin
	if (~reset_n_i) begin
		r_rst_ff0 <= 0;
		r_rst_ff1 <= 0;
	end
	else begin
		r_rst_ff0 <= 1;
		r_rst_ff1 <= r_rst_ff0;
	end
end

assign r_i2c_rst = r_rst_ff1;

wire [6:0]	dummy_0;
wire [2:0]	dummy_1;
wire [5:0]	dummy_2;
wire [1:0]	dummy_5, dummy_6, dummy_7, dummy_a;
wire [3:0]	dummy_9, dummy_c;

/////////////////////////////////////////////////////////////////////////////
///// I2C Slave module instantiation - v1.1.0                           /////
/////////////////////////////////////////////////////////////////////////////

i2c_slave #(
	.REG_ADR_WIDTH		(4),
	.REG_0_DEF_VAL		({7'd0, SW_RST_N}),
	.REG_1_DEF_VAL		(SR_DELAY),
	.REG_2_DEF_VAL		({6'd0, BAYER_PATTERN}),
	.REG_3_DEF_VAL		(HFP),
	.REG_4_DEF_VAL		(HS_LENGTH),
	.REG_5_DEF_VAL		({2'd0, VFP}),
	.REG_6_DEF_VAL		({2'd0, VS_LENGTH}),
	.REG_7_DEF_VAL		({2'd0, LEFT_TRIM}),
	.REG_8_DEF_VAL		(H_TX_PEL[7:0]),
	.REG_9_DEF_VAL		({4'd0, H_TX_PEL[11:8]}),
	.REG_A_DEF_VAL		({2'd0, TOP_TRIM}),
	.REG_B_DEF_VAL		(V_TX_LINE[7:0]),
	.REG_C_DEF_VAL		({4'd0, V_TX_LINE[11:8]}),
	.REG_D_DEF_VAL		(8'd13),
	.REG_E_DEF_VAL		(8'd14),
	.REG_F_DEF_VAL		(8'd15)
) i2c_slave (
	.reset_n_i		(r_i2c_rst),
	//.reset_n_i		(reset_n_i),
	.clk_i			(sync_clk),
	.scl			(scl),
	.sda			(sda),
	.reg_0_data		({dummy_0, sw_rst_n}),
	.reg_1_data		(sr_delay),
	.reg_2_data		({dummy_2, bayer_pattern}),
	.reg_3_data		(hfp),
	.reg_4_data		(hs_length),
	.reg_5_data		({dummy_5, vfp}),
	.reg_6_data		({dummy_6, vs_length}),
	.reg_7_data		({dummy_7, left_trim}),
	.reg_8_data		(h_tx_pel[7:0]),
	.reg_9_data		({dummy_9, h_tx_pel[11:8]}),
	.reg_a_data		({dummy_a, top_trim}),
	.reg_b_data		(v_tx_line[7:0]),
	.reg_c_data		({dummy_c, v_tx_line[11:8]}),
	.reg_d_data	(),	// reserved
	.reg_e_data	(),	// reserved
	.reg_f_data	()	// reserved
);
	`else
	assign sr_delay      = SR_DELAY;
	assign bayer_pattern = BAYER_PATTERN;
	assign hfp           = HFP;
	assign hs_length     = HS_LENGTH;
	assign vfp           = VFP;
	assign vs_length     = VS_LENGTH;
	assign left_trim     = LEFT_TRIM;
	assign h_tx_pel      = H_TX_PEL;
	assign top_trim      = TOP_TRIM;
	assign v_tx_line     = V_TX_LINE;
	`endif
`endif

/////////////////////////////////////////////////////////////////////////////
///// RX D-PHY module instantiation - v1.3.0                            /////
///// CertusPro-NX supports only Rx SOFT DPHY type                      /////
///// Customer has to recreate a Soft-IP for own configuration settings /////
/////////////////////////////////////////////////////////////////////////////

rx_dphy rx_dphy
(
// Inouts
	.clk_n_io			(rx_clk_n_i),
	.clk_p_io			(rx_clk_p_i),
	.d_n_io				(rx_d_n_i),
	.d_p_io				(rx_d_p_i),
// Inputs
	.sync_clk_i			(sync_clk),
	.sync_rst_i			(~int_rst_n),
        .pll_lock_i			(pll_lock), 	// tie to 1 if no pll is used
	.clk_byte_fr_i		(rx_clk_byte_fr),
	.reset_byte_fr_n_i	(rx_reset_byte_fr_n_sync),
	// dphy_rx 2.2.0: reset_byte_n_i removed (was tied to same net as reset_byte_fr_n_i)
	// dphy_rx 2.2.0: new config inputs, tied to feature-disabled default (1'b0)
	.rxcsr_vcx_on_i		(1'b0),
	.rxcsr_dropnull_i	(1'b0),
	`ifdef RX_CLK_MODE_HS_LP
	.clk_lp_ctrl_i		(rx_clk_lp_ctrl),
	.reset_lp_n_i		(rx_reset_lp_n),
	`endif
	.reset_n_i			(int_rst_n),
	.tx_rdy_i			(1'b1),	
	`ifdef RX_TYPE_DSI
	.lp_d0_tx_en_i		(1'b0),		// no need for CSI2
	.lp_d0_tx_n_i		(1'b0), 	// no need for CSI2
	.lp_d0_tx_p_i		(1'b0), 	// no need for CSI2
	`endif
// Outputs
	.clk_byte_o			(rx_clk_byte),
	.clk_byte_hs_o		(rx_clk_byte_hs),
	.cd_d0_o			(),
	.cd_clk_o                (),
	.lp_d_rx_p_o		(),
	.lp_d_rx_n_o		(),
	.ref_dt_i			(ref_dt),
	.sp_en_o			(rx_sp_en),
	.lp_en_o			(rx_lp_en),
	.lp_av_en_o			(rx_lp_av_en),
	.vc_o				(),
	.dt_o				(rx_dt),
	.wc_o				(rx_wc),
	.ecc_o				(),
	.ready_o			(),	
        `ifndef RX_GEAR_16
	.bd_o				(),
	`endif
	.payload_o			(rx_payload),
	.payload_en_o		(rx_payload_en),
`ifdef NUM_RX_LANE_4
	`ifdef RX_GEAR_16
	.sp2_en_o			(rx_sp2_en),
	.lp2_en_o			(rx_lp2_en),
	.lp2_av_en_o		(rx_lp2_av_en),
	.vc2_o				(),
	.dt2_o				(rx_dt2),
	.wc2_o				(rx_wc2),
	.ecc2_o				(),
	`endif
`endif
/// debug signals
	.hs_d_en_o				(rx_hs_d_en),
	.hs_sync_o				(rx_hs_sync),
	.term_d_en_o                    (),
	.term_clk_en_o			(rx_term_clk_en),
	.lp_hs_state_clk_o		(rx_lp_hs_state_clk),
	.lp_hs_state_d_o		(rx_lp_hs_state_d)
);

/////////////////////////////////////////////////////////////////////////////
///// Byte2Pixel module instantiation - v1.4.0                          /////
///// Customer has to recreate a Soft-IP for own configuration settings /////
/////////////////////////////////////////////////////////////////////////////

byte2pix  byte2pixel (
	.clk_byte_i			(rx_clk_byte_fr),
	.reset_byte_n_i		(rx_reset_byte_fr_n_sync),
	.clk_pixel_i		(clk_pixel),
	.reset_pixel_n_i	(reset_pixel_n_sync),
	.sp_en_i			(rx_sp_en),
	.lp_av_en_i			(rx_lp_av_en),
	.dt_i				(rx_dt),
	.wc_i				(rx_wc),
	.payload_i			(rx_payload),
	.payload_en_i		(rx_payload_en),
        `ifdef NUM_RX_LANE_4
	`ifdef RX_GEAR_16
	.sp2_en_i			(rx_sp2_en),
	.lp2_av_en_i		(rx_lp2_av_en),
	.dt2_i				(rx_dt2),
	.wc2_i				(rx_wc2),
	`endif
        `endif
`ifdef RX_TYPE_CSI2
	.fv_o				(rx_fv),
	.lv_o				(rx_lv),
`else
	.vsync_o			(rx_vsync),
	.hsync_o			(rx_hsync),
	.de_o				(rx_de),
`endif
	.pd_o				(pd),
	.p_odd_o			(p_odd)
);

`ifdef RX_TYPE_CSI2
	`ifndef RX_RGB888
		//`ifdef SIM
		raw2rgb #(
				.RX_PD_BUS_WIDTH	(RX_PD_BUS_WIDTH),
				.LB_DEPTH			(LB_DEPTH),
				.NUM_TX_CH			(NUM_TX_CH),
				.TX_GEAR			(TX_GEAR),
                                .V_TX_LINE              (V_TX_LINE),
				.TX_PD_BUS_WIDTH	(TX_PD_BUS_WIDTH)
			)
		raw2rgb (
			.reset_pixel_n_i	(reset_pixel_n_sync),
			.clk_pixel_i		(clk_pixel),
			.bayer_pattern_i	(bayer_pattern),
			.top_trim_i			(top_trim),
			.v_tx_line_i		(v_tx_line),
			.left_trim_i		(left_trim),
			.h_tx_pel_i			(h_tx_pel),
			.vfp_i				(vfp),
			.vs_length_i		(vs_length),
			.hfp_i				(hfp),
			.hs_length_i		(hs_length),
			.fv_i				(rx_fv),
			.lv_i				(rx_lv),
			.pd_i				(pd),
			.vsync_o			(tx_vsync),
			.hsync_o			(tx_hsync),
			.de_o				(tx_de),
			.pd0_o				(tx0_pix_data),
			.pd1_o				(tx1_pix_data)
		);
	`else	// CSI-2 RGB888
		rgb2rgb #(
			.RX_PD_BUS_WIDTH	(RX_PD_BUS_WIDTH),
			.LB_DEPTH			(LB_DEPTH),
			.NUM_TX_CH			(NUM_TX_CH),
			.TX_GEAR			(TX_GEAR),
			.TX_PD_BUS_WIDTH	(TX_PD_BUS_WIDTH)
		) rgb2rgb (
			.reset_pixel_n_i	(reset_pixel_n_sync),
			.clk_pixel_i		(clk_pixel),
			.sr_delay_i			(sr_delay),
			.top_trim_i			(top_trim),
			.v_tx_line_i		(v_tx_line),
			.left_trim_i		(left_trim),
			.h_tx_pel_i			(h_tx_pel),
			.vfp_i				(vfp),
			.vs_length_i		(vs_length),
			.hfp_i				(hfp),
			.hs_length_i		(hs_length),
			.fv_i				(rx_fv),
			.lv_i				(rx_lv),
			.pd_i				(pd),
			.vsync_o			(tx_vsync),
			.hsync_o			(tx_hsync),
			.de_o				(tx_de),
			.pd0_o				(tx0_pix_data),
			.pd1_o				(tx1_pix_data)
		);
	`endif
`else	// DSI
	assign tx_vsync = rx_vsync;
	assign tx_hsync = rx_hsync;
	assign tx_de = rx_de;
	assign tx0_pix_data = pd[TX_PD_BUS_WIDTH-1:0];
	`ifdef NUM_TX_CH_2
		assign tx1_pix_data = pd[TX_PD_BUS_WIDTH*2-1:TX_PD_BUS_WIDTH];
		`ifdef TX_GEAR_14
			assign tx2_pix_data = pd[TX_PD_BUS_WIDTH*3-1:TX_PD_BUS_WIDTH*2];
			assign tx3_pix_data = pd[TX_PD_BUS_WIDTH*4-1:TX_PD_BUS_WIDTH*3];
		`endif
	`else
		`ifdef TX_GEAR_14
			assign tx1_pix_data = pd[TX_PD_BUS_WIDTH*2-1:TX_PD_BUS_WIDTH];
		`endif
	`endif
`endif

assign tx_vsync_pol = (SYNC_POL == "POSITIVE") ? tx_vsync : ~tx_vsync;
assign tx_hsync_pol = (SYNC_POL == "POSITIVE") ? tx_hsync : ~tx_hsync;
assign tx_de_pol = (DE_POL == "POSITIVE") ? tx_de : ~tx_de;

/////////////////////////////////////////////////////////////////////////////
///// TX LVDS module instantiation - v1.1.0                             /////
///// Customer has to recreate a Soft-IP for own configuration settings /////
/////////////////////////////////////////////////////////////////////////////

tx_lvds  tx_lvds (
	.rst_n_i		(int_rst_n & pll_lock),		// (active low) asynchronous reset
	.sync_clk_i		(lvds_sync_clk),
	.eclk_i			(tx_eclk),
	.vsync_i		(tx_vsync_pol),
	.hsync_i		(tx_hsync_pol),
	.de_i			(tx_de_pol),
	.pix_data0_i	(tx0_pix_data),
	.clk_ch0_p_o	(tx0_clk_p_o),
	.d0_ch0_p_o		(tx0_d0_p_o), 
	.d1_ch0_p_o		(tx0_d1_p_o), 
	.d2_ch0_p_o		(tx0_d2_p_o), 
`ifdef TX_RGB888	
	.d3_ch0_p_o		(tx0_d3_p_o), 
`endif
`ifdef NUM_TX_CH_2	
	.pix_data1_i	(tx1_pix_data),
	.clk_ch1_p_o	(tx1_clk_p_o),
	.d0_ch1_p_o		(tx1_d0_p_o), 
	.d1_ch1_p_o		(tx1_d1_p_o), 
	.d2_ch1_p_o		(tx1_d2_p_o), 
	`ifdef TX_RGB888	
	.d3_ch1_p_o		(tx1_d3_p_o), 
	`endif
`endif
	.pix_clk_o		(clk_pixel),
	.rdy_o			(tx_rdy)
);


endmodule 
