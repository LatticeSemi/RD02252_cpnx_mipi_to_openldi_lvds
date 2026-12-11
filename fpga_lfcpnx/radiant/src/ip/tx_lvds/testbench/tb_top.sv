// =========================================================================
// Filename: tb_top.v
// Copyright(c) 2020 Lattice Semiconductor Corporation. All rights reserved.
// =========================================================================
`ifndef __RTL_MODULE__TB_TOP__
`define __RTL_MODULE__TB_TOP__

`timescale 1 ps / 1fs
`include "lvds_data_monitor.sv"
`include "axi4lite_master.v"

module tb_top();	 

    `include "dut_params.v"
    `include "dut_defines.v"
    `include "tb_params.vh"

    reg reset_n;
    reg eclk_i;
    reg sync_clk_i;
    reg bit_clk = 0;
    reg test_mode_en;
    reg test_sel;
    reg mon_en = 0;

    parameter num_frames       = `NUM_FRAMES;    
    parameter total_line       = `TOTAL_LINE;
	parameter hfront_porch     = (AXI4S == "UVSI" && AXI4L == "ON")? H_FPORCH : `HFRONT_PORCH ;
	parameter hsync_pulse      = (AXI4S == "UVSI" && AXI4L == "ON")? H_SYNCWD : `HSYNC_PULSE  ;
	parameter hback_porch      = (AXI4S == "UVSI" && AXI4L == "ON")? H_BPORCH : `HBACK_PORCH  ;
	parameter vfront_porch     = (AXI4S == "UVSI" && AXI4L == "ON")? V_FPORCH : `VFRONT_PORCH ;
	parameter vsync_pulse      = (AXI4S == "UVSI" && AXI4L == "ON")? V_SYNCWD : `VSYNC_PULSE  ;
	parameter vback_porch      = (AXI4S == "UVSI" && AXI4L == "ON")? V_BPORCH : `VBACK_PORCH  ;
	parameter active_width     = ACT_WIDTH;
	parameter active_height    = ACT_HEIGHT;
    parameter wc               = `WC;
    parameter init_drive_delay = `INIT_DRIVE_DELAY;
    parameter debug_en         = 0; // enable debug messages
    parameter eclk_period      = (LVDS_ECLK_PRD*1000)/2.0;
    parameter pixclko_period   = eclk_period*3.5;
    parameter sync_clk_period  = (SYNC_CLK_PRD*1000)/2.0;
	parameter axi4l_period     = (1.0526*1000);
    parameter total_pix        =  (DATA_TYPE=="RGB888") ? wc/(3*NUM_TX_CH) : (DATA_TYPE=="RGB666") ? wc/((9/4)*NUM_TX_CH) : 0;
    parameter color_wd         = (DATA_TYPE=="RGB888") ? 8 : (DATA_TYPE=="RGB666") ? 6 : 0;
    localparam total_pixels    = total_pix*num_frames*total_line;
    localparam total_pixels_per_line = total_pix;

    integer line_cnt  = 0;
    integer frame_cnt = 0;
    integer pixel_cnt = 0;
    integer act_pix = total_pix;
    integer file_pxl_in0;
    integer file_pxl_in1;

    reg [31:0] log_out0 [total_pixels:1];
    reg [31:0] log_in0  [total_pixels:1];
    reg [31:0] log_out1 [total_pixels:1];
    reg [31:0] log_in1  [total_pixels:1];

    integer total_pixel_count=0, i;
    integer testfail_cnt=0, pix_count_tmp=0, line_count=1, frame_count=1;

    reg de_i;
    reg hsync_i;
    reg vsync_i;

    reg [NUM_TX_LANE*6-1:0] pix_data3_i;
    reg [NUM_TX_LANE*6-1:0] pix_data2_i;
    reg [NUM_TX_LANE*6-1:0] pix_data1_i;
    reg [NUM_TX_LANE*6-1:0] pix_data0_i;

    // for data check
    reg [NUM_TX_LANE*6-1:0] data_h[$];
    reg [NUM_TX_LANE*6-1:0] exp_data, act_data;
    int err_cnt = 0;

    reg [color_wd-1:0]  red0;
    reg [color_wd-1:0]  red1;
    reg [color_wd-1:0]  green0;
    reg [color_wd-1:0]  green1;
    reg [color_wd-1:0]  blue0;
    reg [color_wd-1:0]  blue1; 

    wire pix_clk_o;
    wire rdy_o;
    wire clk_ch0_p_o;
    wire clk_ch0_n_o;
    wire clk_ch1_p_o;
    wire clk_ch1_n_o;
    wire d0_ch0_p_o;
    wire d1_ch0_p_o;
    wire d2_ch0_p_o;
    wire d3_ch0_p_o;
    wire d0_ch1_p_o;
    wire d1_ch1_p_o;
    wire d2_ch1_p_o;
    wire d3_ch1_p_o;

    // AXI4-Stream Legacy Interface
    //`ifdef AXI4S_LEGACY_ENABLED
    reg [NUM_TX_LANE*6*NUM_PIX_TOTAL-1:0] axis_tdata_i;
    reg axis_tvalid_i;
    reg [2:0] axis_tuser_i;
    wire axis_tready_o;
    //`endif
	
	// UVS Interface
	//`ifdef UVSI_ENABLED
    reg [TD_WD_IN-1:0] axis_vid_tdata_i;
    reg axis_vid_tvalid_i;
    reg [1:0] axis_vid_tuser_i;
	reg axis_vid_tlast_i;
    wire axis_vid_tready_o;
	//`endif
	
	// Counters
	int uvsi_cnt_eol = 0;
	int pix_data_cntr = 0;
	int line_cnt_sof = 0;
	
	// AXI4-Lite
	wire        axil_clk_i;
	wire        axil_rst_n_i;
	
	wire        s_axil_awvalid_i;
	wire [31:0] s_axil_awaddr_i;
	wire        s_axil_awready_o;
	
	wire        s_axil_wvalid_i;
	wire [31:0] s_axil_wdata_i;
	wire [3:0]  s_axil_wstrb_i;
	wire        s_axil_wready_o;
	
	wire        s_axil_bready_i;
	wire        s_axil_bvalid_o;
	wire [1:0]  s_axil_bresp_o;
	
	wire        s_axil_arvalid_i;
	wire [31:0] s_axil_araddr_i;
	wire        s_axil_arready_o;
	
	wire        s_axil_rready_i;
	wire        s_axil_rvalid_o;
	wire [31:0] s_axil_rdata_o;
	wire [1:0]  s_axil_rresp_o;
	
	reg         axi4l_clk;
	reg         axi4l_rst;
	
	// Sends required values to AXI4-Lite
	reg [31:0]  tb2axil_awaddr_tb;
	reg [31:0]  tb2axil_wdata_tb;
	reg [31:0]  tb2axil_araddr_tb;
	wire [31:0] axil2tb_rdata_out_tb;
	reg i_axi4l_pwrite_en_r;
	reg i_axi4l_pread_en_r;
	wire i_axi4l_pwrite_en;
	wire i_axi4l_pread_en;
	
	reg [3:0] tb2axil_wstrb_tb;
	
    // wires connected to DUT
    wire  tstmode_en_i;
    wire  rst_n_i;

    // Input to DUT
    assign rst_n_i      = reset_n;
    assign tstmode_en_i = (DEBUG_ON=="ON") ? 1'b1 : 1'b0;
	//assign tstmode_en_i = 1'b0;

    // Tests
    `include "test_fpdlink_tx_back2back.vh"
    `include "test_fpdlink_tx_reset0.vh"
    `include "test_fpdlink_tx_reset1.vh"
    `include "test_fpdlink_tx_reset2.vh"  
    `include "test_fpdlink_tx_reset3.vh"
    `include "test_fpdlink_tx_reset4.vh"
    `include "test_fpdlink_tx_reset5.vh"

 `ifdef LAV_AT
    GSRA GSR_INST (
        .GSR_N(reset_n)
    );
  `else
    GSR GSR_INST (
        .GSR_N(reset_n),
        .CLK  (eclk_i )
    );
  `endif

    initial begin                       
        reset_n              = 1'b1;
        test_mode_en         = 1'b0;
        test_sel             = 1'b0;
        vsync_i              = 1'b0;
        hsync_i              = 1'b0;
        de_i                 = 1'b0;
        pix_data3_i          = 0;
        pix_data2_i          = 0;
        pix_data1_i          = 0;
        pix_data0_i          = 0;
        //`ifdef AXI4S_LEGACY_ENABLED
        axis_tdata_i         = 0;
        axis_tvalid_i        = 0;
        axis_tuser_i         = 0;
        //`endif
		//`ifdef UVSI_ENABLED
		axis_vid_tdata_i     = 0;
		axis_vid_tvalid_i    = 0;
		axis_vid_tuser_i[1]  = 0;
		axis_vid_tuser_i[0]  = 0;
		axis_vid_tlast_i     = 0;
		//`endif

        $display("%0t TEST START\n",$time);

        #(eclk_period*70)  reset_n = 1'b0; 
        #(eclk_period*100) reset_n = 1'b1;

        if (MISC_ON=="ON") begin
            @(posedge rdy_o);
        end
        else begin
            #init_drive_delay;
        end

        @(posedge pix_clk_o); 

    `ifdef RESET0
        test_fpdlink_tx_reset0;
    `elsif RESET1
        test_fpdlink_tx_reset1;
    `elsif RESET2
        test_fpdlink_tx_reset2;
    `elsif RESET3
        test_fpdlink_tx_reset3;
    `elsif RESET4
        test_fpdlink_tx_reset4;
    `elsif RESET5
        test_fpdlink_tx_reset5;
    `elsif REG_ACCESS
	  fork
	    begin
		  if (AXI4S == "OFF" && AXI4L == "ON") begin // Native with CSR access
		    read_write_reg_seq_native();
		  end
		end
	    begin
		  if (AXI4S == "UVSI" && AXI4L == "ON") begin // UVSI with CSR access
		     read_write_reg_seq_uvsi();
		  end
		end
        begin	
          test_fpdlink_tx_back2back;
		end
	  join
	`else
        test_fpdlink_tx_back2back;
    `endif

        #100000;
       if (DEBUG_ON != "ON") begin
            check_data; // skip checking of total pixel count and redundant data comparison
        end
        if(testfail_cnt == 0) begin
            $display(" Test fail count : %d   \n", testfail_cnt);
            $display("-----------------------------------------------------");
            $display("----------------- SIMULATION PASSED -----------------");
            $display("-----------------------------------------------------");
        end else begin
            $display(" ERROR: Test fail count : %d   \n", testfail_cnt);
            $display("-----------------------------------------------------");
            $display("!!!!!!!!!!!!!!!!! SIMULATION FAILED !!!!!!!!!!!!!!!!!");
            $display("-----------------------------------------------------");
        end

        $display("%0t TEST END.\n",$time);
        $display("%0t Simulation is done.\n",$time);
        $finish;
            
    end // end of initial statement

    task drive_hsync_vsync;
        input hsyn;
        input vsyn;
    
        begin
            `ifdef AXI4S_LEGACY_ENABLED
            axis_tuser_i[2] = vsyn;
            axis_tuser_i[1] = hsyn;
            axis_tuser_i[0] = 0;  //testing: axis_tuser[0] = 0. Equivalent to de.
            axis_tvalid_i   = 1;  //testing: tvalid should be 1 during blanking
			`elsif UVSI_ENABLED
            axis_vid_tuser_i[0] = 0;  //testing: START OF FRAME
			axis_vid_tuser_i[1] = 0;  //testing: INTERLACED - unused
			axis_vid_tlast_i    = 0;  //testing: END OF FRAME	
            `else
            vsync_i = vsyn;
            hsync_i = hsyn;
            de_i    = 0;
            `endif

            @(posedge pix_clk_o);
        end
    endtask

    task drive_pixel;
        input [NUM_TX_LANE*6-1:0] pix_data3_i;
        input [NUM_TX_LANE*6-1:0] pix_data2_i;
        input [NUM_TX_LANE*6-1:0] pix_data1_i;
        input [NUM_TX_LANE*6-1:0] pix_data0_i;

        begin
            `ifdef AXI4S_LEGACY_ENABLED
            axis_tvalid_i       = 1;
            axis_tuser_i[0]     = 1; //testing: equivalent to de.
            axis_tdata_i        = {pix_data3_i,pix_data2_i,pix_data1_i,pix_data0_i};
	    `elsif UVSI_ENABLED
            axis_vid_tvalid_i   = 1;
            axis_vid_tuser_i[0] = 1; //testing: START OF FRAME
            //axis_vid_tuser_i[1] = 0; //testing: Interlaced - unused 
            //axis_vid_tdata_i    = {pix_data3_i,pix_data2_i,pix_data1_i,pix_data0_i};
	    if (NUM_TX_LANE == 3) begin
                integer pix_idx;
                reg [NUM_TX_LANE*6-1:0] pix_data_arr [3:0];
                reg [TD_WD_IN-1:0] tdata_tmp;
                pix_data_arr[0] = pix_data0_i;
                pix_data_arr[1] = pix_data1_i;
                pix_data_arr[2] = pix_data2_i;
                pix_data_arr[3] = pix_data3_i;
                tdata_tmp = 'h0;
		//UCSIP-8990 Fix
		/*indexing limited to 2, since pix_data2_i and pix_data3_i
		  are not available from specs*/
		/*also would limit tdata_tmp to max of 48, since TD_WD_IN max
		  value is 48*/
                for (pix_idx = 0; pix_idx < 2; pix_idx = pix_idx + 1) begin
                    tdata_tmp[pix_idx*24+23 -: 6] = pix_data_arr[pix_idx][17:12];
                    tdata_tmp[pix_idx*24+17 -: 2] = 2'b00;
                    tdata_tmp[pix_idx*24+15 -: 6] = pix_data_arr[pix_idx][11:6];
                    tdata_tmp[pix_idx*24+9  -: 2] = 2'b00;
                    tdata_tmp[pix_idx*24+7  -: 6] = pix_data_arr[pix_idx][5:0];
                    tdata_tmp[pix_idx*24+1  -: 2] = 2'b00;
                end
                axis_vid_tdata_i = tdata_tmp;
            end 
            else begin
                axis_vid_tdata_i = {pix_data3_i, pix_data2_i, pix_data1_i, pix_data0_i};
            end
			axis_vid_tlast_i    = 1; //testing: END OF FRAME
			
			// assertion of SOF
			if (line_cnt_sof == 0 && pix_data_cntr == 0) begin
			  axis_vid_tuser_i[0] = 1; 
			//  repeat (act_pix-1) @(posedge pix_clk_o)
  			//    axis_vid_tuser_i[0] = 0; 
			end
			else begin
			  axis_vid_tuser_i[0] = 0; 
			end
			
			// assertion of END OF LINE
			if (uvsi_cnt_eol+2 == act_pix) begin
			  axis_vid_tlast_i = 1;
			  line_cnt_sof     = line_cnt_sof + 1; 
			end
			else begin
			  axis_vid_tlast_i = 0; 
			end 
			
			// deassertion of TVALID
			if (uvsi_cnt_eol+1 == act_pix) begin
			  axis_vid_tvalid_i = 0;
			end
			
            `else
            de_i        = 1;
            pix_data3_i = pix_data3_i;
            pix_data2_i = pix_data2_i;
            pix_data1_i = pix_data1_i;
            pix_data0_i = pix_data0_i;
            `endif

            @(posedge pix_clk_o);
			
			// counter for end of line //
			uvsi_cnt_eol = uvsi_cnt_eol + 1;
			if (uvsi_cnt_eol == act_pix) begin
			  uvsi_cnt_eol = 0;
			end
			
			// start of frame //
			if (line_cnt_sof%total_line == 0) begin
			  line_cnt_sof = 0;
			end
			
			// pixel counter //
			pix_data_cntr = pix_data_cntr + 1;
			if (pix_data_cntr ==  act_pix*total_line) begin  
			  pix_data_cntr = 0;  
			end
			
        end
    endtask

    //need to modify the task
    task check_data;
        begin
            total_pixel_count = I_lvds_mon.total_pixel_cnt;
			if (AXI4S!= "UVSI") begin
              $display("exp pixel count is %d and actual pixel count from monitor is %d",total_pixels,total_pixel_count);
            end
			
			if (AXI4S!= "UVSI") begin
            if ( total_pixels != total_pixel_count) begin 
                $display("---------------------------------------------");
                $display("*** E R R O R: Actual and Expected pixel counts are not equal***");
                $display("**** I N F O : Actual pixel Count is %0d", total_pixel_count);
                $display("**** I N F O : Expected pixel Count is %0d", total_pixels);
                $display("-----------------------------------------------------");
                $display("!!!!!!!!!!!!!!!!! SIMULATION FAILED !!!!!!!!!!!!!!!!!");
                $display("-----------------------------------------------------");
                testfail_cnt = testfail_cnt + 1;
            end
			end
            if(NUM_TX_CH==2) begin
                $readmemh("input_pix_data0.log", log_in0);     //chnged from hex to binary read by pavan
                $readmemh("output_pixel_data0.log", log_out0); //chnged from hex to binary read by pavan
                $readmemh("input_pix_data1.log", log_in1);     //chnged from hex to binary read by pavan
                $readmemh("output_pixel_data1.log", log_out1); //chnged from hex to binary read by pavan
            end
            else begin
                $readmemh("input_pix_data0.log", log_in0);     //chnged from hex to binary read by pavan
                $readmemh("output_pixel_data0.log", log_out0); //chnged from hex to binary read by pavan
            end
            if(NUM_TX_CH==2) begin 
                if (log_in0[1] === {32{1'bx}}) begin
                    $display("---------------------------------------------");
                    $display("---------------------------------------------");
                    $display("##### received_data0.log FILE IS EMPTY ##### ");
                    $display("---------------------------------------------");
                    $display("---------------------------------------------");
                    testfail_cnt = testfail_cnt + 1;
                end
                else begin
                    $display("---------------------------------------------");
                    $display("---------------------------------------------");
                    $display("##### DATA0 COMPARISON IS STARTED ##### ");
                    $display("---------------------------------------------");
                    $display("---------------------------------------------");
                end
                if (log_in1[1] === {32{1'bx}}) begin
                    $display("---------------------------------------------");
                    $display("---------------------------------------------");
                    $display("##### received_data1.log FILE IS EMPTY ##### ");
                    $display("---------------------------------------------");
                    $display("---------------------------------------------");
                    testfail_cnt = testfail_cnt + 1;
                end
                else begin
                    $display("---------------------------------------------");
                    $display("---------------------------------------------");
                    $display("##### DATA1 COMPARISON IS STARTED ##### ");
                    $display("---------------------------------------------");
                    $display("---------------------------------------------");
                end
            end
            else begin
                if (log_in0[1] === {32{1'bx}}) begin
                    $display("---------------------------------------------");
                    $display("---------------------------------------------");
                    $display("##### received_data0.log FILE IS EMPTY ##### ");
                    $display("---------------------------------------------");
                    $display("---------------------------------------------");
                    testfail_cnt = testfail_cnt + 1;
                end
                else begin
                    $display("---------------------------------------------");
                    $display("---------------------------------------------");
                    $display("##### DATA COMPARISON IS STARTED ##### ");
                    $display("---------------------------------------------");
                    $display("---------------------------------------------");
                end
            end
            i = 1;
            repeat (total_pixel_count) begin
                pix_count_tmp=pix_count_tmp+1;
                if(pix_count_tmp==total_pixels_per_line) begin
                    line_count=line_count+1;
                    pix_count_tmp=0;
                end
                if(line_count==total_line) begin
                    frame_count=frame_count+1;
                    line_count=1;
                end
                if(NUM_TX_CH==2) begin
                    if (log_in0[i] !== log_out0[i]) begin
                    $display("%0dns ERROR : Expected and Received datas are not matching. Line %0d of array",$time, i);
                    $display("       Expected  %h", log_in0  [i]);
                    $display("       Received  %h", log_out0 [i]);
                    testfail_cnt = testfail_cnt + 1;
                    $display("Failed in %d pixel number , %d line number , %d frame number",pix_count_tmp,line_count,frame_count);
                    end  
                    if (log_in1[i] !== log_out1[i]) begin
                    $display("%0dns ERROR : Expected and Received datas are not matching. Line %0d of array",$time, i);
                    $display("       Expected  %h", log_in1  [i]);
                    $display("       Received  %h", log_out1 [i]);
                    testfail_cnt = testfail_cnt + 1;
                    $display("Failed in %d pixel number , %d line number , %d frame number",pix_count_tmp,line_count,frame_count);
                    end
                    i = i+1;
                end
                else begin
                    if (log_in0[i] !== log_out0[i]) begin
                    $display("%0dns ERROR : Expected and Received datas are not matching. Line %0d of array",$time, i);
                    $display("       Expected  %h", log_in0  [i]);
                    $display("       Received  %h", log_out0 [i]);
                    testfail_cnt = testfail_cnt + 1;
                    $display("Failed in %d pixel number , %d line number , %d frame number",pix_count_tmp,line_count,frame_count);
                    end  
                    i = i+1;
                end
            end
            if(frame_count==num_frames+1) begin
                    $display("data comparison ended");
            end
        end
    endtask

    task write_pix_data_to_file (input [1024*8-1:0] str_in, input [NUM_TX_LANE*6-1:0] data);
        integer filedesc;
        begin
            filedesc = $fopen(str_in,"a");
            if (debug_en) begin
        //    $display("%t Input  : write_pix_data_to_file : data = %6h", $time, data);
            end
            data_h.push_front(data);
            $fwrite(filedesc, "%6h\n", data);
            $fclose(filedesc);
        end
    endtask

    task write_to_file (input [1024*8-1:0] str_in, input [NUM_TX_LANE*6-1:0] data, input [15:0] pixcnt, input[15:0] lincnt, input [8:0] framecnt);
        integer filedesc;
        begin
            filedesc = $fopen(str_in,"a");
            if (debug_en) begin
                $display("%t Input  : write_to_file : FRAME: %2d | LINE: %4d | PIXEL: %4d | PIXEL_DATA: %6h", $time, framecnt, lincnt, pixcnt, data);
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


    initial begin
        forever begin
        @(posedge bit_clk);
        while (I_lvds_mon.data_h.size > 0) begin
  //          if (DEBUG_ON == "ON") begin
  //    if (DEBUG_ON != "ON" && tstmode_en_i == 1'b1) begin
        if (DEBUG_ON != "ON" && TEST_DATA != 0) begin
                exp_data = TEST_DATA;  	// TEST MODE DATA
            end else
            begin
                    exp_data = data_h.pop_back();
            end
                act_data = I_lvds_mon.data_h.pop_back();
                if (exp_data != act_data) begin
                    $display("%t : Data Error : exp_data = %6h, act_data = %6h", $realtime, exp_data, act_data);
                    err_cnt = err_cnt + 1;
                end else
                begin
                    if (debug_en) begin
                    $display("%t : Data Match : exp_data = %6h, act_data = %6h", $realtime, exp_data, act_data);
                    end
                end
            end
        end
    end

	// LVDS CLK
    initial begin
        @ (posedge clk_ch0_p_o);
        bit_clk = 1;
        forever begin
            #(pixclko_period/7) bit_clk = ~bit_clk;
        end
    end

	// ECLK
    initial begin
        eclk_i = 1;
        forever begin
            #eclk_period eclk_i = ~eclk_i;
        end
    end

	// SYNC CLK
    initial begin
        sync_clk_i = 1;
        forever begin
            #(sync_clk_period) sync_clk_i = ~sync_clk_i;
        end
    end

    `include "dut_inst.v"

    lvds_data_monitor #(
        .data_type      (DATA_TYPE      ),
        .num_tx_ch      (NUM_TX_CH      ),
        .num_tx_lane    (NUM_TX_LANE    ),
        .color_wd       (color_wd       ),
        .total_pix      (total_pix      ),
        .total_line     (total_line     ),
        .num_frames     (num_frames     ),
        .pixclko_period (pixclko_period ),
        .debug_en       (debug_en       )
    ) I_lvds_mon (
        .pix_clk     (clk_ch0_p_o),
        .d0_ch0_p    (d0_ch0_p_o ),
        .d1_ch0_p    (d1_ch0_p_o ),
        .d2_ch0_p    (d2_ch0_p_o ),
        .d3_ch0_p    (d3_ch0_p_o ),
        .d0_ch1_p    (d0_ch1_p_o ),
        .d1_ch1_p    (d1_ch1_p_o ),
        .d2_ch1_p    (d2_ch1_p_o ),
        .d3_ch1_p    (d3_ch1_p_o ),
        .mon_en      (mon_en     )
    );


// -----------------------------------------------------------------------------
// AXI4-Lite
// -----------------------------------------------------------------------------

// AXI4-Lite clock
  initial begin
    axi4l_clk = 1;
      forever begin
  	   #(axi4l_period) axi4l_clk = ~axi4l_clk;
      end
  end

// AXI4-Lite reset
  initial begin
    #10 axi4l_rst = 1'b1;
    #(axi4l_period*2) axi4l_rst = 1'b0;
    #(axi4l_period) axi4l_rst = 1'b1;
  end
   
  assign axil_clk_i   = axi4l_clk;
  assign axil_rst_n_i = axi4l_rst;
  assign i_axi4l_pwrite_en = i_axi4l_pwrite_en_r;
  assign i_axi4l_pread_en  = i_axi4l_pread_en_r;
    
  initial begin
    i_axi4l_pwrite_en_r = 0;
    i_axi4l_pread_en_r  = 0;
    tb2axil_awaddr_tb = 0;
    tb2axil_wdata_tb = 0;
    tb2axil_araddr_tb = 0;
    tb2axil_wstrb_tb = 4'b0000;
  end

if (AXI4L == "ON") begin
  axi4lite_master axi4lite_master_inst (
    .i_clk               (axil_clk_i          ),
	.i_rst_n             (axil_rst_n_i        ),
	.axil_awready_i      (s_axil_awready_o    ),
	.axil_awvalid_o      (s_axil_awvalid_i    ),
	.axil_awaddr_o       (s_axil_awaddr_i     ),
	.axil_wready_i       (s_axil_wready_o     ),
	.axil_wvalid_o       (s_axil_wvalid_i     ),
	.axil_wdata_o        (s_axil_wdata_i      ),
	.axil_wstrb_o        (s_axil_wstrb_i      ),
	.axil_bready_o       (s_axil_bready_i     ),
	.axil_bvalid_i       (s_axil_bvalid_o     ),
	.axil_bresp_i        (s_axil_bresp_o      ),
	.axil_arready_i      (s_axil_arready_o    ),
	.axil_arvalid_o      (s_axil_arvalid_i    ),
	.axil_araddr_o       (s_axil_araddr_i     ),
	.axil_rready_o       (s_axil_rready_i     ),
	.axil_rvalid_i       (s_axil_rvalid_o     ),
	.axil_rdata_i        (s_axil_rdata_o      ),
	.axil_rresp_i        (s_axil_rresp_o      ),
	.tb2axil_awaddr      (tb2axil_awaddr_tb   ),
	.tb2axil_wdata       (tb2axil_wdata_tb    ),
	.tb2axil_araddr      (tb2axil_araddr_tb   ),
	.axil2tb_rdata_out   (axil2tb_rdata_out_tb),
	.axi4l_pwrite_en     (i_axi4l_pwrite_en   ),
	.axi4l_pread_en      (i_axi4l_pread_en    ),
	.tb2axil_wstrb       (tb2axil_wstrb_tb    )
  );
end  

// AXI4-Lite Read and Write Register Sequence //

// Register Access Test For Native Interface //
task read_write_reg_seq_native;

  reg [31:0] m_addr_32b;  // Register for address
  reg [31:0] m_wdata_32b; // Register for data

  begin
    m_addr_32b  = 0;
	m_wdata_32b = 0;
	
	// Write to CFG_REG register
	m_addr_32b  = 32'h0000;       // Reg address
	m_wdata_32b = 32'hFFFFFFFF;   // Reg data
	
	axi4l_write(m_addr_32b,m_wdata_32b);
	axi4l_read(m_addr_32b,m_wdata_32b);
	
	@(posedge s_axil_rvalid_o); 
      if (s_axil_rresp_o != 2'b00) begin
        $display("MSG :: @%0dns [ERROR] CFG_REG write and read transaction is not successful", $time);
      end
	
	// Write to TESTMODE_REG register
	m_addr_32b  = 32'h0004;       // Reg address
	m_wdata_32b = 32'hAAAAAAAA;   // Reg data
	
	axi4l_write(m_addr_32b,m_wdata_32b);
	axi4l_read(m_addr_32b,m_wdata_32b);
	
	@(posedge s_axil_rvalid_o); 
      if (s_axil_rresp_o != 2'b00) begin
        $display("MSG :: @%0dns [ERROR] TESTMODE_REG write and read transaction is not successful", $time);
      end
	
	// Write to MISC_REG register
	m_addr_32b  = 32'h0008;       // Reg address
	m_wdata_32b = 32'hBBBBBBBB;   // Reg data
	
	axi4l_write(m_addr_32b,m_wdata_32b);
	axi4l_read(m_addr_32b,m_wdata_32b);
	
	@(posedge s_axil_rvalid_o); 
      if (s_axil_rresp_o != 2'b00) begin
        $display("MSG :: @%0dns [ERROR] MISC_REG write and read transaction is not successful", $time);
      end
  end
endtask

// Register Access Test For UVSI //
task read_write_reg_seq_uvsi;

  reg [31:0] m_addr_32b;  // Register for address
  reg [31:0] m_wdata_32b; // Register for data

  begin
    m_addr_32b  = 0;
	m_wdata_32b = 0;
	
	// Write to CFG_REG register
	m_addr_32b  = 32'h0000;       // Reg address
	m_wdata_32b = 32'hFFFFFFFF;   // Reg data
	
	axi4l_write(m_addr_32b,m_wdata_32b);
	axi4l_read(m_addr_32b,m_wdata_32b);
	
	@(posedge s_axil_rvalid_o); 
      if (s_axil_rresp_o != 2'b00) begin
        $display("MSG :: @%0dns [ERROR] CFG_REG write and read transaction is not successful", $time);
      end
	
	// Write to TESTMODE_REG register
	m_addr_32b  = 32'h0004;       // Reg address
	m_wdata_32b = 32'hAAAAAAAA;   // Reg data
	
	axi4l_write(m_addr_32b,m_wdata_32b);
	axi4l_read(m_addr_32b,m_wdata_32b);
	
	@(posedge s_axil_rvalid_o); 
      if (s_axil_rresp_o != 2'b00) begin
        $display("MSG :: @%0dns [ERROR] TESTMODE_REG write and read transaction is not successful", $time);
      end
	
	// Write to MISC_REG register
	m_addr_32b  = 32'h0008;       // Reg address
	m_wdata_32b = 32'hBBBBBBBB;   // Reg data
	
	axi4l_write(m_addr_32b,m_wdata_32b);
	axi4l_read(m_addr_32b,m_wdata_32b);
	
	@(posedge s_axil_rvalid_o); 
      if (s_axil_rresp_o != 2'b00) begin
        $display("MSG :: @%0dns [ERROR] MISC_REG write and read transaction is not successful", $time);
      end
	
	// Write to ACT_WIDTH register
	m_addr_32b  = 32'h0200;       // Reg address
	m_wdata_32b = active_width;   // Reg data
	
	axi4l_write(m_addr_32b,m_wdata_32b);
	axi4l_read(m_addr_32b,m_wdata_32b);
	
	@(posedge s_axil_rvalid_o); 
      if (s_axil_rresp_o != 2'b00) begin
        $display("MSG :: @%0dns [ERROR] ACT_WIDTH write and read transaction is not successful", $time);
      end
	
	// Write to ACT_HEIGHT register
	m_addr_32b  = 32'h0204;       // Reg address
	m_wdata_32b = active_height;   // Reg data
	
	axi4l_write(m_addr_32b,m_wdata_32b);
	axi4l_read(m_addr_32b,m_wdata_32b);
	
	@(posedge s_axil_rvalid_o); 
      if (s_axil_rresp_o != 2'b00) begin
        $display("MSG :: @%0dns [ERROR] ACT_HEIGHT write and read transaction is not successful", $time);
      end
	
	// Write to H_FPORCH register
	m_addr_32b  = 32'h0208;       // Reg address
	m_wdata_32b = hfront_porch;   // Reg data
	
	axi4l_write(m_addr_32b,m_wdata_32b);
	axi4l_read(m_addr_32b,m_wdata_32b);
	
	@(posedge s_axil_rvalid_o); 
      if (s_axil_rresp_o != 2'b00) begin
        $display("MSG :: @%0dns [ERROR] H_FPORCH write and read transaction is not successful", $time);
      end
	
	// Write to H_SYNCWD register
	m_addr_32b  = 32'h020C;       // Reg address
	m_wdata_32b = hsync_pulse;   // Reg data
	
	axi4l_write(m_addr_32b,m_wdata_32b);
	axi4l_read(m_addr_32b,m_wdata_32b);
	
	@(posedge s_axil_rvalid_o); 
      if (s_axil_rresp_o != 2'b00) begin
        $display("MSG :: @%0dns [ERROR] H_SYNCWD write and read transaction is not successful", $time);
      end
	
	// Write to H_BPORCH register
	m_addr_32b  = 32'h0210;       // Reg address
	m_wdata_32b = hback_porch;   // Reg data
	
	axi4l_write(m_addr_32b,m_wdata_32b);
	axi4l_read(m_addr_32b,m_wdata_32b);
	
	@(posedge s_axil_rvalid_o); 
      if (s_axil_rresp_o != 2'b00) begin
        $display("MSG :: @%0dns [ERROR] H_BPORCH write and read transaction is not successful", $time);
      end
	
	// Write to V_FPORCH register
	m_addr_32b  = 32'h0214;       // Reg address
	m_wdata_32b = vfront_porch;   // Reg data
	
	axi4l_write(m_addr_32b,m_wdata_32b);
	axi4l_read(m_addr_32b,m_wdata_32b);
	
	@(posedge s_axil_rvalid_o); 
      if (s_axil_rresp_o != 2'b00) begin
        $display("MSG :: @%0dns [ERROR] V_FPORCH write and read transaction is not successful", $time);
      end

	// Write to v_SYNCWD register
	m_addr_32b  = 32'h0218;       // Reg address
	m_wdata_32b = vsync_pulse;  // Reg data
	
	axi4l_write(m_addr_32b,m_wdata_32b);
	axi4l_read(m_addr_32b,m_wdata_32b);
	
	@(posedge s_axil_rvalid_o); 
      if (s_axil_rresp_o != 2'b00) begin
        $display("MSG :: @%0dns [ERROR] v_SYNCWD write and read transaction is not successful", $time);
      end
	
	// Write to V_BPORCH register
	m_addr_32b  = 32'h021C;       // Reg address
	m_wdata_32b = vback_porch;   // Reg data
	
	axi4l_write(m_addr_32b,m_wdata_32b);
	axi4l_read(m_addr_32b,m_wdata_32b);
	
	@(posedge s_axil_rvalid_o); 
      if (s_axil_rresp_o != 2'b00) begin
        $display("MSG :: @%0dns [ERROR] V_BPORCH write and read transaction is not successful", $time);
      end
  end
endtask
// End of Register Access Test //

//----------------------------------------------------------------
// axi4l_write :Task to write register
//----------------------------------------------------------------
//           addr_32b  :Get the register address parameter 
//           wdata_32b :Get the register write data parameter 
//----------------------------------------------------------------
  task axi4l_write;
    input [31:0] addr_32b;
    input [31:0] data_32b;
    begin
      //@(posedge pclk_i);
      //if(axil_awready_o)begin
      i_axi4l_pwrite_en_r = 1'b1;
      tb2axil_awaddr_tb = addr_32b;
      //end
      //if(axil_wready_o)begin
      tb2axil_wstrb_tb  = 4'b1111;
      tb2axil_wdata_tb  = data_32b;
      @(posedge axil_clk_i);
      @(posedge axil_clk_i);
      i_axi4l_pwrite_en_r = 1'b0;
      //end
      //$display("[%0t] :: WRITE AXI4L  ::  addr %0d  data %0d",$time,tb2axil_awaddr_tb,tb2axil_wdata_tb);
      @(posedge axil_clk_i);
    end
  endtask

//-----------------------------------------------------------------
// axi4l_read :Task to read register
//-----------------------------------------------------------------
//           addr_32b  :Get the register address parameter 
//           wdata_32b :Get the register write data parameter 
//-----------------------------------------------------------------
  task axi4l_read;
    input  [31:0] addr_32b;
    output [31:0] data_32b;
    begin
      @(posedge axil_clk_i);
      i_axi4l_pread_en_r = 1'b1;
      tb2axil_araddr_tb = addr_32b;
      @(posedge axil_clk_i);
      i_axi4l_pread_en_r = 1'b0;
      @(posedge axil_clk_i);
      @(posedge axil_clk_i);
      @(posedge axil_clk_i);      
      data_32b          = axil2tb_rdata_out_tb;  
     // $display("[%0t]  :: READ AXI4L  ::  addr %0d  data %0d",$time,tb2axil_araddr_tb,axil2tb_rdata_out_tb);
    end
  endtask	

endmodule
`endif // __RTL_MODULE__TB_TOP__                            
