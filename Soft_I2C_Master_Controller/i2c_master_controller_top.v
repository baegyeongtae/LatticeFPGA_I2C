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
//  Project  : Generic Soft I2C Master
//  File Name: i2c_master_controller_top.v
// 
//  Description: Top level module for the Generic i2c Master RD.
//
//  Code Revision History :
//-------------------------------------------------------------------------
// Ver: | Author	| Mod. Date		|Changes Made:
// V1.0 | 		 	| 				|Initial version   
// V1.1 | AISLA 	| 2020-Jun-11	|Code Debugging to enable Hardware Validation                                 
//-------------------------------------------------------------------------

module i2c_master_controller_top (
			inout  wire        io_scl,						// Serial clock line
			inout  wire        io_sda,						// Serial data line
			output wire        o_int_n,  					// Active-low interrupt signal                                            

			input  wire [9:0]  i_slave_addr_reg,			// 10-bit slave address. If 7-bit addressing mode is enabled, then the controller will take only slave_addr[6:0].
			input  wire [7:0]  i_byte_cnt_reg,				// Sets the number of data bytes to be read or written for the I2C transacation.
			input  wire [7:0]  i_clk_div_lsb,				// Sets the lower byte of the clock divider that is used to generate SCL from CLK. The upper three bits are located in the i_mode_reg.
			input  wire [5:0]  i_config_reg,				// Used to configure the I2C Master Controller. (soft_reset,abort_reg,tx_ie,rx_ie,int)
			input  wire [7:0]  i_mode_reg,					// Sets the various modes of operation like speed, read/write. (scl_div_cnt, bps_mode, adr_mode, ack)
			output wire [7:0]  o_cmd_status_reg,			// Lets the user know the status of the operation.
			output wire        o_start_ack,					// Acknowledge to the start bit provided by the user through i_config_reg.

			input  wire [7:0]  i_transmit_data,				// transmit data bus              
			output wire        o_transmit_data_request,		// Lets the user know that transmit data is required. 
			output wire        o_received_data_valid,		// A "1" corresponds to valid data availability on the o_receive_data line.
			output wire [7:0]  o_receive_data,				// received data bus

			input  wire        i_rst_n,						// Asynchronous active-low system reset
			input  wire        i_clk						// System clock operating at 24 MHz
);

    
wire        scl_in;
wire        scl_oe;
wire        sda_in;
wire        sda_oe;
 

//-------------------------------------------------------------------------------
//-------------------------I2C I/O interface-------------------------------------
//-------------------------------------------------------------------------------
assign	io_scl = scl_oe ? 1'b0 : 1'bz;
assign	scl_in = io_scl; 

assign	io_sda = sda_oe ? 1'b0 : 1'bz;
assign	sda_in = io_sda;


i2c_master_controller u_i2c_master_controller(
			.i_scl_in					(scl_in),
			.o_scl_oe        			(scl_oe),
			.i_sda_in					(sda_in),
			.o_sda_oe					(sda_oe),   
			.o_int_n					(o_int_n),

			.i_slave_addr_reg			(i_slave_addr_reg),
			.i_byte_cnt_reg				(i_byte_cnt_reg),
			.i_clk_div_lsb				(i_clk_div_lsb),
			.i_config_reg				(i_config_reg),
			.i_mode_reg					(i_mode_reg),  
			.o_cmd_status_reg			(o_cmd_status_reg),
			.o_start_ack				(o_start_ack),           
			.i_transmit_data			(i_transmit_data),
			.o_transmit_data_request	(o_transmit_data_request), 
			.o_received_data_valid		(o_received_data_valid),
			.o_receive_data				(o_receive_data),

			.i_rst_n					(i_rst_n),
			.i_clk						(i_clk)
);

endmodule 
      
