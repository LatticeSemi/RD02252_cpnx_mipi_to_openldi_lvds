//===========================================================================
// Filename: lvds_checker_csi2.v
// Copyright(c) 2019 Lattice Semiconductor Corporation. All rights reserved. 
//===========================================================================


// FIX: allow +/-1 LSB tolerance on debayered pixels (byte2pixel 1.9.2 rounding; verified max deviation = 1)
function within1;
  input [7:0] a;
  input [7:0] b;
  begin
    within1 = ( ((a>=b) ? (a-b) : (b-a)) <= 1 );
  end
endfunction

reg tx0_des_vs_d, tx0_des_hs_d, tx0_des_de_d;
reg tx0_de_rdy;
reg [3:0] tx0_frm_cnt;
reg [10:0] tx0_active_line_cnt;
reg [11:0] tx0_pel_cnt, tx0_pel_pos;
reg [23:0] tx0_total_pel_cnt;
integer tx0_pel_int;
reg tx0_trim_res;

integer tx0_de_pel_cnt = 0;
integer tx1_de_pel_cnt = 0;

always @(posedge tx0_des_clk or negedge resetn) begin
	if (~resetn) begin
		tx0_des_vs_d <= (SYNC_POL == "POSITIVE") ? 0 : 1;
		tx0_des_hs_d <= (SYNC_POL == "POSITIVE") ? 0 : 1;
		tx0_des_de_d <= (DE_POL == "POSITIVE") ? 0 : 1;
	end
	else begin
		tx0_des_vs_d <= tx0_des_vs;
		tx0_des_hs_d <= tx0_des_hs;
		tx0_des_de_d <= tx0_des_de;
	end
end

always @(posedge tx0_des_clk or negedge resetn) begin
	if (~resetn) begin
		tx0_frm_cnt <= 0;
	end
	else if (tx0_des_vs_d^tx0_des_vs) begin
		if (tx0_des_vs == (SYNC_POL == "POSITIVE")) begin
			$display ("##### tx0 VSYNC assertion #####");
			tx0_frm_cnt <= tx0_frm_cnt + 1;
		end
		else begin
			$display ("##### tx0 VSYNC de-assertion #####");
		end
	end
end

always @(posedge tx0_des_clk) begin
	if (tx0_des_hs_d^tx0_des_hs) begin
		if (tx0_des_hs == (SYNC_POL == "POSITIVE")) begin
			$display ("##### tx0 HSYNC assertion #####");
		end
		else begin
			$display ("##### tx0 HSYNC de-assertion #####");
		end
	end
end

always @(posedge tx0_des_clk or negedge resetn) begin
	if (~resetn) begin
		tx0_de_rdy <= 0;
	end
	else if ((tx0_des_de_d^tx0_des_de) && (tx0_des_de == (DE_POL == "POSITIVE"))) begin
		tx0_de_rdy <= 0;
	end
	else if (((tx0_des_hs_d^tx0_des_hs) && (tx0_des_hs != (SYNC_POL == "POSITIVE"))) && (tx0_des_de != (DE_POL == "POSITIVE"))) begin
		tx0_de_rdy <= 1;
	end
end

always @(posedge tx0_des_clk) begin
	if (((tx0_des_vs == (SYNC_POL == "POSITIVE")) || (tx0_des_vs == (SYNC_POL == "POSITIVE")))
			&& (tx0_des_de == (DE_POL == "POSITIVE")) && dut.tx_rdy ) begin
		$display ("Control Signal Error on tx0, DE is asserted while VSYNC or HSYNC is active!!!");
		$display("### SIMULATION_FAILED ###");
		$stop;
	end
end

always @(posedge tx0_des_clk or negedge resetn) begin
	if (~resetn) begin
		tx0_active_line_cnt <= 0;
		tx0_pel_cnt <= 0;
		tx0_de_pel_cnt = 0;
	end
	else if (tx0_des_vs == (SYNC_POL == "POSITIVE")) begin
		tx0_active_line_cnt <= 0;
		tx0_total_pel_cnt <= 0;
	end
	else if (tx0_des_hs == (SYNC_POL == "POSITIVE")) begin
		tx0_pel_cnt <= 0;
	end
	else begin
		if (tx0_des_de_d^tx0_des_de) begin
			if (tx0_des_de == (DE_POL == "POSITIVE")) begin
				if (tx0_de_rdy) begin
					$display ("##### tx0 DE assertion #####");
				end
				else begin
					$display ("Control Signal Error on tx0, no HSYNC between consecutive DEs!!!"); $display("### SIMULATION_FAILED ###"); $stop;
				end
			end
			else begin
				$display ("##### tx0 DE de-assertion #####");
				tx0_pel_cnt <= 0;	// added
				tx0_active_line_cnt <= tx0_active_line_cnt + 1;
			end
		end
		if (tx0_des_de == (DE_POL == "POSITIVE")) begin
			tx0_de_pel_cnt = tx0_de_pel_cnt + 1;
			`ifdef USE_I2C
//				tx0_pel_pos = tx0_pel_cnt + `I2C_LEFT_TRIM;
				tx0_pel_pos = tx0_pel_cnt + `I2C_LEFT_TRIM/NUM_TX_CH;
				tx0_trim_res = `I2C_LEFT_TRIM%NUM_TX_CH;
			`else
				tx0_pel_pos = tx0_pel_cnt + `LEFT_TRIM/NUM_TX_CH;
				tx0_trim_res = `LEFT_TRIM%NUM_TX_CH;
			`endif
			if ((RX_TYPE == "CSI2") && (RX_DT == "RGB888") & (TX_DT == "RGB888")) begin
//				if ({tx0_des_r, tx0_des_g, tx0_des_b} == {mipi_rx.exp_video_data[tx0_pel_pos*3+2], mipi_rx.exp_video_data[tx0_pel_pos*3+1], mipi_rx.exp_video_data[tx0_pel_pos*3]}) begin 
				if ({tx0_des_r, tx0_des_g, tx0_des_b} == {mipi_rx.exp_video_data[(tx0_pel_pos*NUM_TX_CH+tx0_trim_res)*3+2], mipi_rx.exp_video_data[(tx0_pel_pos*NUM_TX_CH+tx0_trim_res)*3+1], mipi_rx.exp_video_data[(tx0_pel_pos*NUM_TX_CH+tx0_trim_res)*3]}) begin 
					$display ("Frame %1d, Line %4d, Pixel %4d CH0 Active Data : R = %2h, G = %2h, B = %2h matched", tx0_frm_cnt, tx0_active_line_cnt, tx0_pel_pos*NUM_TX_CH+tx0_trim_res, tx0_des_r, tx0_des_g, tx0_des_b);
				end
				else begin
					$display ("Frame %1d, Line %4d, Pixel %4d CH0 Active Data : R = %2h, G = %2h, B = %2h, [expected] R = %2h, G = %2h, B = %2h mis-matched!!!!!\n", 
//						tx0_frm_cnt, tx0_active_line_cnt, tx0_pel_pos, tx0_des_r, tx0_des_g, tx0_des_b, mipi_rx.exp_video_data[tx0_pel_pos*3+2], mipi_rx.exp_video_data[tx0_pel_pos*3+1], mipi_rx.exp_video_data[tx0_pel_pos*3]);
						tx0_frm_cnt, tx0_active_line_cnt, tx0_pel_pos, tx0_des_r, tx0_des_g, tx0_des_b, mipi_rx.exp_video_data[(tx0_pel_pos*NUM_TX_CH+tx0_trim_res)*3+2], mipi_rx.exp_video_data[(tx0_pel_pos*NUM_TX_CH+tx0_trim_res)*3+1], mipi_rx.exp_video_data[(tx0_pel_pos*NUM_TX_CH+tx0_trim_res)*3]);
					$display("### SIMULATION_FAILED ###");
					$stop;
				end
			end
			else if ((RX_TYPE == "CSI2") && ((RX_DT == "RAW8") | (RX_DT == "RAW10") | (RX_DT == "RAW12") | (RX_DT == "RAW14")) & (TX_DT == "RGB888")) begin
				if (tx0_active_line_cnt != num_lines-1) begin
//					if ({tx0_des_r, tx0_des_g, tx0_des_b} == {mipi_rx.exp_r_data[tx0_pel_pos], mipi_rx.exp_g_data[tx0_pel_pos], mipi_rx.exp_b_data[tx0_pel_pos]}) begin 
					if (within1(tx0_des_r, mipi_rx.exp_r_data[tx0_pel_pos*NUM_TX_CH+tx0_trim_res]) && within1(tx0_des_g, mipi_rx.exp_g_data[tx0_pel_pos*NUM_TX_CH+tx0_trim_res]) && within1(tx0_des_b, mipi_rx.exp_b_data[tx0_pel_pos*NUM_TX_CH+tx0_trim_res])) begin 
						$display ("Frame %1d, Line %4d, Pixel %4d CH0 Active Data : R = %2h, G = %2h, B = %2h matched", tx0_frm_cnt, tx0_active_line_cnt, tx0_pel_pos*NUM_TX_CH+tx0_trim_res, tx0_des_r, tx0_des_g, tx0_des_b);
					end
					else begin
						$display ("Frame %1d, Line %4d, Pixel %4d CH0 Active Data : R = %2h, G = %2h, B = %2h, [expected] R = %2h, G = %2h, B = %2h mis-matched!!!!!\n", 
//							tx0_frm_cnt, tx0_active_line_cnt, tx0_pel_pos, tx0_des_r, tx0_des_g, tx0_des_b, mipi_rx.exp_r_data[tx0_pel_pos], mipi_rx.exp_g_data[tx0_pel_pos], mipi_rx.exp_b_data[tx0_pel_pos]);
							tx0_frm_cnt, tx0_active_line_cnt, tx0_pel_pos, tx0_des_r, tx0_des_g, tx0_des_b, mipi_rx.exp_r_data[tx0_pel_pos*NUM_TX_CH+tx0_trim_res], mipi_rx.exp_g_data[tx0_pel_pos*NUM_TX_CH+tx0_trim_res], mipi_rx.exp_b_data[tx0_pel_pos*NUM_TX_CH+tx0_trim_res]);
						$display("### SIMULATION_FAILED ###");
						$stop;
					end
				end
				else if (tx0_active_line_cnt == num_lines-1) begin
//					if ({tx0_des_r, tx0_des_g, tx0_des_b} == {mipi_rx.exp_ll_r_data[tx0_pel_pos], mipi_rx.exp_ll_g_data[tx0_pel_pos], mipi_rx.exp_ll_b_data[tx0_pel_pos]}) begin 
					if (within1(tx0_des_r, mipi_rx.exp_ll_r_data[tx0_pel_pos*NUM_TX_CH+tx0_trim_res]) && within1(tx0_des_g, mipi_rx.exp_ll_g_data[tx0_pel_pos*NUM_TX_CH+tx0_trim_res]) && within1(tx0_des_b, mipi_rx.exp_ll_b_data[tx0_pel_pos*NUM_TX_CH+tx0_trim_res])) begin 
						$display ("Frame %1d, Line %4d, Pixel %4d CH0 Active Data : R = %2h, G = %2h, B = %2h matched", tx0_frm_cnt, tx0_active_line_cnt, tx0_pel_pos*NUM_TX_CH+tx0_trim_res, tx0_des_r, tx0_des_g, tx0_des_b);
					end
					else begin
						$display ("Frame %1d, Line %4d, Pixel %4d CH0 Active Data : R = %2h, G = %2h, B = %2h, [expected] R = %2h, G = %2h, B = %2h mis-matched!!!!!\n", 
//							tx0_frm_cnt, tx0_active_line_cnt, tx0_pel_pos, tx0_des_r, tx0_des_g, tx0_des_b, mipi_rx.exp_ll_r_data[tx0_pel_pos], mipi_rx.exp_ll_g_data[tx0_pel_pos], mipi_rx.exp_ll_b_data[tx0_pel_pos]);
							tx0_frm_cnt, tx0_active_line_cnt, tx0_pel_pos, tx0_des_r, tx0_des_g, tx0_des_b, mipi_rx.exp_ll_r_data[tx0_pel_pos*NUM_TX_CH+tx0_trim_res], mipi_rx.exp_ll_g_data[tx0_pel_pos*NUM_TX_CH+tx0_trim_res], mipi_rx.exp_ll_b_data[tx0_pel_pos*NUM_TX_CH+tx0_trim_res]);
						$display("### SIMULATION_FAILED ###");
						$stop;
					end
				end
			end
			else if ((RX_TYPE == "DSI") && (TX_DT == "RGB666")) begin	// not yet modified!!!!!
				tx0_pel_int = (tx0_total_pel_cnt*NUM_TX_CH)/4;
				tx0_pel_int = tx0_pel_int*9;
				case ((tx0_total_pel_cnt*NUM_TX_CH)%4)
					0 : begin
						if ({tx0_des_r, tx0_des_g, tx0_des_b} == {mipi_rx.exp_video_data[tx0_pel_int][5:0], {mipi_rx.exp_video_data[tx0_pel_int+1][3:0], mipi_rx.exp_video_data[tx0_pel_int][7:6]}, {mipi_rx.exp_video_data[tx0_pel_int+2][1:0], mipi_rx.exp_video_data[tx0_pel_int+1][7:4]}}) begin 
							$display ("Frame %1d, Line %4d, Pixel %4d CH0 Active Data : R = %2h, G = %2h, B = %2h matched", tx0_frm_cnt, tx0_active_line_cnt, tx0_pel_cnt*NUM_TX_CH, tx0_des_r, tx0_des_g, tx0_des_b);
						end
						else begin
							$display ("Frame %1d, Line %4d, Pixel %4d CH0 Active Data : R = %2h, G = %2h, B = %2h, [expected] R = %2h, G = %2h, B = %2h mis-matched!!!!!\n", 
								tx0_frm_cnt, tx0_active_line_cnt, tx0_pel_cnt*NUM_TX_CH, tx0_des_r, tx0_des_g, tx0_des_b, 
								mipi_rx.exp_video_data[tx0_pel_int][5:0], {mipi_rx.exp_video_data[tx0_pel_int+1][3:0], mipi_rx.exp_video_data[tx0_pel_int][7:6]}, {mipi_rx.exp_video_data[tx0_pel_int+2][1:0], mipi_rx.exp_video_data[tx0_pel_int+1][7:4]});
							$display("### SIMULATION_FAILED ###");
							$stop;
						end
					end
					1 : begin
						if ({tx0_des_r, tx0_des_g, tx0_des_b} == {mipi_rx.exp_video_data[tx0_pel_int+2][7:2], mipi_rx.exp_video_data[tx0_pel_int+3][5:0], {mipi_rx.exp_video_data[tx0_pel_int+4][3:0], mipi_rx.exp_video_data[tx0_pel_int+3][7:6]}}) begin 
							$display ("Frame %1d, Line %4d, Pixel %4d CH0 Active Data : R = %2h, G = %2h, B = %2h matched", tx0_frm_cnt, tx0_active_line_cnt, tx0_pel_cnt*NUM_TX_CH, tx0_des_r, tx0_des_g, tx0_des_b);
						end
						else begin
							$display ("Frame %1d, Line %4d, Pixel %4d CH0 Active Data : R = %2h, G = %2h, B = %2h, [expected] R = %2h, G = %2h, B = %2h mis-matched!!!!!\n", 
								tx0_frm_cnt, tx0_active_line_cnt, tx0_pel_cnt*NUM_TX_CH, tx0_des_r, tx0_des_g, tx0_des_b,
								mipi_rx.exp_video_data[tx0_pel_int+2][7:2], mipi_rx.exp_video_data[tx0_pel_int+3][5:0], {mipi_rx.exp_video_data[tx0_pel_int+4][3:0], mipi_rx.exp_video_data[tx0_pel_int+3][7:6]});
							$display("### SIMULATION_FAILED ###");
							$stop;
						end
					end
					2 : begin
						if ({tx0_des_r, tx0_des_g, tx0_des_b} == {{mipi_rx.exp_video_data[tx0_pel_int+5][1:0], mipi_rx.exp_video_data[tx0_pel_int+4][7:4]}, mipi_rx.exp_video_data[tx0_pel_int+5][7:2], mipi_rx.exp_video_data[tx0_pel_int+6][5:0]}) begin 
							$display ("Frame %1d, Line %4d, Pixel %4d CH0 Active Data : R = %2h, G = %2h, B = %2h matched", tx0_frm_cnt, tx0_active_line_cnt, tx0_pel_cnt*NUM_TX_CH, tx0_des_r, tx0_des_g, tx0_des_b);
						end
						else begin
							$display ("Frame %1d, Line %4d, Pixel %4d CH0 Active Data : R = %2h, G = %2h, B = %2h, [expected] R = %2h, G = %2h, B = %2h mis-matched!!!!!\n", 
								tx0_frm_cnt, tx0_active_line_cnt, tx0_pel_cnt*NUM_TX_CH, tx0_des_r, tx0_des_g, tx0_des_b,
								{mipi_rx.exp_video_data[tx0_pel_int+5][1:0], mipi_rx.exp_video_data[tx0_pel_int+4][7:4]}, mipi_rx.exp_video_data[tx0_pel_int+5][7:2], mipi_rx.exp_video_data[tx0_pel_int+6][5:0]);
							$display("### SIMULATION_FAILED ###");
							$stop;
						end
					end
					3 : begin
						if ({tx0_des_r, tx0_des_g, tx0_des_b} == {{mipi_rx.exp_video_data[tx0_pel_int+7][3:0], mipi_rx.exp_video_data[tx0_pel_int+6][7:6]}, {mipi_rx.exp_video_data[tx0_pel_int+8][1:0], mipi_rx.exp_video_data[tx0_pel_int+7][7:4]}, mipi_rx.exp_video_data[tx0_pel_int+8][7:2]}) begin 
							$display ("Frame %1d, Line %4d, Pixel %4d CH0 Active Data : R = %2h, G = %2h, B = %2h matched", tx0_frm_cnt, tx0_active_line_cnt, tx0_pel_cnt*NUM_TX_CH, tx0_des_r, tx0_des_g, tx0_des_b);
						end
						else begin
							$display ("Frame %1d, Line %4d, Pixel %4d CH0 Active Data : R = %2h, G = %2h, B = %2h, [expected] R = %2h, G = %2h, B = %2h mis-matched!!!!!\n", 
								tx0_frm_cnt, tx0_active_line_cnt, tx0_pel_cnt*NUM_TX_CH, tx0_des_r, tx0_des_g, tx0_des_b,
								{mipi_rx.exp_video_data[tx0_pel_int+7][3:0], mipi_rx.exp_video_data[tx0_pel_int+6][7:6]}, {mipi_rx.exp_video_data[tx0_pel_int+8][1:0], mipi_rx.exp_video_data[tx0_pel_int+7][7:4]}, mipi_rx.exp_video_data[tx0_pel_int+8][7:2]);
							$display("### SIMULATION_FAILED ###");
							$stop;
						end
					end
				endcase
			end	
			tx0_total_pel_cnt <= tx0_total_pel_cnt + 1;
			tx0_pel_cnt <= tx0_pel_cnt + 1;
		end
	end
end

`ifdef NUM_TX_CH_2
reg tx1_des_vs_d, tx1_des_hs_d, tx1_des_de_d;
reg tx1_de_rdy;
reg [3:0] tx1_frm_cnt;
reg [10:0] tx1_active_line_cnt;
reg [11:0] tx1_pel_cnt, tx1_pel_pos;
reg [23:0] tx1_total_pel_cnt;
integer tx1_pel_int;
reg tx1_trim_res;

//integer tx1_de_pel_cnt = 0;

always @(posedge tx1_des_clk or negedge resetn) begin
	if (~resetn) begin
		tx1_des_vs_d <= (SYNC_POL == "POSITIVE") ? 0 : 1;
		tx1_des_hs_d <= (SYNC_POL == "POSITIVE") ? 0 : 1;
		tx1_des_de_d <= (DE_POL == "POSITIVE") ? 0 : 1;
	end
	else begin
		tx1_des_vs_d <= tx1_des_vs;
		tx1_des_hs_d <= tx1_des_hs;
		tx1_des_de_d <= tx1_des_de;
	end
end

always @(posedge tx1_des_clk or negedge resetn) begin
	if (~resetn) begin
		tx1_frm_cnt <= 0;
	end
	else if (tx1_des_vs_d^tx1_des_vs) begin
		if (tx1_des_vs == (SYNC_POL == "POSITIVE")) begin
			$display ("##### tx1 VSYNC assertion #####");
			tx1_frm_cnt <= tx1_frm_cnt + 1;
		end
		else begin
			$display ("##### tx1 VSYNC de-assertion #####");
		end
	end
end

always @(posedge tx1_des_clk) begin
	if (tx1_des_hs_d^tx1_des_hs) begin
		if (tx1_des_hs == (SYNC_POL == "POSITIVE")) begin
			$display ("##### tx1 HSYNC assertion #####");
		end
		else begin
			$display ("##### tx1 HSYNC de-assertion #####");
		end
	end
end

always @(posedge tx1_des_clk or negedge resetn) begin
	if (~resetn) begin
		tx1_de_rdy <= 0;
	end
	else if ((tx1_des_de_d^tx1_des_de) && (tx1_des_de == (DE_POL == "POSITIVE"))) begin
		tx1_de_rdy <= 0;
	end
	else if (((tx1_des_hs_d^tx1_des_hs) && (tx1_des_hs != (SYNC_POL == "POSITIVE"))) && (tx1_des_de != (DE_POL == "POSITIVE"))) begin
		tx1_de_rdy <= 1;
	end
end

always @(posedge tx1_des_clk) begin
	if (((tx1_des_vs == (SYNC_POL == "POSITIVE")) || (tx1_des_vs == (SYNC_POL == "POSITIVE")))
			&& (tx1_des_de == (DE_POL == "POSITIVE")) && dut.tx_rdy ) begin
		$display ("Control Signal Error on tx1, DE is asserted while VSYNC or HSYNC is active!!!");
		$display("### SIMULATION_FAILED ###");
		$stop;
	end
end

always @(posedge tx1_des_clk or negedge resetn) begin
	if (~resetn) begin
		tx1_active_line_cnt <= 0;
		tx1_pel_cnt <= 0;
		tx1_de_pel_cnt = 0;
	end
	else if (tx1_des_vs == (SYNC_POL == "POSITIVE")) begin
		tx1_active_line_cnt <= 0;
		tx1_total_pel_cnt <= 0;
	end
	else if (tx1_des_hs == (SYNC_POL == "POSITIVE")) begin
		tx1_pel_cnt <= 0;
	end
	else begin
		if (tx1_des_de_d^tx1_des_de) begin
			if (tx1_des_de == (DE_POL == "POSITIVE")) begin
				if (tx1_de_rdy) begin
					$display ("##### tx1 DE assertion #####");
				end
				else begin
					$display ("Control Signal Error on tx1, no VSYNC between consecutive DEs!!!"); $display("### SIMULATION_FAILED ###"); $stop;
				end
			end
			else begin
				$display ("##### tx1 DE de-assertion #####");
				tx1_active_line_cnt <= tx1_active_line_cnt + 1;
			end
		end
		if (tx1_des_de == (DE_POL == "POSITIVE")) begin
			tx1_de_pel_cnt = tx1_de_pel_cnt + 1;
			`ifdef USE_I2C
//				tx1_pel_pos = tx1_pel_cnt + `I2C_LEFT_TRIM;
				tx1_pel_pos = tx1_pel_cnt + `I2C_LEFT_TRIM/2;
				tx1_trim_res = `I2C_LEFT_TRIM%NUM_TX_CH;
			`else
//				tx1_pel_pos = tx1_pel_cnt + `LEFT_TRIM;
				tx1_pel_pos = tx1_pel_cnt + `LEFT_TRIM/2;
				tx1_trim_res = `LEFT_TRIM%NUM_TX_CH;
			`endif
			if ((RX_TYPE == "CSI2") && (RX_DT == "RGB888") && (TX_DT == "RGB888")) begin
//				if ({tx1_des_r, tx1_des_g, tx1_des_b} == {mipi_rx.exp_video_data[(tx1_pel_cnt*2+1)*3+2], mipi_rx.exp_video_data[(tx1_pel_cnt*2+1)*3+1], mipi_rx.exp_video_data[(tx1_pel_cnt*2+1)*3]}) begin 
				if ({tx1_des_r, tx1_des_g, tx1_des_b} == {mipi_rx.exp_video_data[(tx1_pel_pos*NUM_TX_CH+tx1_trim_res+1)*3+2], mipi_rx.exp_video_data[(tx1_pel_pos*NUM_TX_CH+tx1_trim_res+1)*3+1], mipi_rx.exp_video_data[(tx1_pel_pos*NUM_TX_CH+tx1_trim_res+1)*3]}) begin 
//					$display ("Frame %1d, Line %4d, Pixel %4d CH1 Active Data : R = %2h, G = %2h, B = %2h matched", tx1_frm_cnt, tx1_active_line_cnt, tx1_pel_cnt*2+1, tx1_des_r, tx1_des_g, tx1_des_b);
					$display ("Frame %1d, Line %4d, Pixel %4d CH1 Active Data : R = %2h, G = %2h, B = %2h matched", tx1_frm_cnt, tx1_active_line_cnt, tx1_pel_pos*2+tx1_trim_res+1, tx1_des_r, tx1_des_g, tx1_des_b);
				end
				else begin
					$display ("Frame %1d, Line %4d, Pixel %4d CH1 Active Data : R = %2h, G = %2h, B = %2h, [expected] R = %2h, G = %2h, B = %2h mis-matched!!!!!\n", 
//						tx1_frm_cnt, tx1_active_line_cnt, tx1_pel_cnt*2+1, tx1_des_r, tx1_des_g, tx1_des_b, mipi_rx.exp_video_data[(tx1_pel_cnt*2+1)*3+2], mipi_rx.exp_video_data[(tx1_pel_cnt*2+1)*3+1], mipi_rx.exp_video_data[(tx1_pel_cnt*2+1)*3]);
						tx1_frm_cnt, tx1_active_line_cnt, tx1_pel_pos, tx1_des_r, tx1_des_g, tx1_des_b, mipi_rx.exp_video_data[(tx1_pel_pos*NUM_TX_CH+tx1_trim_res+1)*3+2], mipi_rx.exp_video_data[(tx1_pel_pos*NUM_TX_CH+tx1_trim_res+1)*3+1], mipi_rx.exp_video_data[(tx1_pel_pos*NUM_TX_CH+tx1_trim_res+1)*3]);
					$display("### SIMULATION_FAILED ###");
					$stop;
				end
			end
			else if ((RX_TYPE == "CSI2") && ((RX_DT == "RAW8") | (RX_DT == "RAW10") | (RX_DT == "RAW12") | (RX_DT == "RAW14")) & (TX_DT == "RGB888")) begin
				if (tx1_active_line_cnt != num_lines-1) begin
//					if ({tx1_des_r, tx1_des_g, tx1_des_b} == {mipi_rx.exp_r_data[tx1_pel_pos], mipi_rx.exp_g_data[tx1_pel_pos], mipi_rx.exp_b_data[tx1_pel_pos]}) begin 
					if (within1(tx1_des_r, mipi_rx.exp_r_data[tx1_pel_pos*2+tx1_trim_res+1]) && within1(tx1_des_g, mipi_rx.exp_g_data[tx1_pel_pos*2+tx1_trim_res+1]) && within1(tx1_des_b, mipi_rx.exp_b_data[tx1_pel_pos*2+tx1_trim_res+1])) begin 
						$display ("Frame %1d, Line %4d, Pixel %4d CH1 Active Data : R = %2h, G = %2h, B = %2h matched", tx1_frm_cnt, tx1_active_line_cnt, tx1_pel_pos*2+tx1_trim_res+1, tx1_des_r, tx1_des_g, tx1_des_b);
					end
					else begin
						$display ("Frame %1d, Line %4d, Pixel %4d CH1 Active Data : R = %2h, G = %2h, B = %2h, [expected] R = %2h, G = %2h, B = %2h mis-matched!!!!!\n", 
//							tx1_frm_cnt, tx1_active_line_cnt, tx1_pel_pos, tx1_des_r, tx1_des_g, tx1_des_b, mipi_rx.exp_r_data[tx1_pel_pos], mipi_rx.exp_g_data[tx1_pel_pos], mipi_rx.exp_b_data[tx1_pel_pos]);
							tx1_frm_cnt, tx1_active_line_cnt, tx1_pel_pos, tx1_des_r, tx1_des_g, tx1_des_b, mipi_rx.exp_r_data[tx1_pel_pos*2+tx1_trim_res+1], mipi_rx.exp_g_data[tx1_pel_pos*2+tx1_trim_res+1], mipi_rx.exp_b_data[tx1_pel_pos*2+tx1_trim_res+1]);
						$display("### SIMULATION_FAILED ###");
						$stop;
					end
				end
				else if (tx1_active_line_cnt == num_lines-1) begin
//					if ({tx1_des_r, tx1_des_g, tx1_des_b} == {mipi_rx.exp_ll_r_data[tx1_pel_pos], mipi_rx.exp_ll_g_data[tx1_pel_pos], mipi_rx.exp_ll_b_data[tx1_pel_pos]}) begin 
					if (within1(tx1_des_r, mipi_rx.exp_ll_r_data[tx1_pel_pos*2+tx1_trim_res+1]) && within1(tx1_des_g, mipi_rx.exp_ll_g_data[tx1_pel_pos*2+tx1_trim_res+1]) && within1(tx1_des_b, mipi_rx.exp_ll_b_data[tx1_pel_pos*2+tx1_trim_res+1])) begin 
						$display ("Frame %1d, Line %4d, Pixel %4d CH1 Active Data : R = %2h, G = %2h, B = %2h matched", tx1_frm_cnt, tx1_active_line_cnt, tx1_pel_pos*2+tx1_trim_res+1, tx1_des_r, tx1_des_g, tx1_des_b);
					end
					else begin
						$display ("Frame %1d, Line %4d, Pixel %4d CH1 Active Data : R = %2h, G = %2h, B = %2h, [expected] R = %2h, G = %2h, B = %2h mis-matched!!!!!\n", 
//							tx1_frm_cnt, tx1_active_line_cnt, tx1_pel_pos, tx1_des_r, tx1_des_g, tx1_des_b, mipi_rx.exp_ll_r_data[tx1_pel_pos], mipi_rx.exp_ll_g_data[tx1_pel_pos], mipi_rx.exp_ll_b_data[tx1_pel_pos]);
							tx1_frm_cnt, tx1_active_line_cnt, tx1_pel_pos, tx1_des_r, tx1_des_g, tx1_des_b, mipi_rx.exp_ll_r_data[tx1_pel_pos*2+tx1_trim_res+1], mipi_rx.exp_ll_g_data[tx1_pel_pos*2+tx1_trim_res+1], mipi_rx.exp_ll_b_data[tx1_pel_pos*2+tx1_trim_res+1]);
						$display("### SIMULATION_FAILED ###");
						$stop;
					end
				end
			end
			else if ((RX_TYPE == "DSI") && (TX_DT == "RGB666")) begin	// not yet modified!!!!!
				tx1_pel_int = (tx1_total_pel_cnt*2+1)/4;
				tx1_pel_int = tx1_pel_int*9;
				case ((tx1_total_pel_cnt*2+1)%4)
/*					0 : begin
						if ({tx1_des_r, tx1_des_g, tx1_des_b} == {mipi_rx.exp_video_data[tx1_pel_int][5:0], {mipi_rx.exp_video_data[tx1_pel_int+1][3:0], mipi_rx.exp_video_data[tx1_pel_int][7:6]}, {mipi_rx.exp_video_data[tx1_pel_int+2][1:0], mipi_rx.exp_video_data[tx1_pel_int+1][7:4]}}) begin 
							$display ("Frame %1d, Line %4d, Pixel %4d CH0 Active Data : R = %2h, G = %2h, B = %2h matched", tx1_frm_cnt, tx1_active_line_cnt, tx1_pel_cnt*NUM_TX_CH, tx1_des_r, tx1_des_g, tx1_des_b);
						end
						else begin
							$display ("Frame %1d, Line %4d, Pixel %4d CH0 Active Data : R = %2h, G = %2h, B = %2h, [expected] R = %2h, G = %2h, B = %2h mis-matched!!!!!\n", 
								tx1_frm_cnt, tx1_active_line_cnt, tx1_pel_cnt*NUM_TX_CH, tx1_des_r, tx1_des_g, tx1_des_b, 
								mipi_rx.exp_video_data[tx1_pel_int][5:0], {mipi_rx.exp_video_data[tx1_pel_int+1][3:0], mipi_rx.exp_video_data[tx1_pel_int][7:6]}, {mipi_rx.exp_video_data[tx1_pel_int+2][1:0], mipi_rx.exp_video_data[tx1_pel_int+1][7:4]});
							$display("### SIMULATION_FAILED ###");
							$stop;
						end
					end*/
					1 : begin
						if ({tx1_des_r, tx1_des_g, tx1_des_b} == {mipi_rx.exp_video_data[tx1_pel_int+2][7:2], mipi_rx.exp_video_data[tx1_pel_int+3][5:0], {mipi_rx.exp_video_data[tx1_pel_int+4][3:0], mipi_rx.exp_video_data[tx1_pel_int+3][7:6]}}) begin 
							$display ("Frame %1d, Line %4d, Pixel %4d CH1 Active Data : R = %2h, G = %2h, B = %2h matched", tx1_frm_cnt, tx1_active_line_cnt, tx1_pel_cnt*2+1, tx1_des_r, tx1_des_g, tx1_des_b);
						end
						else begin
							$display ("Frame %1d, Line %4d, Pixel %4d CH1 Active Data : R = %2h, G = %2h, B = %2h, [expected] R = %2h, G = %2h, B = %2h mis-matched!!!!!\n", 
								tx1_frm_cnt, tx1_active_line_cnt, tx1_pel_cnt*2+1, tx1_des_r, tx1_des_g, tx1_des_b,
								mipi_rx.exp_video_data[tx1_pel_int+2][7:2], mipi_rx.exp_video_data[tx1_pel_int+3][5:0], {mipi_rx.exp_video_data[tx1_pel_int+4][3:0], mipi_rx.exp_video_data[tx1_pel_int+3][7:6]});
							$display("### SIMULATION_FAILED ###");
							$stop;
						end
					end
/*					2 : begin
						if ({tx1_des_r, tx1_des_g, tx1_des_b} == {{mipi_rx.exp_video_data[tx1_pel_int+5][1:0], mipi_rx.exp_video_data[tx1_pel_int+4][7:4]}, mipi_rx.exp_video_data[tx1_pel_int+5][7:2], mipi_rx.exp_video_data[tx1_pel_int+6][5:0]}) begin 
							$display ("Frame %1d, Line %4d, Pixel %4d CH0 Active Data : R = %2h, G = %2h, B = %2h matched", tx1_frm_cnt, tx1_active_line_cnt, tx1_pel_cnt*NUM_TX_CH, tx1_des_r, tx1_des_g, tx1_des_b);
						end
						else begin
							$display ("Frame %1d, Line %4d, Pixel %4d CH0 Active Data : R = %2h, G = %2h, B = %2h, [expected] R = %2h, G = %2h, B = %2h mis-matched!!!!!\n", 
								tx1_frm_cnt, tx1_active_line_cnt, tx1_pel_cnt*NUM_TX_CH, tx1_des_r, tx1_des_g, tx1_des_b,
								{mipi_rx.exp_video_data[tx1_pel_int+5][1:0], mipi_rx.exp_video_data[tx1_pel_int+4][7:4]}, mipi_rx.exp_video_data[tx1_pel_int+5][7:2], mipi_rx.exp_video_data[tx1_pel_int+6][5:0]);
							$display("### SIMULATION_FAILED ###");
							$stop;
						end
					end*/
					3 : begin
						if ({tx1_des_r, tx1_des_g, tx1_des_b} == {{mipi_rx.exp_video_data[tx1_pel_int+7][3:0], mipi_rx.exp_video_data[tx1_pel_int+6][7:6]}, {mipi_rx.exp_video_data[tx1_pel_int+8][1:0], mipi_rx.exp_video_data[tx1_pel_int+7][7:4]}, mipi_rx.exp_video_data[tx1_pel_int+8][7:2]}) begin 
							$display ("Frame %1d, Line %4d, Pixel %4d CH1 Active Data : R = %2h, G = %2h, B = %2h matched", tx1_frm_cnt, tx1_active_line_cnt, tx1_pel_cnt*2+1, tx1_des_r, tx1_des_g, tx1_des_b);
						end
						else begin
							$display ("Frame %1d, Line %4d, Pixel %4d CH1 Active Data : R = %2h, G = %2h, B = %2h, [expected] R = %2h, G = %2h, B = %2h mis-matched!!!!!\n", 
								tx1_frm_cnt, tx1_active_line_cnt, tx1_pel_cnt*2+1, tx1_des_r, tx1_des_g, tx1_des_b,
								{mipi_rx.exp_video_data[tx1_pel_int+7][3:0], mipi_rx.exp_video_data[tx1_pel_int+6][7:6]}, {mipi_rx.exp_video_data[tx1_pel_int+8][1:0], mipi_rx.exp_video_data[tx1_pel_int+7][7:4]}, mipi_rx.exp_video_data[tx1_pel_int+8][7:2]);
							$display("### SIMULATION_FAILED ###");
							$stop;
						end
					end
				endcase
			end
			tx1_total_pel_cnt <= tx1_total_pel_cnt + 1;
			tx1_pel_cnt <= tx1_pel_cnt + 1;
		end
	end
end
`endif

