// =========================================================================
// Filename: lvds_data_monitor.v
// Copyright(c) 2020 Lattice Semiconductor Corporation. All rights reserved.
// =========================================================================

`timescale 1 ps / 1fs

module lvds_data_monitor #(
  parameter data_type      = "RGB888",
  parameter num_tx_ch      = 0,
  parameter num_tx_lane    = 0,
  parameter color_wd       = 0,
  parameter total_pix      = 1920,
  parameter total_line     = 1,
  parameter num_frames     = 1,
  parameter pixclko_period = 1,
  parameter debug_en       = 0
)(
  input pix_clk,
  input d0_ch0_p,
  input d1_ch0_p,
  input d2_ch0_p,
  input d3_ch0_p,
  input d0_ch1_p,
  input d1_ch1_p,
  input d2_ch1_p,
  input d3_ch1_p,
  input mon_en
);

  `include "dut_params.v"
  `include "tb_params.vh"

//   localparam bit_clkp = `SIP_PCLK/14;
  localparam bit_clkp = pixclko_period/7.0;

  integer frame_cnt = 1;
  integer line_cnt  = 1;
  integer pixel_cnt = 0;
  integer total_pixel_cnt = 0;

  reg [color_wd-1:0]  red0;
  reg [color_wd-1:0]  red1;
  reg [color_wd-1:0]  green0;
  reg [color_wd-1:0]  green1;
  reg [color_wd-1:0]  blue0;
  reg [color_wd-1:0]  blue1; 
  reg [num_tx_lane*6-1:0] pixdata0;
  reg [num_tx_lane*6-1:0] pixdata1;
  reg [num_tx_lane*6-1:0] data_h[$];

  reg vsync;
  reg hsync;
  reg de;
  reg bit_clk = 0;
  integer is_first = 0;
  integer file_pxl_out0;
  integer file_pxl_out1;

  initial begin
    if (num_tx_ch==2) begin
      file_pxl_out1=$fopen("output_pixel_data1.log","w");
      $fclose(file_pxl_out1);
    end
    file_pxl_out0 = $fopen("output_pixel_data0.log","w");
    $fclose(file_pxl_out0);
    detect_data;      
  end  

  initial begin
//    @ (posedge mon_en);
//    @ (posedge pix_clk);
    bit_clk = 0;
//    forever begin
//      #(bit_clkp) bit_clk = ~bit_clk;
//    end
  end

// Bit clock in synched with Pixel Clock
always begin
      @(posedge pix_clk);
      if (mon_en) begin
      repeat (6) begin
	    bit_clk = 1;
        #bit_clkp;
	    bit_clk = 0;
        #bit_clkp;
      end
	  bit_clk = 1;
      #bit_clkp;
	  bit_clk = 0;
    end
end

  task detect_data;
  begin
     
  forever begin
  @(posedge bit_clk);

  if (is_first == 0) begin
    @(posedge bit_clk);
    @(posedge bit_clk);
    is_first = 1;
  end 
  #1;

  if (data_type=="RGB666") begin
    if (num_tx_ch==1) begin
      green0[0] = d0_ch0_p;
      blue0[1]  = d1_ch0_p;
      de        = d2_ch0_p;
      
      @(posedge bit_clk);
      #1; 
      
      red0[5]   = d0_ch0_p;
      blue0[0]  = d1_ch0_p;
      vsync     = d2_ch0_p;
      @(posedge bit_clk);
      #1;  	  
      
      red0[4]   = d0_ch0_p;
      green0[5] = d1_ch0_p;
      hsync     = d2_ch0_p;
      @(posedge bit_clk);
      #1;  
      
      red0[3]   = d0_ch0_p;
      green0[4] = d1_ch0_p; 
      blue0[5]  = d2_ch0_p;
      @(posedge bit_clk);
      #1;   

      red0[2]   = d0_ch0_p;
      green0[3] = d1_ch0_p;
      blue0[4]  = d2_ch0_p;
      @(posedge bit_clk);
      #1;   

      red0[1]   = d0_ch0_p;
      green0[2] = d1_ch0_p;
      blue0[3]  = d2_ch0_p;
      @(posedge bit_clk);
      #1; 
      
      red0[0]   = d0_ch0_p;
      green0[1] = d1_ch0_p;
      blue0[2]  = d2_ch0_p;

      pixdata0 = {red0[5:0], green0[5:0], blue0[5:0]};

      if (vsync == 1 || hsync == 1) begin
         write_vh("pixel_out0.log", vsync, hsync);                      
      end

      if (de == 1) begin
		$display ($time, "\t de asserted" );    
        pixel_cnt = pixel_cnt + 1;
		total_pixel_cnt = total_pixel_cnt+1;
        write_to_file("pixel_out0.log", pixdata0, pixel_cnt, line_cnt, frame_cnt);
		write_pix_data_to_file("output_pixel_data0.log", pixdata0);

        if (pixel_cnt == (total_pix)) begin
          pixel_cnt = 0;
          line_cnt = line_cnt + 1;
        
          if (line_cnt == total_line + 1) begin
            line_cnt  = 1;
            frame_cnt = frame_cnt + 1;
        
             if (frame_cnt == frame_cnt + 1) begin
               frame_cnt = 1;
            end
          end
        end

      end
    end // Num tx ch 1
    else if (num_tx_ch==2) begin
      green0[0] = d0_ch0_p;
      blue0[1]  = d1_ch0_p;
      de        = d2_ch0_p;
      green1[0] = d0_ch1_p;
      blue1[1]  = d1_ch1_p;
      
      @(posedge bit_clk);
      #1;    
      
      red0[5]   = d0_ch0_p;
      blue0[0]  = d1_ch0_p;
      vsync     = d2_ch0_p;
      red1[5]   = d0_ch1_p;
      blue1[0]  = d1_ch1_p;

      @(posedge bit_clk);
      #1; 

      red0[4]   = d0_ch0_p;
      green0[5] = d1_ch0_p;
      hsync     = d2_ch0_p;
      red1[4]   = d0_ch1_p;
      green1[5] = d1_ch1_p;

      @(posedge bit_clk);
      #1; 

      red0[3]   = d0_ch0_p;
      green0[4] = d1_ch0_p; 
      blue0[5]  = d2_ch0_p;
      red1[3]   = d0_ch1_p;
      green1[4] = d1_ch1_p; 
      blue1[5]  = d2_ch1_p;             

      @(posedge bit_clk);
      #1; 

      red0[2]   = d0_ch0_p;
      green0[3] = d1_ch0_p;
      blue0[4]  = d2_ch0_p;
      red1[2]   = d0_ch1_p;
      green1[3] = d1_ch1_p;
      blue1[4]  = d2_ch1_p;

      @(posedge bit_clk);
      #1; 

      red0[1]   = d0_ch0_p;
      green0[2] = d1_ch0_p;
      blue0[3]  = d2_ch0_p;
      red1[1]   = d0_ch1_p;
      green1[2] = d1_ch1_p;
      blue1[3]  = d2_ch1_p;

      @(posedge bit_clk);
      #1;   
              
      red0[0]   = d0_ch0_p;
      green0[1] = d1_ch0_p;
      blue0[2]  = d2_ch0_p;
      red1[0]   = d0_ch1_p;
      green1[1] = d1_ch1_p;
      blue1[2]  = d2_ch1_p;

      pixdata0 = {red0[5:0], green0[5:0], blue0[5:0]};
      pixdata1 = {red1[5:0], green1[5:0], blue1[5:0]};

      if (vsync == 1 || hsync == 1) begin
         write_vh("pixel_out0.log", vsync, hsync);   
         write_vh("pixel_out1.log", vsync, hsync);                    
      end

      if (de == 1) begin
	  $display ($time, "\t de asserted" ) ;   
        pixel_cnt = pixel_cnt + 1;
		total_pixel_cnt = total_pixel_cnt+1;
        write_to_file("pixel_out0.log", pixdata0, pixel_cnt, line_cnt, frame_cnt);
        write_to_file("pixel_out1.log", pixdata1, pixel_cnt, line_cnt, frame_cnt);
		write_pix_data_to_file("output_pixel_data0.log", pixdata0);
        write_pix_data_to_file("output_pixel_data1.log", pixdata1);
        if (pixel_cnt == (total_pix)) begin
          pixel_cnt = 0;
          line_cnt = line_cnt + 1;
        
          if (line_cnt == total_line + 1) begin
            line_cnt  = 1;
            frame_cnt = frame_cnt + 1;
        
             if (frame_cnt == frame_cnt + 1) begin
               frame_cnt = 1;
            end
          end
        end

      end
    end
  end // RGB666
  else if (data_type=="RGB888") begin
    if (num_tx_ch==1) begin
      green0[0] = d0_ch0_p;
      blue0[1]  = d1_ch0_p;
      de        = d2_ch0_p;
      
      @(posedge bit_clk);
      #1;
      
      red0[5]   = d0_ch0_p;
      blue0[0]  = d1_ch0_p;
      vsync     = d2_ch0_p;
      blue0[7]  = d3_ch0_p;
      
      @(posedge bit_clk);
      #1; 
	  
      red0[4]   = d0_ch0_p;
      green0[5] = d1_ch0_p;
      hsync     = d2_ch0_p;
      blue0[6]  = d3_ch0_p;
      
      @(posedge bit_clk);
      #1; 
      
      red0[3]   = d0_ch0_p;
      green0[4] = d1_ch0_p; 
      blue0[5]  = d2_ch0_p;
      green0[7] = d3_ch0_p;
      @(posedge bit_clk);
      #1; 
      
      red0[2]   = d0_ch0_p;
      green0[3] = d1_ch0_p;
      blue0[4]  = d2_ch0_p;
      green0[6] = d3_ch0_p;
      @(posedge bit_clk);
      #1; 
      
      red0[1]   = d0_ch0_p;
      green0[2] = d1_ch0_p;
      blue0[3]  = d2_ch0_p;
      red0[7]   = d3_ch0_p;
      @(posedge bit_clk);
      #1;   
      
      red0[0]   = d0_ch0_p;
      green0[1] = d1_ch0_p;
      blue0[2]  = d2_ch0_p;
      red0[6]   = d3_ch0_p;
     
      if (FORMAT=="JEIDA") begin
        pixdata0 = {red0[5:0],red0[7:6], green0[5:0], green0[7:6], blue0[5:0], blue0[7:6]};
		$display ($time, "\t pixdata in JEIDA" ) ;
      end 
      else begin 
        pixdata0 = {red0[7:0], green0[7:0], blue0[7:0]};
		$display ($time, "\t pixdata in VESA" ) ;
      end

      if (vsync == 1 || hsync == 1) begin
         write_vh("pixel_out0.log", vsync, hsync);                      
      end

	    if (de == 1) begin
		  $display ($time, "\t de asserted" ) ;
          pixel_cnt = pixel_cnt + 1;
		  total_pixel_cnt = total_pixel_cnt+1;
          write_to_file("pixel_out0.log", pixdata0, pixel_cnt, line_cnt, frame_cnt);
		  write_pix_data_to_file("output_pixel_data0.log", pixdata0);
	    
          if (pixel_cnt == (total_pix)) begin
            pixel_cnt = 0;
            line_cnt = line_cnt + 1;
          
            if (line_cnt == total_line + 1) begin
              line_cnt  = 1;
              frame_cnt = frame_cnt + 1;
          
               if (frame_cnt == frame_cnt + 1) begin
                 frame_cnt = 1;
              end
            end
          end
        end
	  
    end // num tx ch 1
    else if (num_tx_ch==2) begin
      green0[0] = d0_ch0_p;
      blue0[1]  = d1_ch0_p;
      de        = d2_ch0_p;
      green1[0] = d0_ch1_p;
      blue1[1]  = d1_ch1_p;
      
      @(posedge bit_clk);
      #1;    

      red0[5]   = d0_ch0_p;
      blue0[0]  = d1_ch0_p;
      vsync     = d2_ch0_p;
      blue0[7]  = d3_ch0_p;
      red1[5]   = d0_ch1_p;
      blue1[0]  = d1_ch1_p;
      blue1[7]  = d3_ch1_p;

      @(posedge bit_clk);
      #1; 

      red0[4]   = d0_ch0_p;
      green0[5] = d1_ch0_p;
      hsync     = d2_ch0_p;
      blue0[6]  = d3_ch0_p;
      red1[4]   = d0_ch1_p;
      green1[5] = d1_ch1_p;
      blue1[6]  = d3_ch1_p;
      @(posedge bit_clk);
      #1; 

      red0[3]   = d0_ch0_p;
      green0[4] = d1_ch0_p; 
      blue0[5]  = d2_ch0_p;
      green0[7] = d3_ch0_p;
      red1[3]   = d0_ch1_p;
      green1[4] = d1_ch1_p; 
      blue1[5]  = d2_ch1_p;
      green1[7] = d3_ch1_p;             

      @(posedge bit_clk);
      #1; 

      red0[2]   = d0_ch0_p;
      green0[3] = d1_ch0_p;
      blue0[4]  = d2_ch0_p;
      green0[6] = d3_ch0_p;
      red1[2]   = d0_ch1_p;
      green1[3] = d1_ch1_p;
      blue1[4]  = d2_ch1_p;
      green1[6] = d3_ch1_p;

      @(posedge bit_clk);
      #1; 

      red0[1]   = d0_ch0_p;
      green0[2] = d1_ch0_p;
      blue0[3]  = d2_ch0_p;
      red0[7]   = d3_ch0_p;
      red1[1]   = d0_ch1_p;
      green1[2] = d1_ch1_p;
      blue1[3]  = d2_ch1_p;
      red1[7]   = d3_ch1_p;

      @(posedge bit_clk);
      #1;   
      
      red0[0]   = d0_ch0_p;
      green0[1] = d1_ch0_p;
      blue0[2]  = d2_ch0_p;
      red0[6]   = d3_ch0_p;
      red1[0]   = d0_ch1_p;
      green1[1] = d1_ch1_p;
      blue1[2]  = d2_ch1_p;
      red1[6]   = d3_ch1_p;

      if (FORMAT=="JEIDA") begin
        pixdata0 = {red0[5:0],red0[7:6], green0[5:0], green0[7:6], blue0[5:0], blue0[7:6]};
        pixdata1 = {red1[5:0],red1[7:6], green1[5:0], green1[7:6], blue1[5:0], blue1[7:6]};
		$display ($time, "\t pixdata in JEIDA" ) ;
      end 
      else begin
        pixdata0 = {red0[7:0], green0[7:0], blue0[7:0]};
        pixdata1 = {red1[7:0], green1[7:0], blue1[7:0]};
		$display ($time, "\t pixdata in VESA" ) ;
      end

      if (vsync == 1 || hsync == 1) begin
         write_vh("pixel_out0.log", vsync, hsync);   
         write_vh("pixel_out1.log", vsync, hsync);                    
      end

      if (de == 1) begin
	    $display ($time, "\t de asserted" ) ;
        pixel_cnt = pixel_cnt + 1;
		total_pixel_cnt = total_pixel_cnt+1;
        write_to_file("pixel_out0.log", pixdata0, pixel_cnt, line_cnt, frame_cnt);
        write_to_file("pixel_out1.log", pixdata1, pixel_cnt, line_cnt, frame_cnt);
		write_pix_data_to_file("output_pixel_data0.log", pixdata0);
        write_pix_data_to_file("output_pixel_data1.log", pixdata1);
        if (pixel_cnt == (total_pix)) begin
          pixel_cnt = 0;
          line_cnt = line_cnt + 1;
        
          if (line_cnt == total_line + 1) begin
            line_cnt  = 1;
            frame_cnt = frame_cnt + 1;
        
             if (frame_cnt == frame_cnt + 1) begin
               frame_cnt = 1;
             end
          end
        end
      end
    end
  end

  end // forever
end
endtask


task write_pix_data_to_file (input [1024*8-1:0] str_in, input [num_tx_lane*6-1:0] data);
    integer filedesc;
  begin
    filedesc = $fopen(str_in,"a");
    if (debug_en) begin
//       $display("%t Output : write_pix_data_to_file : data = %6h", $time, data);
    end
    data_h.push_front(data);
    $fwrite(filedesc, "%6h\n", data);
    $fclose(filedesc);
  end
  endtask

task write_to_file (input [1024*8-1:0] str_in, input [num_tx_lane*6-1:0] data, input [15:0] pixcnt, input[15:0] lincnt, input [8:0] framecnt);
  integer filedesc;
begin
  filedesc = $fopen(str_in,"a");
  if (debug_en) begin
    $display("%t Output : write_to_file : FRAME: %2d | LINE: %4d | PIXEL: %4d | PIXEL_DATA: %6h", $time, framecnt, lincnt, pixcnt, data);
  end
  $fwrite(filedesc, "FRAME: %2d | LINE: %4d | PIXEL: %4d | PIXEL_DATA: %6h\n", framecnt, lincnt, pixcnt, data);
  $fclose(filedesc);
end
endtask

task write_vh (input [1024*8-1:0] str_in, input vsyn, input hsyn);
   integer filedesc;
 begin
   filedesc = $fopen(str_in,"a");
   $fwrite(filedesc, "VSYNC: %1d | HSYNC: %1d\n", vsyn, hsyn);
   $fclose(filedesc);
 end
endtask

endmodule