`include "bus_driver.v"
`include "clk_driver.v"

module csi2_model#(
   parameter vc_mode              = "REPLACE",
   parameter clk_mode             = "HS_ONLY",
   parameter num_frames           = 2,
   parameter num_lines            = 2,
   parameter num_pixels           = 200,
   parameter num_payload           = 200,
   parameter active_dphy_lanes    = 4,
   parameter data_type            = 6'h2b,
   parameter raw_width            = 8,	// 8, 10, or 12
   parameter tx_pd_width          = 8,	// 8 or 6
   parameter bayer_pattern        = 2'b00,	// 00, 01, 10, or 11
   parameter frame_counter		  = "OFF",
   parameter frame_count_max      = 2,

   parameter dphy_clk_period      = 1683, 
   parameter t_lpx                = 68000,
   parameter t_clk_prepare        = 51000,
   parameter t_clk_zero           = 252503, 
   parameter t_clk_trail          = 62000,
   parameter t_clk_pre            = 30000,
   parameter t_clk_post           = 131000, //based from waveform

   parameter t_hs_prepare         = 55000,
   parameter t_hs_zero            = 103543, 
   parameter t_hs_trail           = 80000,
   parameter lps_gap              = 100000,
   parameter frame_gap            = 100000,
   parameter init_drive_delay     = 1000,
   parameter dphy_ch              = 0,
   parameter dphy_vc              = 0,
   parameter new_vc               = 0,	// added for VC aggregation
   parameter long_even_line_en    = 0,
   parameter ls_le_en             = 0,
   parameter fnum_embed           = "OFF",
   parameter fnum_max             = 3,	// 2 to 65536
   parameter debug                = 0
)(
   input refclk_i,
   input resetn,
//   input pll_lock,

   output clk_p_i,
   output clk_n_i,
   output cont_clk_p_i,
   output cont_clk_n_i,
   output [active_dphy_lanes-1:0] do_p_i,
   output [active_dphy_lanes-1:0] do_n_i
);

wire clk_p_w, clk_n_w;
reg cont_clk_p_r, cont_clk_n_r;

reg clk_en, cont_clk_en;
reg [3:0]  vc;
reg [5:0]  dt;
reg [15:0] wc;
reg [7:0]  ecc;
reg [15:0] chksum;
reg [15:0] cur_crc;
reg odd_even_line; 
reg long_even_line;
reg ls_le;
reg [15:0] lnum;

reg [15:0] fnum;
reg [15:0] frm_cnt=1;

reg dphy_start;
reg dphy_active;

integer i,j,k,l,m,n,p;
reg [7:0] data [3:0];

///// for expected data storage /////
reg [11:0] pointer;
reg [3:0] mod_vc;
reg [7:0] exp_data [0:4095];	// store expected data reflecting new VC

reg [7:0] byte [6:0];
reg [12:0] byte_pointer;
reg [12:0] vd_pointer;
reg [7:0] exp_video_data [0:8191];	// added for MIPI to LVDS check

/// additonal registers for RAW data handling ///
reg [11:0] line_cnt;
reg [raw_width-1:0] top_pd [0:8191];	// added for MIPI to LVDS check
reg [raw_width-1:0] center_pd [0:8191];	// added for MIPI to LVDS check
reg [raw_width-1:0] bottom_pd [0:8191];	// added for MIPI to LVDS check
reg [7:0] exp_r_data [0:8191];	// added for MIPI to LVDS check
reg [7:0] exp_g_data [0:8191];	// added for MIPI to LVDS check
reg [7:0] exp_b_data [0:8191];	// added for MIPI to LVDS check
reg [7:0] exp_ll_r_data [0:8191];	// added for MIPI to LVDS check, last line
reg [7:0] exp_ll_g_data [0:8191];	// added for MIPI to LVDS check, last line
reg [7:0] exp_ll_b_data [0:8191];	// added for MIPI to LVDS check, last line


wire [7:0] data0;
wire [7:0] data1;
wire [7:0] data2;
wire [7:0] data3;

clk_driver clk_drv();
bus_driver#(.ch(dphy_ch), .lane(0), .dphy_clk(dphy_clk_period)) bus_drv0(.clk_p_i(clk_p_w));
bus_driver#(.ch(dphy_ch), .lane(1), .dphy_clk(dphy_clk_period)) bus_drv1(.clk_p_i(clk_p_w));
bus_driver#(.ch(dphy_ch), .lane(2), .dphy_clk(dphy_clk_period)) bus_drv2(.clk_p_i(clk_p_w));
bus_driver#(.ch(dphy_ch), .lane(3), .dphy_clk(dphy_clk_period)) bus_drv3(.clk_p_i(clk_p_w));

assign clk_p_i = clk_p_w; 
assign clk_n_i = clk_n_w;
assign cont_clk_p_i = cont_clk_p_r;
assign cont_clk_n_i = cont_clk_n_r;
assign clk_p_w = clk_drv.clk_p_i;
assign clk_n_w = clk_drv.clk_n_i;
assign do_p_i[0] = bus_drv0.do_p_i;
assign do_n_i[0] = bus_drv0.do_n_i;
if (active_dphy_lanes > 1) begin
	assign do_p_i[1] = bus_drv1.do_p_i;
	assign do_n_i[1] = bus_drv1.do_n_i;
end
if (active_dphy_lanes == 4) begin
	assign do_p_i[2] = bus_drv2.do_p_i;
	assign do_n_i[2] = bus_drv2.do_n_i;
	assign do_p_i[3] = bus_drv3.do_p_i;
	assign do_n_i[3] = bus_drv3.do_n_i;
end

assign data0 = data[0];
assign data1 = data[1];
assign data2 = data[2];
assign data3 = data[3];

initial begin
	vc = dphy_vc;
	dt = data_type;
	wc = num_payload;
	if (fnum_embed == "ON") begin
		fnum = 1;
	end
	else begin
		fnum = 0;
	end
	chksum = 16'hffff;
	dphy_active = 0;
	cont_clk_p_r = 1;
	cont_clk_n_r = 1;
	long_even_line = long_even_line_en;
	ls_le = ls_le_en;
	data[0]  = 0;
	data[1]  = 0;
	data[2]  = 0;
	data[3]  = 0;

	pointer = 0;
	mod_vc = new_vc;

//      `ifndef RX_CLK_MODE_HS_ONLY
	if (clk_mode != "HS_ONLY") begin
		@(posedge dphy_active);
		$display("%t DPHY CSI-2 model activated\n", $time);
		#(init_drive_delay);
		$display("%t DPHY CSI-2 Initial Drive Delay ends...\n", $time);
	end
//      `endif

	fork
		begin
			drive_cont_clk;
		end
		begin

//            `ifdef RX_CLK_MODE_HS_ONLY
			if (clk_mode == "HS_ONLY") begin
				@(posedge dphy_active);
				$display("%t DPHY CSI-2 model activated\n", $time);

				#(init_drive_delay);
			end
//            `endif 

			repeat (num_frames) begin
				// FS
//            #lps_gap;
				$display("%t DPHY CSI-2 FS begins...\n", $time);
				drive_fs;
      
				odd_even_line = 0;
			   line_cnt = 0;	// added for RAW, MT	
               //Drive data
				repeat (num_lines) begin
					if (ls_le == 1) begin
						#lps_gap;
						drive_ls;
					end
					#lps_gap;
					if (long_even_line == 1) begin
						if (odd_even_line == 0) begin
							wc = num_payload;
						end
						else if (odd_even_line == 1) begin
							wc = num_payload*2;
						end
					end
					drive_data;

					if (ls_le == 1) begin
						#lps_gap;
						drive_le;
					end
					odd_even_line = ~odd_even_line;
			   		line_cnt = line_cnt + 1;	
				end
				//FE
				#lps_gap;
				drive_fe;
				$display("%t DPHY CSI-2 before frame gap\n", $time);
				#frame_gap;
				$display("%t DPHY CSI-2 after frame gap\n", $time);
            end
      
			#lps_gap;
			dphy_active = 0;
			if (clk_mode != "HS_ONLY") begin
				cont_clk_en = 0;
			end
//            cont_clk_en = 0;
		end
	join
end

initial begin
   clk_en = 0;
   cont_clk_en = 0;
end

task drive_cont_clk;
begin
   #1000;
   // HS-RQST
//   $display("%t DPHY CH %0d CLK CONT : Driving HS-CLK-RQST", $time, dphy_ch);
   $display("%t DPHY CLK CONT : Driving HS-CLK-RQST", $time);
   cont_clk_p_r = 0;
   cont_clk_n_r = 1;
   #t_lpx;

   // HS-Prpr
//   $display("%t DPHY CH %0d CLK CONT : Driving HS-Prpr", $time, dphy_ch);
   $display("%t DPHY CLK CONT : Driving HS-Prpr", $time);
   cont_clk_p_r = 0;
   cont_clk_n_r = 0;
   #t_clk_prepare;

   // HS-Go
//   $display("%t DPHY CH %0d CLK CONT : Driving HS-Go", $time, dphy_ch);
   $display("%t DPHY CLK CONT : Driving HS-Go", $time);
   cont_clk_p_r = 0;
   cont_clk_n_r = 1;
   #t_clk_zero;

   cont_clk_en = 1;
//   $display("%t DPHY CH %0d CLK CONT : Driving HS-0/HS-1", $time, dphy_ch);
   $display("%t DPHY CLK CONT : Driving HS-0/HS-1", $time);
   while (cont_clk_en) begin
      @(refclk_i);
      cont_clk_p_r = refclk_i;
      cont_clk_n_r = ~refclk_i;
   end

   // Trail HS-0
//   $display("%t DPHY CH %0d CLK CONT : Driving CLK-Trail", $time, dphy_ch);
   $display("%t DPHY CLK CONT : Driving CLK-Trail", $time);
   #t_clk_trail;

   // TX-Stop
//   $display("%t DPHY CH %0d CLK CONT : Driving CLK-Stop", $time, dphy_ch);
   $display("%t DPHY CLK CONT : Driving CLK-Stop", $time);
   clk_drv.drv_clk_st(1, 1);
end
endtask

task drive_clk;
begin 

   #1000;
   // HS-RQST
//   $display("%t DPHY CH %0d CLK : Driving HS-CLK-RQST", $time, dphy_ch);
   $display("%t DPHY CLK : Driving HS-CLK-RQST", $time);
   clk_drv.drv_clk_st(0, 1);
   #t_lpx;

   // HS-Prpr
//   $display("%t DPHY CH %0d CLK : Driving HS-Prpr", $time, dphy_ch);
   $display("%t DPHY CLK : Driving HS-Prpr", $time);
   clk_drv.drv_clk_st(0, 0);
   #t_clk_prepare;

   // HS-Go
//   $display("%t DPHY CH %0d CLK : Driving HS-Go", $time, dphy_ch);
   $display("%t DPHY CLK : Driving HS-Go", $time);
   clk_drv.drv_clk_st(0, 1);
   #t_clk_zero;

   clk_en = 1;
//   $display("%t DPHY CH %0d CLK : Driving HS-0/HS-1", $time, dphy_ch);
   $display("%t DPHY CLK : Driving HS-0/HS-1", $time);
   while (clk_en) begin
      @(refclk_i);
      clk_drv.drv_clk_st(refclk_i, ~refclk_i);
   end

   // Trail HS-0
//   $display("%t DPHY CH %0d CLK : Driving CLK-Trail", $time, dphy_ch);
   $display("%t DPHY CLK : Driving CLK-Trail", $time);
   #t_clk_trail;

   // TX-Stop
//   $display("%t DPHY CH %0d CLK : Driving CLK-Stop", $time, dphy_ch);
   $display("%t DPHY CLK : Driving CLK-Stop", $time);
   clk_drv.drv_clk_st(1, 1);

end
endtask

task drive_fs;
begin
   fork
      begin
         drive_clk;
      end
      begin
         pre_data;

         // FS packet
         data[0] = {vc[1:0], 6'h00};
         data[1] = fnum[7:0];
         data[2] = fnum[15:8];
         get_ecc({vc[3:2], data[2], data[1], data[0]}, data[3]);
         //data[3] = 8'h15;
		 
//         $display("%t DPHY CH %0d DATA : Driving FS", $time, dphy_ch);
         $display("%t DPHY DATA : Driving FS", $time);
         if (active_dphy_lanes == 1) begin
            for (i = 0 ; i < 4 ; i = i + 1) begin
//            	$display("%t DPHY CH %0d DATA : Driving data = %2h", $time, dphy_ch, data[i]);
            	$display("%t DPHY DATA : Driving data = %2h", $time, data[i]);
               bus_drv0.drive_datax(data[i]);
            end
         end else 
         if (active_dphy_lanes == 2) begin
            for (i = 0 ; i < 4 ; i = i + 2) begin
//            $display("%t DPHY CH %0d DATA : Driving data = %2h ", $time, dphy_ch, i, data[i]);
//            $display("%t DPHY [%0d] DATA : Driving data[%0d] = %0x", $time, dphy_ch, i+1, data[i+1]);
//            $display("%t DPHY CH %0d DATA : Driving data = %2h %2h", $time, dphy_ch, data[i], data[i+1]);
            $display("%t DPHY DATA : Driving data = %2h %2h", $time, data[i], data[i+1]);
               fork
                  bus_drv0.drive_datax(data[i]);
                  bus_drv1.drive_datax(data[i+1]);
               join
            end
         end else
         if (active_dphy_lanes == 4) begin
//            $display("%t DPHY CH %0d DATA : Driving data = %2h %2h %2h %2h", $time, dphy_ch, data[0], data[1], data[2], data[3]);
            $display("%t DPHY DATA : Driving data = %2h %2h %2h %2h", $time, data[0], data[1], data[2], data[3]);
            fork
               bus_drv0.drive_datax(data[0]);
               bus_drv1.drive_datax(data[1]);
               bus_drv2.drive_datax(data[2]);
               bus_drv3.drive_datax(data[3]);
            join
         end

		 /// make new FS packet using a new VC and store the result ///
		 if (vc_mode == "REPLACE") begin
			if (frame_counter == "ON") begin
		 		ph_replace(1, 1, {data[2], data[1], data[0]});
			end
			else begin
		 		ph_replace(1, 0, {data[2], data[1], data[0]});
			end
		 end
		 else begin
			if (frame_counter == "ON") begin
		 		ph_replace(0, 1, {data[2], data[1], data[0]});
			end
			else begin
		 		ph_replace(0, 0, {data[2], data[1], data[0]});
			end
		 end

         post_data;

         // reset line number
         lnum = 1;
      end
   join
end
endtask

task drive_ls;
begin
   fork
      begin
         drive_clk;
      end
      begin
         pre_data;

         // LS packet
         data[0] = {vc[1:0], 6'h02};
         data[1] = lnum[7:0];
         data[2] = lnum[15:8];
         get_ecc({vc[3:2], data[2], data[1], data[0]}, data[3]);

//         $display("%t DPHY CH %0d DATA : Driving LS", $time, dphy_ch);
         $display("%t DPHY DATA : Driving LS", $time);
         if (active_dphy_lanes == 1) begin
            for (i = 0 ; i < 4 ; i = i + 1) begin
//               $display("%t DPHY CH %0d DATA : Driving data = %2h", $time, dphy_ch, data[i]);
               $display("%t DPHY DATA : Driving data = %2h", $time, data[i]);
               bus_drv0.drive_datax(data[i]);
            end
         end else
         if (active_dphy_lanes == 2) begin
            for (i = 0 ; i < 4 ; i = i + 2) begin
//            $display("%t DPHY [%0d] DATA : Driving data[%0d] = %0x", $time, dphy_ch, i, data[i]);
//            $display("%t DPHY [%0d] DATA : Driving data[%0d] = %0x", $time, dphy_ch, i+1, data[i+1]);
//            $display("%t DPHY CH %0d DATA : Driving data = %2h %2h", $time, dphy_ch, data[i], data[i+1]);
            $display("%t DPHY DATA : Driving data = %2h %2h", $time, data[i], data[i+1]);
               fork
                  bus_drv0.drive_datax(data[i]);
                  bus_drv1.drive_datax(data[i+1]);
               join
            end
         end else
         if (active_dphy_lanes == 4) begin
//            $display("%t DPHY CH %0d DATA : Driving data = %2h %2h %2h %2h", $time, dphy_ch, data[0], data[1], data[2], data[3]);
            $display("%t DPHY DATA : Driving data = %2h %2h %2h %2h", $time, data[0], data[1], data[2], data[3]);
            fork
               bus_drv0.drive_datax(data[0]);
               bus_drv1.drive_datax(data[1]);
               bus_drv2.drive_datax(data[2]);
               bus_drv3.drive_datax(data[3]);
            join
         end

		 /// make new LS packet using a new VC and store the result ///
		 if (vc_mode == "REPLACE") begin
		 	ph_replace(1, 0, {data[2], data[1], data[0]});
		 end
		 else begin
		 	ph_replace(0, 0, {data[2], data[1], data[0]});
		 end

         post_data;

         // reset line number
         lnum = 1;
      end
   join
end
endtask

task drive_fe;
begin
   fork
      begin
         drive_clk;
      end
      begin
         pre_data;

         // FE packet
         data[0] = {vc[1:0], 6'h01};
         data[1] = fnum[7:0];
         data[2] = fnum[15:8];
         get_ecc({vc[3:2], data[2], data[1], data[0]}, data[3]);

//         $display("%t DPHY CH %0d DATA : Driving FE", $time, dphy_ch);
         $display("%t DPHY DATA : Driving FE", $time);
         if (active_dphy_lanes == 1) begin
            for (i = 0 ; i < 4 ; i = i + 1) begin
               bus_drv0.drive_datax(data[i]);
            end
         end else
         if (active_dphy_lanes == 2) begin
            for (i = 0 ; i < 4 ; i = i + 2) begin
               fork
                  bus_drv0.drive_datax(data[i]);
                  bus_drv1.drive_datax(data[i+1]);
               join
            end
         end else
         if (active_dphy_lanes == 4) begin
            fork
               bus_drv0.drive_datax(data[0]);
               bus_drv1.drive_datax(data[1]);
               bus_drv2.drive_datax(data[2]);
               bus_drv3.drive_datax(data[3]);
            join
         end

		 /// make new FE packet using a new VC and store the result ///
		 if (vc_mode == "REPLACE") begin
			if (frame_counter == "ON") begin
		 		ph_replace(1, 1, {data[2], data[1], data[0]});
			end
			else begin
		 		ph_replace(1, 0, {data[2], data[1], data[0]});
			end
		 end
		 else begin
			if (frame_counter == "ON") begin
		 		ph_replace(0, 1, {data[2], data[1], data[0]});
			end
			else begin
		 		ph_replace(0, 0, {data[2], data[1], data[0]});
			end
		 end

         post_data;
		 if (fnum_embed == "ON") begin
		 	if (fnum == fnum_max) begin
		 		fnum = 1;
		 	end
		 	else begin
         		fnum = fnum+1;
		 	end
		end
//		else begin
//         	fnum = fnum;
//		end

		 if (frame_counter == "ON") begin
		 	if (frm_cnt == frame_count_max) begin
		 		frm_cnt = 1;
		 	end
		 	else begin
         		frm_cnt = frm_cnt+1;
		 	end
		end
//		else begin
//         	frm_cnt = frm_cnt;
//		end



      end
   join

end
endtask

task drive_le;
begin
   fork
      begin
         drive_clk;
      end
      begin
         pre_data;

         // LE packet
         data[0] = {vc[1:0], 6'h03};
         data[1] = lnum[7:0];
         data[2] = lnum[15:0];
         get_ecc({vc[3:2], data[2], data[1], data[0]}, data[3]);

//         $display("%t DPHY CH %0d DATA : Driving LE", $time, dphy_ch);
         $display("%t DPHY DATA : Driving LE", $time);
         if (active_dphy_lanes == 1) begin
            for (i = 0 ; i < 4 ; i = i + 1) begin
               bus_drv0.drive_datax(data[i]);
            end
         end else
         if (active_dphy_lanes == 2) begin
            for (i = 0 ; i < 4 ; i = i + 2) begin
               fork
                  bus_drv0.drive_datax(data[i]);
                  bus_drv1.drive_datax(data[i+1]);
               join
            end
         end else
         if (active_dphy_lanes == 4) begin
            fork
               bus_drv0.drive_datax(data[0]);
               bus_drv1.drive_datax(data[1]);
               bus_drv2.drive_datax(data[2]);
               bus_drv3.drive_datax(data[3]);
            join
         end

		 /// make new LE packet using a new VC and store the result ///
		 if (vc_mode == "REPLACE") begin
		 	ph_replace(1, 0, {data[2], data[1], data[0]});
		 end
		 else begin
		 	ph_replace(0, 0, {data[2], data[1], data[0]});
		 end

         post_data;
         lnum = lnum + 1;
      end
   join

end
endtask

task drive_data;
begin
   fork
      begin
         drive_clk;
      end
      begin
         pre_data;

         //drive header
         data[0] = {vc[1:0], dt};
         data[1] = {wc[7:0]};
         data[2] = {wc[15:8]};
         get_ecc({vc[3:2], data[2], data[1], data[0]}, data[3]);

//         $display("%t DPHY CH %0d Driving Data header", $time, dphy_ch);
         $display("%t DPHY Driving Data header", $time);
         if (active_dphy_lanes == 1) begin
            for (i = 0 ; i < 4 ; i = i + 1) begin
//         		$display("%t DPHY CH %0d Driving Data header for data = %2h", $time, dphy_ch, data[i]);
         		$display("%t DPHY Driving Data header for data = %2h", $time, data[i]);
               bus_drv0.drive_datax(data[i]);
            end
         end else
         if (active_dphy_lanes == 2) begin
            for (i = 0 ; i < 4 ; i = i + 2) begin
//         $display("%t DPHY [%0d] Driving Data header for data[%0d] = %x", $time, dphy_ch, i, data[i]);
//         $display("%t DPHY [%0d] Driving Data header for data[%0d] = %x", $time, dphy_ch, i+1, data[i+1]);
//         		$display("%t DPHY CH %0d Driving Data header for data = %2h %2h", $time, dphy_ch, data[i], data[i+1]);
         		$display("%t DPHY Driving Data header for data = %2h %2h", $time, data[i], data[i+1]);
               fork
                  bus_drv0.drive_datax(data[i]);
                  bus_drv1.drive_datax(data[i+1]);
               join
            end
         end else
         if (active_dphy_lanes == 4) begin
//         	$display("%t DPHY CH %0d Driving Data header for data = %2h %2h %2h %2h", $time, dphy_ch, data[0], data[1], data[2], data[3]);
         	$display("%t DPHY Driving Data header for data = %2h %2h %2h %2h", $time, data[0], data[1], data[2], data[3]);
            fork
               bus_drv0.drive_datax(data[0]);
               bus_drv1.drive_datax(data[1]);
               bus_drv2.drive_datax(data[2]);
               bus_drv3.drive_datax(data[3]);
            join
         end

		 /// make new long packet using a new VC and store the result ///
		 if (vc_mode == "REPLACE") begin
		 	ph_replace(1, 0, {data[2], data[1], data[0]});
		 end
		 else begin
		 	ph_replace(0, 0, {data[2], data[1], data[0]});
		 end

         // reset crc value
         chksum = 16'hffff;

         // temporary alternating data 8'h0 and 8'hFF
         data[0] = 0;
         data[1] = 0;
         data[2] = 0;
         data[3] = 0;
         // random data packet

		 byte_pointer = 0;	// reset for every line
		 vd_pointer = 0;	// reset for every line

         repeat (wc/active_dphy_lanes) begin // use variable later

            
            for (i = 0; i < active_dphy_lanes; i = i + 1) begin
                if (debug == 0) begin
                  data[i] = $random;
                end else
                begin
                  data[i] = ~data[i];
                end
                compute_crc16(data[i]);
		 		/// store the data to be compared later ///
				if (data_type == 6'h24) begin	// RGB888
		 			exp_data[pointer] = data[i];
					pointer = (pointer + 1)%4096;
		 			exp_video_data[vd_pointer] = data[i];	// added for MIPI to LVDS check!!!!!
					vd_pointer = vd_pointer + 1;
				end
				else if (data_type == 6'h2A) begin	// RAW8
					top_pd[vd_pointer] = center_pd[vd_pointer];
					center_pd[vd_pointer] = bottom_pd[vd_pointer];
					bottom_pd[vd_pointer] = data[i];
					raw_to_rgb(line_cnt, vd_pointer);
					vd_pointer = vd_pointer + 1;
					if (vd_pointer == wc) begin
						raw_to_rgb(line_cnt, vd_pointer);
					end
					if ((vd_pointer == wc) & (line_cnt == num_lines-1)) begin
						for (p=0; p<wc+1; p=p+1) begin
							top_pd[p] = center_pd[p];
							center_pd[p] = bottom_pd[p];
//							bottom_pd[vd_pointer] = data[i];
							raw_to_rgb(line_cnt+1, p);
						end
					end
				end
				else if (data_type == 6'h2B) begin	// RAW10
					if (byte_pointer%5 != 4) begin
						byte[0] = byte[1];
						byte[1] = byte[2];
						byte[2] = byte[3];
						byte[3] = data[i];
					end
					else if (byte_pointer%5 == 4) begin
						for (p=0; p<4; p=p+1) begin
							top_pd[vd_pointer+p] = center_pd[vd_pointer+p];
							center_pd[vd_pointer+p] = bottom_pd[vd_pointer+p];
							case (p)
								0 : bottom_pd[vd_pointer+p] = {byte[p], data[i][1:0]};
								1 : bottom_pd[vd_pointer+p] = {byte[p], data[i][3:2]};
								2 : bottom_pd[vd_pointer+p] = {byte[p], data[i][5:4]};
								3 : bottom_pd[vd_pointer+p] = {byte[p], data[i][7:6]};
							endcase
//							bottom_pd[vd_pointer+p] = {byte[p], data[i][(p*2+1):(p*2)]};
							raw_to_rgb(line_cnt, vd_pointer+p);
						end
						vd_pointer = vd_pointer + 4;
					end
					byte_pointer = byte_pointer + 1;
					if (byte_pointer == wc) begin
						raw_to_rgb(line_cnt, vd_pointer);
					end
					if ((byte_pointer == wc) & (line_cnt == num_lines-1)) begin
						for (p=0; p<wc+1; p=p+1) begin
							top_pd[p] = center_pd[p];
							center_pd[p] = bottom_pd[p];
//							bottom_pd[vd_pointer] = data[i];
							raw_to_rgb(line_cnt+1, p);
						end
					end
				end
				else if (data_type == 6'h2C) begin	// RAW12
					if (byte_pointer%3 != 2) begin
						byte[0] = byte[1];
						byte[1] = data[i];
					end
					else if (byte_pointer%3 == 2) begin
						for (p=0; p<2; p=p+1) begin
							top_pd[vd_pointer+p] = center_pd[vd_pointer+p];
							center_pd[vd_pointer+p] = bottom_pd[vd_pointer+p];
							case (p)
								0 : bottom_pd[vd_pointer+p] = {byte[p], data[i][3:0]};
								1 : bottom_pd[vd_pointer+p] = {byte[p], data[i][7:4]};
							endcase
						//	bottom_pd[vd_pointer+p] = {byte[p], data[i][(p*4+3):(p*4)]};
							raw_to_rgb(line_cnt, vd_pointer+p);
						end
						vd_pointer = vd_pointer + 2;
					end
					byte_pointer = byte_pointer + 1;
					if (byte_pointer == wc) begin
						raw_to_rgb(line_cnt, vd_pointer);
					end
					if ((byte_pointer == wc) & (line_cnt == num_lines-1)) begin
						for (p=0; p<wc+1; p=p+1) begin
							top_pd[p] = center_pd[p];
							center_pd[p] = bottom_pd[p];
//							bottom_pd[vd_pointer] = data[i];
							raw_to_rgb(line_cnt+1, p);
						end
					end
				end
				else if (data_type == 6'h2D) begin	// RAW14
					if (byte_pointer%7 != 6) begin
						byte[0] = byte[1];
						byte[1] = byte[2];
						byte[2] = byte[3];
						byte[3] = byte[4];
						byte[4] = byte[5];
						byte[5] = data[i];
					end
					else if (byte_pointer%7 == 6) begin
						for (p=0; p<4; p=p+1) begin
							top_pd[vd_pointer+p] = center_pd[vd_pointer+p];
							center_pd[vd_pointer+p] = bottom_pd[vd_pointer+p];
							case (p)
								0 : bottom_pd[vd_pointer+p] = {byte[p], byte[p + 4][5:0]};
								1 : bottom_pd[vd_pointer+p] = {byte[p], byte[p + 3][7:6], byte[p + 4][3:0]};
								2 : bottom_pd[vd_pointer+p] = {byte[p], byte[p + 3][7:4], data[i][1:0]};
								3 : bottom_pd[vd_pointer+p] = {byte[p], data[i][7:2]};
							endcase
//							bottom_pd[vd_pointer+p] = {byte[p], data[i][(p*2+1):(p*2)]};
							raw_to_rgb(line_cnt, vd_pointer+p);
						end
						vd_pointer = vd_pointer + 4;
					end
					byte_pointer = byte_pointer + 1;
					if (byte_pointer == wc) begin
						raw_to_rgb(line_cnt, vd_pointer);
					end
					if ((byte_pointer == wc) & (line_cnt == num_lines-1)) begin
						for (p=0; p<wc+1; p=p+1) begin
							top_pd[p] = center_pd[p];
							center_pd[p] = bottom_pd[p];
//							bottom_pd[vd_pointer] = data[i];
							raw_to_rgb(line_cnt+1, p);
						end
					end
				end
		 		///////////////////////////////////////////
            end

//            $display("%t DPHY CH %0d Driving Data", $time, dphy_ch);
            $display("%t DPHY Driving Data", $time);
            if (active_dphy_lanes == 1) begin
               for (i = 0 ; i < active_dphy_lanes ; i = i + 1) begin
                  bus_drv0.drive_datax(data[i]);
               end
            end else
            if (active_dphy_lanes == 2) begin
               for (i = 0 ; i < active_dphy_lanes ; i = i + 2) begin
                  fork
                     bus_drv0.drive_datax(data[i]);
                     bus_drv1.drive_datax(data[i+1]);
                  join
               end
            end else
            if (active_dphy_lanes == 4) begin
               fork
                  bus_drv0.drive_datax(data[0]);
                  bus_drv1.drive_datax(data[1]);
                  bus_drv2.drive_datax(data[2]);
                  bus_drv3.drive_datax(data[3]);
               join
            end
         end

		/// need to take care of the residual data if wc is not a multiple of lane count, MT ///
		if ((active_dphy_lanes == 2 && wc%2 != 0) || (active_dphy_lanes == 4 && wc%4 != 0)) begin	// mod = 1, 2, 3
			data[0] = $random;
			compute_crc16(data[0]);
		 	/// store the data to be compared later ///
		 	exp_data[pointer] = data[0];
			pointer = (pointer + 1)%4096;
		 	exp_video_data[vd_pointer] = data[0];	// added for MIPI to LVDS check!!!!!
			vd_pointer = vd_pointer + 1;
		 		///////////////////////////////////////////
			if (active_dphy_lanes == 4 && wc%4 != 1) begin	// mod = 2, 3
				data[1] = $random;
				compute_crc16(data[1]);
		 		/// store the data to be compared later ///
		 		exp_data[pointer] = data[1];
				pointer = (pointer + 1)%4096;
		 		exp_video_data[vd_pointer] = data[1];	// added for MIPI to LVDS check!!!!!
				vd_pointer = vd_pointer + 1;
		 		///////////////////////////////////////////
				if (active_dphy_lanes == 4 && wc%4 != 2) begin	// mod = 3
					data[2] = $random;
					compute_crc16(data[2]);
		 			/// store the data to be compared later ///
		 			exp_data[pointer] = data[2];
					pointer = (pointer + 1)%4096;
		 			exp_video_data[vd_pointer] = data[2];	// added for MIPI to LVDS check!!!!!
					vd_pointer = vd_pointer + 1;
		 		///////////////////////////////////////////
				end
			end
		end

		// drive crc data until end of packet
//		$display("%t DPHY CH %0d Driving CRC[15:8] = %0x; CRC[7:0] = %0x", $time, dphy_ch, chksum[15:8], chksum[7:0]);
		$display("%t DPHY Driving CRC[15:8] = %0x; CRC[7:0] = %0x", $time, chksum[15:8], chksum[7:0]);
		/// store the data to be compared later ///
		exp_data[pointer] = chksum[7:0];
		pointer = (pointer + 1)%4096;
		exp_data[pointer] = chksum[15:8];
		pointer = (pointer + 1)%4096;

         if (active_dphy_lanes == 1) begin
            bus_drv0.drive_datax(chksum[7:0]);
            bus_drv0.drive_datax(chksum[15:8]);
            bus_drv0.drv_trail;
         end else
         if (active_dphy_lanes == 2) begin
			if (wc%2 == 0) begin
            	fork
               		bus_drv0.drive_datax(chksum[7:0]);
               		bus_drv1.drive_datax(chksum[15:8]);
            	join
            	fork
               		bus_drv0.drv_trail;
               		bus_drv1.drv_trail;
            	join
			end
			else begin
            	fork
                    bus_drv0.drive_datax(data[0]);
               		bus_drv1.drive_datax(chksum[7:0]);
            	join
            	fork
               		bus_drv0.drive_datax(chksum[15:8]);
               		bus_drv1.drv_trail;
            	join
               	bus_drv0.drv_trail;
			end
		end else
		if (active_dphy_lanes == 4) begin
			if (wc%4 == 0) begin
            	fork
               		bus_drv0.drive_datax(chksum[7:0]);
               		bus_drv1.drive_datax(chksum[15:8]);
               		bus_drv2.drv_trail;
               		bus_drv3.drv_trail;
            	join
            	fork
               		bus_drv0.drv_trail;
               		bus_drv1.drv_trail;
            	join
			end
			else if (wc%4 == 1) begin
            	fork
                    bus_drv0.drive_datax(data[0]);
               		bus_drv1.drive_datax(chksum[7:0]);
               		bus_drv2.drive_datax(chksum[15:8]);
               		bus_drv3.drv_trail;
            	join
            	fork
               		bus_drv0.drv_trail;
               		bus_drv1.drv_trail;
               		bus_drv2.drv_trail;
            	join
			end
			else if (wc%4 == 2) begin
            	fork
                    bus_drv0.drive_datax(data[0]);
                    bus_drv1.drive_datax(data[1]);
               		bus_drv2.drive_datax(chksum[7:0]);
               		bus_drv3.drive_datax(chksum[15:8]);
            	join
            	fork
               		bus_drv0.drv_trail;
               		bus_drv1.drv_trail;
               		bus_drv2.drv_trail;
               		bus_drv3.drv_trail;
            	join
			end
			else if (wc%4 == 3) begin
            	fork
                    bus_drv0.drive_datax(data[0]);
                    bus_drv1.drive_datax(data[1]);
                    bus_drv2.drive_datax(data[2]);
               		bus_drv3.drive_datax(chksum[7:0]);
            	join
            	fork
               		bus_drv0.drive_datax(chksum[15:8]);
                    bus_drv1.drv_trail;
                    bus_drv2.drv_trail;
                    bus_drv3.drv_trail;
            	join
                bus_drv0.drv_trail;
			end
         end 

         //Start HS-trail --- This part is now included in the above to handle
		 //different data residual cases
/*
         fork
            bus_drv0.drv_trail;
            begin
               if (active_dphy_lanes == 2 || active_dphy_lanes == 4) begin
                  bus_drv1.drv_trail;
               end
            end
         join
*/

         #t_hs_trail;

         // HS-Stop
         //@(clk_p_i);
         fork
            bus_drv0.drv_stop;
            begin
               if (active_dphy_lanes == 2) begin
                  bus_drv1.drv_stop;
               end
            end
            begin
               if (active_dphy_lanes == 4) begin
                  fork
                     bus_drv1.drv_stop;
                     bus_drv2.drv_stop;
                     bus_drv3.drv_stop;
                  join
               end
            end
         join

         #t_clk_post;
         clk_en = 0;

      end
   join
end
endtask

reg [7:0]	new_ecc;

///// replace the original packet header with new one using new VC /////
task ph_replace(input vc_replace, input fc_replace, input [23:0] original);
	begin
		if ((vc_replace == 1) & (fc_replace == 0)) begin
	        get_ecc({mod_vc[3:2], original[23:8], mod_vc[1:0], original[5:0]}, new_ecc);
			exp_data[pointer] = {mod_vc[1:0], original[5:0]};
			exp_data[(pointer+1)%4096] = original[15:8];
			exp_data[(pointer+2)%4096] = original[23:16];
		end
		else if ((vc_replace == 1) & (fc_replace == 1)) begin
	        get_ecc({mod_vc[3:2], frm_cnt[15:0], mod_vc[1:0], original[5:0]}, new_ecc);
			exp_data[pointer] = {mod_vc[1:0], original[5:0]};
			exp_data[(pointer+1)%4096] = frm_cnt[7:0];
			exp_data[(pointer+2)%4096] = frm_cnt[15:8];
		end
		else if ((vc_replace == 0) & (fc_replace == 1)) begin
	        get_ecc({vc[3:2], frm_cnt[15:0], vc[1:0], original[5:0]}, new_ecc);
			exp_data[pointer] = {vc[1:0], original[5:0]};
			exp_data[(pointer+1)%4096] = frm_cnt[7:0];
			exp_data[(pointer+2)%4096] = frm_cnt[15:8];
		end
		else begin
	        get_ecc({vc[3:2], original[23:8], vc[1:0], original[5:0]}, new_ecc);
			exp_data[pointer] = {vc[1:0], original[5:0]};
			exp_data[(pointer+1)%4096] = original[15:8];
			exp_data[(pointer+2)%4096] = original[23:16];
		end
		exp_data[(pointer+3)%4096] = new_ecc;
		pointer = (pointer + 4)%4096;
	end
endtask



task compute_crc16(input [7:0] data);
begin
   for (n = 0; n < 8; n = n + 1) begin
     cur_crc = chksum;
     cur_crc[15] = data[n]^cur_crc[0];
     cur_crc[10] = cur_crc[11]^cur_crc[15];
     cur_crc[3]  = cur_crc[4]^cur_crc[15]; 
     chksum = chksum >> 1;
     chksum[15] = cur_crc[15];
     chksum[10] = cur_crc[10];
     chksum[3] = cur_crc[3];
   end
end
endtask

task pre_data;
begin
   @(posedge clk_en);

//   repeat (5) begin
//     @(posedge clk_p_i);
//   end

   #t_clk_pre;

   // HS-RQST
//   $display("%t DPHY CH %0d DATA : Driving HS-RQST", $time, dphy_ch);
   $display("%t DPHY DATA : Driving HS-RQST", $time);
    bus_drv0.drv_dat_st(0,1);
    if (active_dphy_lanes == 2) begin
    bus_drv1.drv_dat_st(0,1);
    end else
    if (active_dphy_lanes == 4) begin
    bus_drv1.drv_dat_st(0,1);
    bus_drv2.drv_dat_st(0,1);
    bus_drv3.drv_dat_st(0,1);
    end
   #t_lpx;

   // HS-Prpr
//   $display("%t DPHY CH %0d DATA : Driving HS-Prpr", $time, dphy_ch);
   $display("%t DPHY DATA : Driving HS-Prpr", $time);
    bus_drv0.drv_dat_st(0,0);
    if (active_dphy_lanes == 2) begin
    bus_drv1.drv_dat_st(0,0);
    end else
    if (active_dphy_lanes == 4) begin
    bus_drv1.drv_dat_st(0,0);
    bus_drv2.drv_dat_st(0,0);
    bus_drv3.drv_dat_st(0,0);
    end
   #t_hs_prepare;

   // HS-Go
//   $display("%t DPHY CH %0d CLK : Driving HS-Go", $time, dphy_ch);
   $display("%t DPHY CLK : Driving HS-Go", $time);
    bus_drv0.drv_dat_st(0,1);
    if (active_dphy_lanes == 2) begin
    bus_drv1.drv_dat_st(0,1);
    end else
    if (active_dphy_lanes == 4) begin
    bus_drv1.drv_dat_st(0,1);
    bus_drv2.drv_dat_st(0,1);
    bus_drv3.drv_dat_st(0,1);
    end
   #t_hs_zero;

   //sync with clock
//   @(clk_p_i);
   @(posedge clk_p_i);	// MT, make the 1st bit of B8 be always sampled by clk posedge 
   #1; // MT

   // HS-Sync
   // generate data
   for (i = 0; i < active_dphy_lanes; i = i + 1) begin
       data[i] = 8'hB8;
   end

//   $display("%t DPHY CH %0d CLK : Driving SYNC Data", $time, dphy_ch);
   $display("%t DPHY CLK : Driving SYNC Data", $time);
   if (active_dphy_lanes == 1) begin
       bus_drv0.drive_datax(data[0]);
   end else
   if (active_dphy_lanes == 2) begin
   fork
       bus_drv0.drive_datax(data[0]);
       bus_drv1.drive_datax(data[1]);
   join
   end else
   if (active_dphy_lanes == 4) begin
   fork
       bus_drv0.drive_datax(data[0]);
       bus_drv1.drive_datax(data[1]);
       bus_drv2.drive_datax(data[2]);
       bus_drv3.drive_datax(data[3]);
   join
   end
end
endtask

task post_data;
begin
   // HS-Trail
//   $display("%t DPHY CH %0d DATA : Driving HS-Trail", $time, dphy_ch);
   $display("%t DPHY DATA : Driving HS-Trail", $time);
   fork
         bus_drv0.drv_trail;
         begin
            if (active_dphy_lanes == 2) begin
               bus_drv1.drv_trail;
            end
         end
         begin
            if (active_dphy_lanes == 4) begin
               fork
                   bus_drv1.drv_trail;
                   bus_drv2.drv_trail;
                   bus_drv3.drv_trail;
               join
            end
         end
   join
   #t_hs_trail;

   // HS-Stop
//   $display("%t DPHY CH %0d DATA : Driving HS-Stop", $time, dphy_ch);
   $display("%t DPHY DATA : Driving HS-Stop", $time);
   fork
         bus_drv0.drv_stop;
         begin
             if (active_dphy_lanes == 2) begin
                 bus_drv1.drv_stop;
             end 
         end
         begin
             if (active_dphy_lanes == 4) begin
                fork
                    bus_drv1.drv_stop;
                    bus_drv2.drv_stop;
                    bus_drv3.drv_stop;
                join
             end
         end
   join

         #131000; // based from waveform
         clk_en = 0;
end
endtask

task get_ecc (input [25:0] d, output [7:0] ecc_val);
begin
  ecc_val[0] = d[0]^d[1]^d[2]^d[4]^d[5]^d[7]^d[10]^d[11]^d[13]^d[16]^d[20]^d[21]^d[22]^d[23]^d[24];
  ecc_val[1] = d[0]^d[1]^d[3]^d[4]^d[6]^d[8]^d[10]^d[12]^d[14]^d[17]^d[20]^d[21]^d[22]^d[23]^d[25];
  ecc_val[2] = d[0]^d[2]^d[3]^d[5]^d[6]^d[9]^d[11]^d[12]^d[15]^d[18]^d[20]^d[21]^d[22]^d[24]^d[25];
  ecc_val[3] = d[1]^d[2]^d[3]^d[7]^d[8]^d[9]^d[13]^d[14]^d[15]^d[19]^d[20]^d[21]^d[23]^d[24]^d[25];
  ecc_val[4] = d[4]^d[5]^d[6]^d[7]^d[8]^d[9]^d[16]^d[17]^d[18]^d[19]^d[20]^d[22]^d[23]^d[24]^d[25];
  ecc_val[5] = d[10]^d[11]^d[12]^d[13]^d[14]^d[15]^d[16]^d[17]^d[18]^d[19]^d[21]^d[22]^d[23]^d[24]^d[25];
  ecc_val[6] = d[24];
  ecc_val[7] = d[25];
end
endtask


task raw_to_rgb (input [11:0] v_ptr, input [12:0] h_ptr);	// for RGB888, need to modify if RGB666 is necessary
	reg [raw_width-1:0]	pd_tl, pd_tc, pd_tr, pd_cl, pd_c, pd_cr, pd_bl, pd_bc, pd_br;
	reg [raw_width:0]	center_extra;
	reg [raw_width+1:0]	sum2_lr_extra, sum2_tb_extra;
	reg [raw_width+2:0]	sum4_hv_extra, sum4_cr_extra;
	reg [tx_pd_width-1:0]	avg2_lr, avg2_tb, avg4_hv, avg4_cr, center;
begin
	if ((v_ptr > 0) & (h_ptr > 0)) begin
		// set the 3x3 locations which are (-1, -1) shift from the current pixel position
		pd_tl = ((v_ptr == 1) & (h_ptr == 1)) ? bottom_pd[h_ptr] : (v_ptr == 1) ? bottom_pd[h_ptr-2] : (h_ptr == 1) ? top_pd[h_ptr] : top_pd[h_ptr-2];
		pd_tc = (v_ptr == 1) ? bottom_pd[h_ptr-1] : top_pd[h_ptr-1];
//		pd_tr = ((v_ptr == 1) & (h_ptr == wc)) ? bottom_pd[h_ptr-2] : (v_ptr == 1) ? bottom_pd[h_ptr] : (h_ptr == wc) ? top_pd[h_ptr-2] : top_pd[h_ptr];
		pd_tr = ((v_ptr == 1) & (h_ptr == num_pixels)) ? bottom_pd[h_ptr-2] : (v_ptr == 1) ? bottom_pd[h_ptr] : (h_ptr == num_pixels) ? top_pd[h_ptr-2] : top_pd[h_ptr];
		pd_cl = (h_ptr == 1) ? center_pd[h_ptr] : center_pd[h_ptr-2];
		pd_c = center_pd[h_ptr-1];
//		pd_cr = (h_ptr == wc) ? center_pd[h_ptr-2] : center_pd[h_ptr];
		pd_cr = (h_ptr == num_pixels) ? center_pd[h_ptr-2] : center_pd[h_ptr];
		pd_bl = ((v_ptr == num_lines) & (h_ptr == 1)) ? top_pd[h_ptr] : (h_ptr == 1) ? bottom_pd[h_ptr] : (v_ptr == num_lines) ? top_pd[h_ptr-2] : bottom_pd[h_ptr-2];
		pd_bc = (v_ptr == num_lines) ? top_pd[h_ptr-1] : bottom_pd[h_ptr-1];
//		pd_br = ((v_ptr == num_lines) & (h_ptr == wc)) ? top_pd[h_ptr-2] : (h_ptr == wc) ? bottom_pd[h_ptr-2] : (v_ptr == num_lines) ? top_pd[h_ptr] : bottom_pd[h_ptr];
		pd_br = ((v_ptr == num_lines) & (h_ptr == num_pixels)) ? top_pd[h_ptr-2] : (h_ptr == num_pixels) ? bottom_pd[h_ptr-2] : (v_ptr == num_lines) ? top_pd[h_ptr] : bottom_pd[h_ptr];
		/// for debug
		if ((h_ptr == num_pixels) & (v_ptr == 1)) begin
			$display ("top right corner : pd_cr = %2h", pd_cr);
		end

		if (raw_width == 8) begin
			center = pd_c;
			avg2_lr = (pd_cl + pd_cr + 1)/2;
			avg2_tb = (pd_tc + pd_bc + 1)/2;
			avg4_hv = (pd_tc + pd_bc + pd_cl + pd_cr + 2)/4;
			avg4_cr = (pd_tl + pd_tr + pd_bl + pd_br + 2)/4;
		end
		else if (raw_width == 10) begin
			center_extra = (pd_c + 2); center = center_extra[raw_width] ? {tx_pd_width{1'b1}} : center_extra[raw_width-1:0] >> 2;
			sum2_lr_extra = (pd_cl + pd_cr + 4); avg2_lr = sum2_lr_extra[raw_width+1] ? {tx_pd_width{1'b1}} : sum2_lr_extra[raw_width:0] >> 3;
			sum2_tb_extra = (pd_tc + pd_bc + 4); avg2_tb = sum2_tb_extra[raw_width+1] ? {tx_pd_width{1'b1}} : sum2_tb_extra[raw_width:0] >> 3;
			sum4_hv_extra = (pd_tc + pd_bc + pd_cl + pd_cr + 8); avg4_hv = sum4_hv_extra[raw_width+2] ? {tx_pd_width{1'b1}} : sum4_hv_extra[raw_width+1:0] >> 4;
			sum4_cr_extra = (pd_tl + pd_tr + pd_bl + pd_br + 8); avg4_cr = sum4_cr_extra[raw_width+2] ? {tx_pd_width{1'b1}} : sum4_cr_extra[raw_width+1:0] >> 4;
		end
		else if (raw_width == 12) begin
			center_extra = (pd_c + 8); center = center_extra[raw_width] ? {tx_pd_width{1'b1}} : center_extra[raw_width-1:0] >> 4;
			sum2_lr_extra = (pd_cl + pd_cr + 16); avg2_lr = sum2_lr_extra[raw_width+1] ? {tx_pd_width{1'b1}} : sum2_lr_extra[raw_width:0] >> 5;
			sum2_tb_extra = (pd_tc + pd_bc + 16); avg2_tb = sum2_tb_extra[raw_width+1] ? {tx_pd_width{1'b1}} : sum2_tb_extra[raw_width:0] >> 5;
			sum4_hv_extra = (pd_tc + pd_bc + pd_cl + pd_cr + 32); avg4_hv = sum4_hv_extra[raw_width+2] ? {tx_pd_width{1'b1}} : sum4_hv_extra[raw_width+1:0] >> 6;
			sum4_cr_extra = (pd_tl + pd_tr + pd_bl + pd_br + 32); avg4_cr = sum4_cr_extra[raw_width+2] ? {tx_pd_width{1'b1}} : sum4_cr_extra[raw_width+1:0] >> 6;
		end
		else if (raw_width == 14) begin
			center_extra = (pd_c + 32); center = center_extra[raw_width] ? {tx_pd_width{1'b1}} : center_extra[raw_width-1:0] >> 6;
			sum2_lr_extra = (pd_cl + pd_cr + 64); avg2_lr = sum2_lr_extra[raw_width+1] ? {tx_pd_width{1'b1}} : sum2_lr_extra[raw_width:0] >> 7;
			sum2_tb_extra = (pd_tc + pd_bc + 64); avg2_tb = sum2_tb_extra[raw_width+1] ? {tx_pd_width{1'b1}} : sum2_tb_extra[raw_width:0] >> 7;
			sum4_hv_extra = (pd_tc + pd_bc + pd_cl + pd_cr + 128); avg4_hv = sum4_hv_extra[raw_width+2] ? {tx_pd_width{1'b1}} : sum4_hv_extra[raw_width+1:0] >> 8;
			sum4_cr_extra = (pd_tl + pd_tr + pd_bl + pd_br + 128); avg4_cr = sum4_cr_extra[raw_width+2] ? {tx_pd_width{1'b1}} : sum4_cr_extra[raw_width+1:0] >> 8;
		end
		
		if (v_ptr != num_lines) begin
			case ({bayer_pattern, ~h_ptr[0], ~v_ptr[0]})
				4'b00_00 : begin exp_r_data[h_ptr-1] = center;	exp_g_data[h_ptr-1] = avg4_hv;	exp_b_data[h_ptr-1] = avg4_cr;	end
				4'b00_10 : begin exp_r_data[h_ptr-1] = avg2_lr;	exp_g_data[h_ptr-1] = center;	exp_b_data[h_ptr-1] = avg2_tb;	end
				4'b00_01 : begin exp_r_data[h_ptr-1] = avg2_tb;	exp_g_data[h_ptr-1] = center;	exp_b_data[h_ptr-1] = avg2_lr;	end
				4'b00_11 : begin exp_r_data[h_ptr-1] = avg4_cr;	exp_g_data[h_ptr-1] = avg4_hv;	exp_b_data[h_ptr-1] = center;	end
				4'b01_00 : begin exp_r_data[h_ptr-1] = avg2_lr;	exp_g_data[h_ptr-1] = center;	exp_b_data[h_ptr-1] = avg2_tb;	end
				4'b01_10 : begin exp_r_data[h_ptr-1] = center;	exp_g_data[h_ptr-1] = avg4_hv;	exp_b_data[h_ptr-1] = avg4_cr;	end
				4'b01_01 : begin exp_r_data[h_ptr-1] = avg4_cr;	exp_g_data[h_ptr-1] = avg4_hv;	exp_b_data[h_ptr-1] = center;	end
				4'b01_11 : begin exp_r_data[h_ptr-1] = avg2_tb;	exp_g_data[h_ptr-1] = center;	exp_b_data[h_ptr-1] = avg2_lr;	end
				4'b10_00 : begin exp_r_data[h_ptr-1] = avg2_tb;	exp_g_data[h_ptr-1] = center;	exp_b_data[h_ptr-1] = avg2_lr;	end
				4'b10_10 : begin exp_r_data[h_ptr-1] = avg4_cr;	exp_g_data[h_ptr-1] = avg4_hv;	exp_b_data[h_ptr-1] = center;	end
				4'b10_01 : begin exp_r_data[h_ptr-1] = center;	exp_g_data[h_ptr-1] = avg4_hv;	exp_b_data[h_ptr-1] = avg4_cr;	end
				4'b10_11 : begin exp_r_data[h_ptr-1] = avg2_lr;	exp_g_data[h_ptr-1] = center;	exp_b_data[h_ptr-1] = avg2_tb;	end
				4'b11_00 : begin exp_r_data[h_ptr-1] = avg4_cr;	exp_g_data[h_ptr-1] = avg4_hv;	exp_b_data[h_ptr-1] = center;	end
				4'b11_10 : begin exp_r_data[h_ptr-1] = avg2_tb;	exp_g_data[h_ptr-1] = center;	exp_b_data[h_ptr-1] = avg2_lr;	end
				4'b11_01 : begin exp_r_data[h_ptr-1] = avg2_lr;	exp_g_data[h_ptr-1] = center;	exp_b_data[h_ptr-1] = avg2_tb;	end
				4'b11_11 : begin exp_r_data[h_ptr-1] = center;	exp_g_data[h_ptr-1] = avg4_hv;	exp_b_data[h_ptr-1] = avg4_cr;	end
			endcase
		end
		else begin	// additional line
			case ({bayer_pattern, ~h_ptr[0], ~v_ptr[0]})
				4'b00_00 : begin exp_ll_r_data[h_ptr-1] = center;	exp_ll_g_data[h_ptr-1] = avg4_hv;	exp_ll_b_data[h_ptr-1] = avg4_cr;	end
				4'b00_10 : begin exp_ll_r_data[h_ptr-1] = avg2_lr;	exp_ll_g_data[h_ptr-1] = center;	exp_ll_b_data[h_ptr-1] = avg2_tb;	end
				4'b00_01 : begin exp_ll_r_data[h_ptr-1] = avg2_tb;	exp_ll_g_data[h_ptr-1] = center;	exp_ll_b_data[h_ptr-1] = avg2_lr;	end
				4'b00_11 : begin exp_ll_r_data[h_ptr-1] = avg4_cr;	exp_ll_g_data[h_ptr-1] = avg4_hv;	exp_ll_b_data[h_ptr-1] = center;	end
				4'b01_00 : begin exp_ll_r_data[h_ptr-1] = avg2_lr;	exp_ll_g_data[h_ptr-1] = center;	exp_ll_b_data[h_ptr-1] = avg2_tb;	end
				4'b01_10 : begin exp_ll_r_data[h_ptr-1] = center;	exp_ll_g_data[h_ptr-1] = avg4_hv;	exp_ll_b_data[h_ptr-1] = avg4_cr;	end
				4'b01_01 : begin exp_ll_r_data[h_ptr-1] = avg4_cr;	exp_ll_g_data[h_ptr-1] = avg4_hv;	exp_ll_b_data[h_ptr-1] = center;	end
				4'b01_11 : begin exp_ll_r_data[h_ptr-1] = avg2_tb;	exp_ll_g_data[h_ptr-1] = center;	exp_ll_b_data[h_ptr-1] = avg2_lr;	end
				4'b10_00 : begin exp_ll_r_data[h_ptr-1] = avg2_tb;	exp_ll_g_data[h_ptr-1] = center;	exp_ll_b_data[h_ptr-1] = avg2_lr;	end
				4'b10_10 : begin exp_ll_r_data[h_ptr-1] = avg4_cr;	exp_ll_g_data[h_ptr-1] = avg4_hv;	exp_ll_b_data[h_ptr-1] = center;	end
				4'b10_01 : begin exp_ll_r_data[h_ptr-1] = center;	exp_ll_g_data[h_ptr-1] = avg4_hv;	exp_ll_b_data[h_ptr-1] = avg4_cr;	end
				4'b10_11 : begin exp_ll_r_data[h_ptr-1] = avg2_lr;	exp_ll_g_data[h_ptr-1] = center;	exp_ll_b_data[h_ptr-1] = avg2_tb;	end
				4'b11_00 : begin exp_ll_r_data[h_ptr-1] = avg4_cr;	exp_ll_g_data[h_ptr-1] = avg4_hv;	exp_ll_b_data[h_ptr-1] = center;	end
				4'b11_10 : begin exp_ll_r_data[h_ptr-1] = avg2_tb;	exp_ll_g_data[h_ptr-1] = center;	exp_ll_b_data[h_ptr-1] = avg2_lr;	end
				4'b11_01 : begin exp_ll_r_data[h_ptr-1] = avg2_lr;	exp_ll_g_data[h_ptr-1] = center;	exp_ll_b_data[h_ptr-1] = avg2_tb;	end
				4'b11_11 : begin exp_ll_r_data[h_ptr-1] = center;	exp_ll_g_data[h_ptr-1] = avg4_hv;	exp_ll_b_data[h_ptr-1] = avg4_cr;	end
			endcase
		end
	end
end
endtask

endmodule
