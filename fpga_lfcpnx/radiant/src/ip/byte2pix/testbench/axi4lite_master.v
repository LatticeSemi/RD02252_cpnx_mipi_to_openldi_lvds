// =========================================================================
// Filename: axi4lite_master.v
// Copyright(c) 2020 Lattice Semiconductor Corporation. All rights reserved.
// =========================================================================
module axi4lite_master (
  i_clk,
  i_rst_n,
  
  // Address Write Channel
  axil_awready_i,
  axil_awvalid_o, 
  axil_awaddr_o,
  
  // Data Write Channel
  axil_wready_i,
  axil_wvalid_o,
  axil_wdata_o,
  axil_wstrb_o,
  
  // Write Response Channel
  axil_bready_o,
  axil_bvalid_i,
  axil_bresp_i,
  
  // Read Address Channel
  axil_arready_i,
  axil_arvalid_o,
  axil_araddr_o,
  
  // Read Data Channel
  axil_rready_o,
  axil_rvalid_i,
  axil_rdata_i,
  axil_rresp_i,
  
  // Sending inputs from tb to master which will be transfered to dut
  tb2axil_awaddr,
  tb2axil_wdata,
  tb2axil_araddr,
  axil2tb_rdata_out,
  axi4l_pwrite_en,
  axi4l_pread_en,
  tb2axil_wstrb
);

// Parameters declarations
parameter PBUS_WIDTH = 32; // Parameter bus width
parameter PADDR_WIDTH = 32; // Address width

input i_clk;
input i_rst_n;

// Address Write Channel
input                        axil_awready_i;
output reg                   axil_awvalid_o; 
output reg [PADDR_WIDTH-1:0] axil_awaddr_o;

// Data Write Channel 
input                        axil_wready_i;
output reg                   axil_wvalid_o;
output reg [PBUS_WIDTH-1:0]  axil_wdata_o;
output reg [3:0]             axil_wstrb_o;

// Write Response Channel
output reg                   axil_bready_o;
input                        axil_bvalid_i;
input [1:0]                  axil_bresp_i;

// Read Address Channel
input                        axil_arready_i;
output reg                   axil_arvalid_o;
output reg [PADDR_WIDTH-1:0] axil_araddr_o;

// Read Data Channel
output reg                   axil_rready_o;
input                        axil_rvalid_i;
input [PADDR_WIDTH-1:0]      axil_rdata_i;
input [1:0]                  axil_rresp_i;

// Sending inputs from tb to master
input      [31:0]            tb2axil_awaddr;
input      [31:0]            tb2axil_wdata;
input      [31:0]            tb2axil_araddr;
output reg [31:0]            axil2tb_rdata_out;
input                        axi4l_pwrite_en;
input                        axi4l_pread_en;
input      [3:0]             tb2axil_wstrb;

// Write Address Channel Master //
parameter [1:0] WA_IDLE_M  = 2'b00;
parameter [1:0] WA_VALID_M = 2'b01;
parameter [1:0] WA_WAIT_M  = 2'b10;

reg [1:0] WAState_M;
reg [1:0] WANext_state_M;

// Sequential block
always @ (posedge i_clk or negedge i_rst_n) begin
  if (i_rst_n == 1'b0) 
    WAState_M <= WA_IDLE_M;
  else
    WAState_M <= WANext_state_M;
end

always @ (*) begin
  case (WAState_M)
    WA_IDLE_M :
	  if (axi4l_pwrite_en)
	    WANext_state_M = WA_VALID_M;
	  else 
	    WANext_state_M = WA_IDLE_M;
    WA_VALID_M : 
	  if (axil_awready_i)
	    WANext_state_M = WA_IDLE_M;
	  else 
	    WANext_state_M = WA_VALID_M;
	default : WANext_state_M  = WA_IDLE_M;
  endcase // WAState_M
end

always @ (posedge i_clk or negedge i_rst_n) begin
  if (i_rst_n == 1'b0) begin
    axil_awvalid_o <= 1'b0;
	axil_awaddr_o  <= 0;
  end
  else begin
    case (WANext_state_M)
	  WA_IDLE_M : axil_awvalid_o <= 1'b0;
	  WA_VALID_M : begin
	    axil_awvalid_o <= 1'b1;
		axil_awaddr_o <= tb2axil_awaddr;
	  end
	  default : axil_awvalid_o <= 1'b0;
	endcase
  end
end

// Write Data Channel Master //
parameter [1:0] W_IDLE_M  = 2'b00;
parameter [1:0] W_VALID_M = 2'b01;
parameter [1:0] W_WAIT_M  = 2'b10;

reg [1:0] WState_M;
reg [1:0] WNext_state_M;

always @ (posedge i_clk or negedge i_rst_n) begin
  if (i_rst_n == 1'b0)
    WState_M <= W_IDLE_M;
  else
    WState_M <= WNext_state_M;
end

always @ (*) begin
  case (WState_M) 
    W_IDLE_M : 
	  if (axi4l_pwrite_en)
	    WNext_state_M = W_VALID_M;
	  else
	    WNext_state_M = W_IDLE_M;
	W_VALID_M : 
	  if (axil_wready_i) 
	    WNext_state_M = W_IDLE_M;
	  else
	    WNext_state_M = W_VALID_M;
	default : WNext_state_M = W_IDLE_M;
  endcase
end

always @ (posedge i_clk or negedge i_rst_n) begin
  if (i_rst_n == 1'b0) begin
    axil_wvalid_o <= 1'b0;
	axil_wdata_o  <= 0;
	axil_wstrb_o <= 4'b0;
  end
  else begin
    case (WNext_state_M)
	  W_IDLE_M : axil_wvalid_o <= 1'b0;
	  W_VALID_M : begin
	    axil_wdata_o  <= tb2axil_wdata;
		axil_wvalid_o <= 1'b1;
		axil_wstrb_o  <= tb2axil_wstrb; // strobe
	  end
	  default : axil_wvalid_o <= 1'b0;
	endcase
  end
end

// Write Response Channel Master //
parameter [1:0] B_IDLE_M  = 3'b00;
//parameter [1:0] B_START_M = 3'b01;
parameter [1:0] B_READY_M = 3'b10;

reg [1:0] BState_M;
reg [1:0] BNext_state_M;

always @ (posedge i_clk or negedge i_rst_n) begin
  if (i_rst_n == 1'b0)
    BState_M <= B_IDLE_M;
  else
    BState_M <= BNext_state_M;
end

always @ (*) begin
  case (BState_M)
    B_IDLE_M : 
	  if (axil_awvalid_o)
	    BNext_state_M = B_READY_M;
	  else
	    BNext_state_M = B_IDLE_M;
	B_READY_M : 
	  if (axil_bvalid_i)
	    BNext_state_M = B_READY_M;
	  else
	    BNext_state_M = B_IDLE_M;
	default : BNext_state_M = B_IDLE_M;
  endcase
end

always @ (posedge i_clk or negedge i_rst_n) begin
  if (i_rst_n == 1'b0) begin
    axil_bready_o <= 1'b1;
  end
  else begin
    case (BNext_state_M)
	  B_IDLE_M : axil_bready_o <= 1'b1;
//	  B_START_M : axil_bready_o <= 1'b1;
	  B_READY_M : axil_bready_o <= 1'b0;
	  default : axil_bready_o <= 1'b1;
	endcase
  end
end

// Read Address Channel Master // 
parameter [1:0] AR_IDLE_M   = 2'b00;
parameter [1:0] AR_VALID_M  = 2'b01;
parameter [1:0] AR_WAIT_M   = 2'b10;

reg [1:0] ARState_M;
reg [1:0] ARNext_state_M;

always @ (posedge i_clk or negedge i_rst_n) begin
  if (i_rst_n == 1'b0)
    ARState_M <= AR_IDLE_M;
  else
    ARState_M <= ARNext_state_M;
end

always @ (*) begin
  case (ARState_M) 
    AR_IDLE_M :
      if (axi4l_pread_en)
	    ARNext_state_M = AR_VALID_M;
      else	  
	    ARNext_state_M = AR_IDLE_M;
	AR_VALID_M : 
	  if (axil_arready_i)
	    ARNext_state_M = AR_IDLE_M;
	  else
	    ARNext_state_M = AR_VALID_M;
	default : ARNext_state_M = AR_IDLE_M;
  endcase
end

always @ (posedge i_clk or negedge i_rst_n) begin
  if (i_rst_n == 1'b0) begin
    axil_arvalid_o <= 1'b0;
	axil_araddr_o  <= 0;
  end
  else begin
    case (ARNext_state_M)
	  AR_IDLE_M : axil_arvalid_o <= 1'b0;
	  AR_VALID_M : begin
	    axil_arvalid_o <= 1'b1;
		axil_araddr_o  <= tb2axil_araddr;
	  end
	  default : axil_arvalid_o <= 1'b0;
	endcase
  end
end

// Read Data Channel Master //
parameter [1:0] R_IDLE_M  = 2'b00;
parameter [1:0] R_READY_M = 2'b01;

reg [1:0] RState_M;
reg [1:0] RNext_State_M;

always @ (posedge i_clk or negedge i_rst_n) begin
  if (i_rst_n == 1'b0)
    RState_M <= R_IDLE_M;
  else
    RState_M <= RNext_State_M;
end

always @ (*) begin
  case (RState_M) 
    R_IDLE_M : 
      if (axil_rvalid_i)
	    RNext_State_M = R_READY_M;
      else	  
	    RNext_State_M = R_IDLE_M;
	R_READY_M : RNext_State_M = R_IDLE_M;
	default : RNext_State_M = R_IDLE_M;
  endcase
end

always @ (posedge i_clk or negedge i_rst_n) begin
  if (i_rst_n == 1'b0) begin
    axil_rready_o <= 1'b1;
	axil2tb_rdata_out <= 32'b0;
  end
  else
    case (RNext_State_M)
	  R_IDLE_M : axil_rready_o <= 1'b1;
	  R_READY_M : begin
	    axil_rready_o <= 1'b1;
		axil2tb_rdata_out <= axil_rdata_i;
	  end
	  default : axil_rready_o <= 1'b0;
	endcase
end

endmodule // AXI4Lite