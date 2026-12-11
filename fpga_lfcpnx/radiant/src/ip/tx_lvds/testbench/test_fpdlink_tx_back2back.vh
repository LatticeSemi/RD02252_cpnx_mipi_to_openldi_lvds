// =========================================================================
// Filename: test_fpdlink_tx_back2back.v
// Copyright(c) 2020 Lattice Semiconductor Corporation. All rights reserved.
// =========================================================================

task test_fpdlink_tx_back2back;
begin

  mon_en = 1;
  if ((NUM_PIX_TOTAL==4) || (NUM_PIX_TOTAL==2 && NUM_TX_CH==2)) begin
    file_pxl_in1 = $fopen("input_pix_data1.log","w");
    $fclose(file_pxl_in1);
  end
  file_pxl_in0 = $fopen("input_pix_data0.log","w");
  $fclose(file_pxl_in0); 

  if (TX_GEAR==14) begin      
    act_pix = act_pix/2;                 
  end
  
  repeat (num_frames) begin
  
    frame_cnt = frame_cnt + 1;
    line_cnt  = 0;
    pixel_cnt = 0;
    
    repeat (vsync_pulse) begin
      repeat (hsync_pulse) begin
        //vsync = 1'b1;
        //hsync = 1'b1;
        drive_hsync_vsync(1,1);
        if (TX_GEAR==14) begin
          write_vh("input_data0.log",1,1);
          write_vh("input_data0.log",1,1);
        end
        else begin
          write_vh("input_data0.log",1,1);
        end
        if (NUM_TX_CH==2) begin
          if (TX_GEAR==14) begin
            write_vh("input_data1.log",1,1);
            write_vh("input_data1.log",1,1);
          end
          else begin
            write_vh("input_data1.log",1,1);
          end
        end
      end // hsync
    
      repeat (hback_porch+hfront_porch+act_pix) begin
        //vsync = 1'b1;
        //hsync = 1'b0;
        drive_hsync_vsync(0,1);
        if (TX_GEAR==14) begin
          write_vh("input_data0.log",1,0);
          write_vh("input_data0.log",1,0);
        end
        else begin
          write_vh("input_data0.log",1,0);
        end
        if (NUM_TX_CH==2) begin
          if (TX_GEAR==14) begin
            write_vh("input_data1.log",1,0);
            write_vh("input_data1.log",1,0);
          end
          else begin
            write_vh("input_data1.log",1,0);
          end
        end
      end
    end // repeat

    repeat (vback_porch) begin
      repeat (hsync_pulse) begin
        //vsync = 1'b0;
        //hsync = 1'b1;
        drive_hsync_vsync(1,0);
        if (TX_GEAR==14) begin
          write_vh("input_data0.log",0,1);
          write_vh("input_data0.log",0,1);
        end
        else begin
          write_vh("input_data0.log",0,1);
        end
        if (NUM_TX_CH==2) begin
          if (TX_GEAR==14) begin
            write_vh("input_data1.log",0,1);
            write_vh("input_data1.log",0,1);
          end
          else begin
            write_vh("input_data1.log",0,1);
          end
        end
      end

      repeat (hback_porch+hfront_porch+act_pix) begin
        //vsync = 1'b0;
        //hsync = 1'b0;
        drive_hsync_vsync(0,0);      
      end
    end   // vback

    repeat (total_line) begin
    
      line_cnt  = line_cnt + 1; 
      pixel_cnt = 0;           

      repeat (hsync_pulse) begin
        //vsync = 1'b0;
        //hsync = 1'b1;
        drive_hsync_vsync(1,0);
        if (TX_GEAR==14) begin
          write_vh("input_data0.log",0,1);
          write_vh("input_data0.log",0,1);
        end
        else begin
          write_vh("input_data0.log",0,1);
        end
        if (NUM_TX_CH==2) begin
          if (TX_GEAR==14) begin
            write_vh("input_data1.log",0,1);
            write_vh("input_data1.log",0,1);
          end
          else begin
            write_vh("input_data1.log",0,1);
          end
        end
      end // hsync
        
      repeat (hback_porch) begin
        //vsync = 1'b0;
        //hsync = 1'b0;
        drive_hsync_vsync(0,0);
      end
     
      repeat (act_pix) begin

        if (NUM_PIX_TOTAL==4) begin
          pix_data3_i = $random;
          pix_data2_i = $random;
          pix_data1_i = $random;
          pix_data0_i = $random;
          drive_pixel(pix_data3_i, pix_data2_i, pix_data1_i, pix_data0_i);
       
          pixel_cnt = pixel_cnt + 1; 
          if (AXI4S=="UVSI") begin
		    if (axis_vid_tready_o == 1 && axis_vid_tvalid_i == 1) begin
		      write_to_file("input_data0.log", pix_data0_i, pixel_cnt, line_cnt, frame_cnt);
              write_to_file("input_data1.log", pix_data1_i, pixel_cnt, line_cnt, frame_cnt);
		      write_pix_data_to_file("input_pix_data0.log",pix_data0_i);
		      write_pix_data_to_file("input_pix_data1.log",pix_data1_i);
			end
		  end
		  else begin
		      write_to_file("input_data0.log", pix_data0_i, pixel_cnt, line_cnt, frame_cnt);
              write_to_file("input_data1.log", pix_data1_i, pixel_cnt, line_cnt, frame_cnt);
		      write_pix_data_to_file("input_pix_data0.log",pix_data0_i);
		      write_pix_data_to_file("input_pix_data1.log",pix_data1_i);
		  end
          		  
		  pixel_cnt = pixel_cnt + 1; 
		  if (AXI4S=="UVSI") begin
		    if (axis_vid_tready_o == 1 && axis_vid_tvalid_i == 1) begin
              write_to_file("input_data0.log", pix_data2_i, pixel_cnt, line_cnt, frame_cnt);
              write_to_file("input_data1.log", pix_data3_i, pixel_cnt, line_cnt, frame_cnt);
		      write_pix_data_to_file("input_pix_data0.log",pix_data2_i);
		      write_pix_data_to_file("input_pix_data1.log",pix_data3_i);
			end
		  end
		  else begin
			write_to_file("input_data0.log", pix_data2_i, pixel_cnt, line_cnt, frame_cnt);
            write_to_file("input_data1.log", pix_data3_i, pixel_cnt, line_cnt, frame_cnt);
		    write_pix_data_to_file("input_pix_data0.log",pix_data2_i);
		    write_pix_data_to_file("input_pix_data1.log",pix_data3_i);
		  end
        end
        else if (NUM_PIX_TOTAL==2) begin   
          pix_data3_i = 0;
          pix_data2_i = 0;             
          pix_data0_i = $random;
          pix_data1_i = $random;  
          drive_pixel(pix_data3_i, pix_data2_i, pix_data1_i, pix_data0_i);

          if (NUM_TX_CH==1) begin
            pixel_cnt = pixel_cnt + 1; 
			if (AXI4S=="UVSI") begin
		      if (axis_vid_tready_o == 1 && axis_vid_tvalid_i == 1) begin			
                write_to_file("input_data0.log", pix_data0_i, pixel_cnt, line_cnt, frame_cnt);
			    write_pix_data_to_file("input_pix_data0.log",pix_data0_i);
			  end
			end
			else begin
			    write_to_file("input_data0.log", pix_data0_i, pixel_cnt, line_cnt, frame_cnt);
			    write_pix_data_to_file("input_pix_data0.log",pix_data0_i);
			end
			
            pixel_cnt = pixel_cnt + 1; 
			if (AXI4S=="UVSI") begin
		      if (axis_vid_tready_o == 1 && axis_vid_tvalid_i == 1) begin	
                write_to_file("input_data0.log", pix_data1_i, pixel_cnt, line_cnt, frame_cnt);
			    write_pix_data_to_file("input_pix_data0.log",pix_data1_i);
			  end
			end
			else begin
			    write_to_file("input_data0.log", pix_data1_i, pixel_cnt, line_cnt, frame_cnt);
			    write_pix_data_to_file("input_pix_data0.log",pix_data1_i);
			end
          end
          else if (NUM_TX_CH==2) begin
            pixel_cnt = pixel_cnt + 1; 
			if (AXI4S=="UVSI") begin
		      if (axis_vid_tready_o == 1 && axis_vid_tvalid_i == 1) begin	
                write_to_file("input_data0.log", pix_data0_i, pixel_cnt, line_cnt, frame_cnt);
                write_to_file("input_data1.log", pix_data1_i, pixel_cnt, line_cnt, frame_cnt);
			    write_pix_data_to_file("input_pix_data0.log",pix_data0_i);
			    write_pix_data_to_file("input_pix_data1.log",pix_data1_i);
			  end
			end
			else begin
                write_to_file("input_data0.log", pix_data0_i, pixel_cnt, line_cnt, frame_cnt);
                write_to_file("input_data1.log", pix_data1_i, pixel_cnt, line_cnt, frame_cnt);
			    write_pix_data_to_file("input_pix_data0.log",pix_data0_i);
			    write_pix_data_to_file("input_pix_data1.log",pix_data1_i);
			end
          end
        end
        else begin
          pix_data3_i = 0;
          pix_data2_i = 0;
          pix_data1_i = 0;
          pix_data0_i = $random;

          pixel_cnt = pixel_cnt + 1;
          drive_pixel(pix_data3_i, pix_data2_i, pix_data1_i, pix_data0_i);

	    if (AXI4S=="UVSI") begin
	      if (axis_vid_tready_o == 1 && axis_vid_tvalid_i == 1) begin	
            write_to_file("input_data0.log", pix_data0_i, pixel_cnt, line_cnt, frame_cnt);
		    write_pix_data_to_file("input_pix_data0.log",pix_data0_i);
		  end
		end
		else begin
		    write_to_file("input_data0.log", pix_data0_i, pixel_cnt, line_cnt, frame_cnt);
		    write_pix_data_to_file("input_pix_data0.log",pix_data0_i);
		end
        end 
      end

      repeat (hfront_porch) begin  
         //vsync = 1'b0;
         //hsync = 1'b0;
         drive_hsync_vsync(0,0);
      end
    end
        
    repeat (vfront_porch) begin
      repeat (hsync_pulse) begin
        //vsync = 1'b0;
        //hsync = 1'b1;
        drive_hsync_vsync(1,0); 
        if (TX_GEAR==14) begin
          write_vh("input_data0.log",0,1);
          write_vh("input_data0.log",0,1);
        end
        else begin
          write_vh("input_data0.log",0,1);
        end
        if (NUM_TX_CH==2) begin
          if (TX_GEAR==14) begin
            write_vh("input_data1.log",0,1);
            write_vh("input_data1.log",0,1);
          end
          else begin
            write_vh("input_data1.log",0,1);
          end
        end
      end
      repeat (hback_porch+hfront_porch+act_pix) begin
         //vsync = 1'b0;
         //hsync = 1'b0;
         drive_hsync_vsync(0,0);  
      end
    end
   end
end
endtask

