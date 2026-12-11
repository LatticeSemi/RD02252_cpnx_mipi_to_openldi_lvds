// =========================================================================
// Filename: test_fpdlink_tx_reset2.v
// Copyright(c) 2020 Lattice Semiconductor Corporation. All rights reserved.
// =========================================================================

task test_fpdlink_tx_reset2;

   begin

     if (TX_GEAR==14) begin     
        act_pix = act_pix/2;                 
     end

      repeat (1) begin

         repeat (vsync_pulse) begin
            repeat (hsync_pulse) begin
               //vsync = 1'b1;
               //hsync = 1'b1;
               drive_hsync_vsync(1,1);
            end
            repeat (hback_porch+hfront_porch+act_pix) begin
               //vsync = 1'b1;
               //hsync = 1'b0;
               drive_hsync_vsync(0,1);
            end
         end

         repeat (vback_porch) begin
            repeat (hsync_pulse) begin
               //vsync = 1'b0;
               //hsync = 1'b1;
               drive_hsync_vsync(1,0);            
            end
            repeat (hback_porch+hfront_porch+act_pix) begin
               //vsync = 1'b0;
               //hsync = 1'b0;
               drive_hsync_vsync(0,0);      
            end
         end   

         repeat (total_line) begin
    
            repeat (hsync_pulse) begin
               //vsync = 1'b0;
               //hsync = 1'b1;
               drive_hsync_vsync(1,0);
            end     
        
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
                 
              end
              else if (NUM_PIX_TOTAL==2) begin
                  pix_data3_i = 0;
                  pix_data2_i = 0;                  
                  pix_data0_i = $random;
                  pix_data1_i = $random;  
                  drive_pixel(pix_data3_i, pix_data2_i, pix_data1_i, pix_data0_i);
                 
              end
              else begin
                  pix_data3_i = 0;
                  pix_data2_i = 0;                  
                  pix_data1_i = 0;
                  pix_data0_i = $random;
                  drive_pixel(pix_data3_i, pix_data2_i, pix_data1_i, pix_data0_i);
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
            end
            repeat (hback_porch+hfront_porch+act_pix) begin
               //vsync = 1'b0;
               //hsync = 1'b0;
               drive_hsync_vsync(0,0);  
               
            end
         end
      end



      #(eclk_period*70)  reset_n = 1'b0; 

      if (NUM_PIX_TOTAL==4) begin
         pix_data3_i = 0;
         pix_data2_i = 0;
         pix_data1_i = 0;
         pix_data0_i = 0;
      end
      else if (NUM_PIX_TOTAL==2) begin
         pix_data1_i = 0;
         pix_data0_i = 0;
      end
      else begin
         pix_data0_i = 0;
      end

      vsync_i = 1'b0;
      hsync_i = 1'b0;
      de_i    = 1'b0;

      #(eclk_period*100) reset_n = 1'b1;


      if (MISC_ON=="ON") begin
         @(posedge rdy_o);
      end
      else begin
         #init_drive_delay;
      end
      @(posedge pix_clk_o);

      mon_en = 1;

      repeat (1) begin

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
            end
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
         end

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
         end   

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

            end     
        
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
                  write_to_file("input_data0.log", pix_data0_i, pixel_cnt, line_cnt, frame_cnt);
                  write_to_file("input_data1.log", pix_data1_i, pixel_cnt, line_cnt, frame_cnt);
				  write_pix_data_to_file("input_pix_data0.log",pix_data0_i);
				  write_pix_data_to_file("input_pix_data1.log",pix_data1_i);
                  pixel_cnt = pixel_cnt + 1; 
                  write_to_file("input_data0.log", pix_data2_i, pixel_cnt, line_cnt, frame_cnt);
                  write_to_file("input_data1.log", pix_data3_i, pixel_cnt, line_cnt, frame_cnt); 
				  write_pix_data_to_file("input_pix_data0.log",pix_data2_i);
				  write_pix_data_to_file("input_pix_data1.log",pix_data3_i);

                 
               end
               else if (NUM_PIX_TOTAL==2) begin
                  pix_data3_i = 0;
                  pix_data2_i = 0;                  
                  pix_data0_i = $random;
                  pix_data1_i = $random;  
                  drive_pixel(pix_data3_i, pix_data2_i, pix_data1_i, pix_data0_i);

                  if (NUM_TX_CH==1) begin
                     pixel_cnt = pixel_cnt + 1; 
                     write_to_file("input_data0.log", pix_data0_i, pixel_cnt, line_cnt, frame_cnt);
					 write_pix_data_to_file("input_pix_data0.log",pix_data0_i);
                     pixel_cnt = pixel_cnt + 1; 
                     write_to_file("input_data0.log", pix_data1_i, pixel_cnt, line_cnt, frame_cnt);  
					 write_pix_data_to_file("input_pix_data0.log",pix_data1_i);
                  end
                  if (NUM_TX_CH==2) begin
                     pixel_cnt = pixel_cnt + 1; 
                     write_to_file("input_data0.log", pix_data0_i, pixel_cnt, line_cnt, frame_cnt);
                     write_to_file("input_data1.log", pix_data1_i, pixel_cnt, line_cnt, frame_cnt);
					 write_pix_data_to_file("input_pix_data0.log",pix_data0_i);
					 write_pix_data_to_file("input_pix_data1.log",pix_data1_i);
                  end
               end
               else begin
                  pix_data3_i = 0;
                  pix_data2_i = 0;                  
                  pix_data1_i = 0;
                  pix_data0_i = $random;
                  pixel_cnt = pixel_cnt + 1;
                  drive_pixel(pix_data3_i, pix_data2_i, pix_data1_i, pix_data0_i);

                  write_to_file("input_data0.log", pix_data0_i, pixel_cnt, line_cnt, frame_cnt);
				  write_pix_data_to_file("input_pix_data0.log",pix_data0_i);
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

