//   ==================================================================
//   >>>>>>>>>>>>>>>>>>>>>>> COPYRIGHT NOTICE <<<<<<<<<<<<<<<<<<<<<<<<<
//   ------------------------------------------------------------------
//   Copyright (c) 2020 by Lattice Semiconductor Corporation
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
// 
//  Project  : I2C Slave Peripheral using soft-based I2C core
//  File Name: i2cslave_controller_top.v
// 
//  Description: This file is the top module wrapper for the soft-based I2C core.
//
//  Code Revision History :
//-------------------------------------------------------------------------
// Ver: | Author	| Mod. Date		|Changes Made:
// V1.0 | AISLA 	| 2020-Mar-24	|Initial version                             
//-------------------------------------------------------------------------
`timescale 1 ns / 1 ps

module i2cslave_controller_top #(
/**********************************************************************************
* Paramaters
**********************************************************************************/
				parameter	SLAVE_ADDRESS		=	10'b1111000001, //	10-bit slave address. If 7-bit addressing mode is enabled, then the controller will take only slave_addr[6:0].
				parameter	ADDR_10BIT_ENABLE 	= 	1'b0)			//	1'b1 = Enable, 1'b0 = Disable
				
/*********************************************************************************
* Bidirectional Ports
*********************************************************************************/
			(	inout wire			scl,					// Serial clock line
				inout wire			sda,					// Serial data line

/*********************************************************************************
* Input Ports
*********************************************************************************/
				input wire			clk,					// System clock
				input wire			reset,					// Reset signal
				input wire			stretch_on,				// Ready signal from slave side	
				input wire[7:0]		data_in,				// Parallel input data to be transmitted through I2C bus

/**********************************************************************************
* Output Ports
***********************************************************************************/				
				output wire			start,					// Status signal - indicates the start of I2C transmission
				output wire			stop,					// Status signal - indicates the stop of I2C transmission
				output wire			data_vld,				// Status signal - indicates data is ready
				output wire			r_w,					// Status signal - indicates master is reading or writing to the slave
				output wire[7:0]	data_out				// Parallel output data received from I2C bus
);

/**********************************************************************************
* Internal Signals
**********************************************************************************/
wire			o_data_valid;
wire		    o_i2cs_busy;
wire            o_sda_tri_en;
wire         	o_scl_tri_en;
wire           	o_tx_status;
wire          	o_wr_done;
wire 	     	o_rw_intr;  
wire			i_scl; 
wire			i_sda; 
reg  [3:0]		div_reg;		
wire [3:0]		div_next;  
wire			stretch_rst;
wire			i_sclk_stretch_en;
reg				skip_cnt;

i2cslave_controller 
#(
				.i_slave_addr(SLAVE_ADDRESS), 
				.i_addr_10bit_en(ADDR_10BIT_ENABLE)
)i2cslave_controller_u1 (	
				.i_sys_clk(clk),
				.i_rst(reset),
				.i_data(data_in),
				.o_data(data_out),
				.o_data_valid(o_data_valid),	
				.i_sclk_stretch_en(i_sclk_stretch_en),
				.o_i2cs_busy(o_i2cs_busy),			
				.o_tx_status(o_tx_status),
				.o_wr_done(o_wr_done),			
				.i_scl(i_scl),					
				.i_sda(i_sda),					
				.o_sda(o_sda),					
				.o_scl(o_scl),
				.o_scl_tri_en(o_scl_tri_en),
				.o_sda_tri_en(o_sda_tri_en),					
				.o_rw_intr(o_rw_intr)
);


/**********************************************************************************
* Main Ports
**********************************************************************************/
assign	scl  = o_scl_tri_en ? o_scl : 1'bZ;
assign	i_scl = scl;
assign	sda  = o_sda_tri_en ? 1'bZ : o_sda;
assign	i_sda = sda;
assign	start = (o_rw_intr && ~sda) ? 1'b1 : 1'b0;
assign	stop = (o_rw_intr && sda) ? 1'b1 : 1'b0;
assign	data_vld = (o_wr_done || o_data_valid) ? 1'b1 : 1'b0; 
assign	r_w = ~o_tx_status;


/**********************************************************************************
* Stretch Routine
**********************************************************************************/

	always @ (negedge scl or posedge reset or posedge start or posedge stop or posedge stretch_rst) // SCL Counter
		if ((reset) || (start) || (stop) || (stretch_rst))
			begin
				div_reg <= 0;
				skip_cnt <= 0;
			end
		else 
		begin
			if ((o_i2cs_busy) && (div_reg < 8))
				begin
					if (skip_cnt == 0)
						skip_cnt <= 1;
					else
						div_reg <= div_next;
				end			
			else
				div_reg <= 0;
		end	
	assign #1 div_next = div_reg + 1;
	assign i_sclk_stretch_en = ((div_reg == 8) && (stretch_on) && (scl == 0)) ? 1'b1 : 1'b0; // Apply clock stretching on the SCL negative edge on the ACK bit.
	assign #1 stretch_rst = ((div_reg == 8) && (o_i2cs_busy) && (scl == 1) && (stretch_on == 1)) ? 1'b1 : 1'b0;

endmodule