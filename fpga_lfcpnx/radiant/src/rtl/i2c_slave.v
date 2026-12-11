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

`timescale 1ns / 1ps



module i2c_slave  #(
//	parameter I2C_SLAVE_ADR_MSB = 5'h10,	// LSB 2bits are "10" for I2C0
	parameter REG_ADR_WIDTH = 4,	// up to 8
	parameter REG_0_DEF_VAL = 8'd0,
	parameter REG_1_DEF_VAL = 8'd0,
	parameter REG_2_DEF_VAL = 8'd0,
	parameter REG_3_DEF_VAL = 8'd0,
	parameter REG_4_DEF_VAL = 8'd0,
	parameter REG_5_DEF_VAL = 8'd0,
	parameter REG_6_DEF_VAL = 8'd0,
	parameter REG_7_DEF_VAL = 8'd0,
	parameter REG_8_DEF_VAL = 8'd0,
	parameter REG_9_DEF_VAL = 8'd0,
	parameter REG_A_DEF_VAL = 8'd0,
	parameter REG_B_DEF_VAL = 8'd0,
	parameter REG_C_DEF_VAL = 8'd0,
	parameter REG_D_DEF_VAL = 8'd0,
	parameter REG_E_DEF_VAL = 8'd0,
	parameter REG_F_DEF_VAL = 8'd0
) (
    input	reset_n_i,	// reset release must be in-sync
    input	clk_i,	// 45 MHz
	// i2c interface
    inout	sda,
    inout	scl,
	// register interface
	output [7:0]	reg_0_data,
	output [7:0]	reg_1_data,
	output [7:0]	reg_2_data,
	output [7:0]	reg_3_data,
	output [7:0]	reg_4_data,
	output [7:0]	reg_5_data,
	output [7:0]	reg_6_data,
	output [7:0]	reg_7_data,
	output [7:0]	reg_8_data,
	output [7:0]	reg_9_data,
	output [7:0]	reg_a_data,
	output [7:0]	reg_b_data,
	output [7:0]	reg_c_data,
	output [7:0]	reg_d_data,
	output [7:0]	reg_e_data,
	output [7:0]	reg_f_data
);

integer i;

reg [3:0]ip_adri;
reg [7:0]ip_dati;

reg	ip_reqi;
reg ip_wei;

wire [7:0]ip_dato;
wire ip_dato_vldo;
wire ip_into;

localparam DLY = 5;

localparam IP_REG_ADR_CR = 4'd3;
//localparam IP_REG_ADR_CMDR = 4'd7;
localparam IP_REG_ADR_INT_EN1_SET = 4'd6;
localparam IP_REG_ADR_RXFIFO = 4'd0;
localparam IP_REG_ADR_INT_ST1 = 4'd5;
localparam IP_REG_ADR_FIFO_ST = 4'd11;

localparam CR_SET		= 6'b00_0001;
localparam INT_EN1_SET	= 6'b00_0010;
localparam WAIT_INT		= 6'b00_0100;
localparam FIFO_CHK_PRE	= 6'b00_1000;
localparam FIFO_CHK		= 6'b01_0000;
localparam FIFO_RD		= 6'b10_0000;

reg	[5:0]	r_state;
reg			r_1st_wr_done;


reg [REG_ADR_WIDTH-1:0]	r_reg_adr;
reg [7:0]				r_reg_dat[0:2**REG_ADR_WIDTH-1];

assign reg_0_data = r_reg_dat[0];
assign reg_1_data = r_reg_dat[1];
assign reg_2_data = r_reg_dat[2];
assign reg_3_data = r_reg_dat[3];
assign reg_4_data = r_reg_dat[4];
assign reg_5_data = r_reg_dat[5];
assign reg_6_data = r_reg_dat[6];
assign reg_7_data = r_reg_dat[7];
assign reg_8_data = r_reg_dat[8];
assign reg_9_data = r_reg_dat[9];
assign reg_a_data = r_reg_dat[10];
assign reg_b_data = r_reg_dat[11];
assign reg_c_data = r_reg_dat[12];
assign reg_d_data = r_reg_dat[13];
assign reg_e_data = r_reg_dat[14];
assign reg_f_data = r_reg_dat[15];

always @(posedge clk_i or negedge reset_n_i) begin
	if(~reset_n_i) begin
		r_1st_wr_done <= 0;
		r_state <= CR_SET;
		r_reg_adr <= 0;
		ip_reqi <= 0;
//		ip_adri <= 4'd0;
		ip_dati <= 8'd0;
		ip_wei <= 0;
		ip_adri <= #DLY IP_REG_ADR_CR;
//		ip_dati <= #DLY r_reg_dat[r_reg_adr];
		ip_adri <= IP_REG_ADR_CR;
//		ip_dati <= r_reg_dat[r_reg_adr];
		r_reg_dat[0] <= REG_0_DEF_VAL;
		r_reg_dat[1] <= REG_1_DEF_VAL;
		r_reg_dat[2] <= REG_2_DEF_VAL;
		r_reg_dat[3] <= REG_3_DEF_VAL;
		r_reg_dat[4] <= REG_4_DEF_VAL;
		r_reg_dat[5] <= REG_5_DEF_VAL;
		r_reg_dat[6] <= REG_6_DEF_VAL;
		r_reg_dat[7] <= REG_7_DEF_VAL;
		r_reg_dat[8] <= REG_8_DEF_VAL;
		r_reg_dat[9] <= REG_9_DEF_VAL;
		r_reg_dat[10] <= REG_A_DEF_VAL;
		r_reg_dat[11] <= REG_B_DEF_VAL;
		r_reg_dat[12] <= REG_C_DEF_VAL;
		r_reg_dat[13] <= REG_D_DEF_VAL;
		r_reg_dat[14] <= REG_E_DEF_VAL;
		r_reg_dat[15] <= REG_F_DEF_VAL;
	end
	else begin
		case (r_state)
			CR_SET : begin
				r_1st_wr_done <= 0;
				r_state <= #DLY INT_EN1_SET;
				ip_reqi <= #DLY 1;
				ip_wei <= #DLY 1;
				ip_adri <= #DLY IP_REG_ADR_INT_EN1_SET;
				ip_dati <= #DLY 8'b0100_0000;	// Stop Detection
			end
			INT_EN1_SET : begin
				r_1st_wr_done <= 0;
				r_state <= #DLY WAIT_INT;
				ip_reqi <= #DLY 1;
				ip_wei <= #DLY 0;
				ip_adri <= #DLY IP_REG_ADR_FIFO_ST;
			end
			WAIT_INT : begin
				r_1st_wr_done <= 0;
				ip_wei <= #DLY 1;
				ip_adri <= #DLY IP_REG_ADR_INT_ST1;
				ip_dati <= #DLY 8'b0100_0000;	// Stop Detection Clear
				if (ip_into) begin
					r_state <= #DLY FIFO_CHK_PRE;
					ip_reqi <= #DLY 1;
				end
				else begin
					r_state <= #DLY WAIT_INT;
					ip_reqi <= #DLY 0;
				end
			end
			FIFO_CHK_PRE : begin
//				r_1st_wr_done <= 0;
				r_state <= #DLY FIFO_CHK;
				ip_reqi <= #DLY 1;
				ip_wei <= #DLY 0;
				ip_adri <= #DLY IP_REG_ADR_FIFO_ST;
			end
			FIFO_CHK : begin
//				r_1st_wr_done <= 0;
				ip_wei <= #DLY 0;
				ip_adri <= #DLY IP_REG_ADR_RXFIFO;
				if (ip_dato_vldo) begin
					if (~ip_dato[0]) begin	// RX FIFO not empty
						r_state <= #DLY FIFO_RD;
						ip_reqi <= #DLY 1;
					end
					else begin	// RX FIFO Empty
						r_state <= #DLY WAIT_INT;
						ip_reqi <= #DLY 0;
					end
				end
				else begin
					r_state <= #DLY FIFO_CHK;
					ip_reqi <= #DLY 0;
				end
			end
			FIFO_RD : begin	
				if (ip_dato_vldo) begin
					r_1st_wr_done <= 1;
					r_state <= #DLY FIFO_CHK;
					ip_reqi <= #DLY 1;
					ip_wei <= #DLY 0;
					ip_adri <= #DLY IP_REG_ADR_FIFO_ST;
					if (~r_1st_wr_done) begin
						r_reg_adr <= ip_dato[REG_ADR_WIDTH-1:0];
					end
					else begin
						r_reg_dat[r_reg_adr] <= ip_dato;
						r_reg_adr <= r_reg_adr + 1;	// auto increment
					end
				end
				else begin
//					r_1st_wr_done <= 0;
					r_state <= #DLY FIFO_RD;
					ip_reqi <= #DLY 0;
					ip_wei <= #DLY 0;
					ip_adri <= #DLY IP_REG_ADR_FIFO_ST;
				end
			end
			default : begin
				r_1st_wr_done <= #DLY 0;
				r_state <= #DLY INT_EN1_SET;
				r_reg_adr <= #DLY 0;
				ip_reqi <= #DLY 0;
				ip_wei <= #DLY 0;
				ip_adri <= #DLY IP_REG_ADR_INT_ST1;
				ip_dati <= #DLY r_reg_dat[r_reg_adr];
				r_reg_adr <= #DLY r_reg_adr;
				for (i=0; i<2**REG_ADR_WIDTH-1; i=i+1) begin
					r_reg_dat[i] <= #DLY r_reg_dat[i];
				end
			end
		endcase
	end
end


i2c_s i2c_ip (
	.scl_io				(scl),
	.sda_io				(sda),
	.clk_i				(clk_i),	// 45 MHz
	.rst_n_i			(reset_n_i),

	.lmmi_request_i		(ip_reqi),
	.lmmi_wr_rdn_i		(ip_wei),
	.lmmi_offset_i		(ip_adri),
	.lmmi_wdata_i		(ip_dati),
	.lmmi_rdata_o		(ip_dato),
	.lmmi_rdata_valid_o	(ip_dato_vldo),
	.lmmi_ready_o		(),				// always 1
	.int_o				(ip_into)
);	


endmodule
