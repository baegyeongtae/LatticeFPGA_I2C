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
//  Project  : I2C EBR Access
//  File Name: i2c_ebr.v
// 
//  Description: This is the top level file that utilizes the i2c slave peripheral RD.
//
//  Code Revision History :
//-------------------------------------------------------------------------
// Ver: | Author	| Mod. Date		|Changes Made:
// V1.0 | AISLA 	| 2020-Mar-24	|Initial version                             
//-------------------------------------------------------------------------
`timescale 1ns / 100ps
`include "../Testbench/tb_defines.v"

module i2c_ebr_slave_top (
	inout	SCL, 							// Serial clock line
	inout 	SDA,							// Serial data line
	`ifdef EXT_CLK
				input 			clk,		// External Clock pin operating at 24MHz. Disabled when EXT_CLK compiler directive is commented
	`else
	`endif							// Clock
	input 	rst,						// Reset signal
	output	LED_Out							// LED blink
);

// state declaration
localparam [1:0]	s0_r_w 				= 2'b00, //check if the request is read or write
					s1_rcv				= 2'b01, //address increment when i2c master is writing
					s2_send 			= 2'b10; //address increment when i2c master is reading
	`ifdef stretch_test					
		localparam [11:0]	stretch_duration	= `stretch_value;   //Stretch duration. 
	`endif

// internal signals
wire			data_vld;			// data valid
wire			r_w;				// read = 0, write = 1
wire 			start;				// Status signal - indicates the start of I2C transmission
wire 			stop;				// Status signal - indicates the stop of I2C transmission
wire [7:0]		data_in;			// Parallel input data to be transmitted through I2C bus
wire [7:0] 		data_out; 			// Parallel output data received from I2C bus


// RAM Signals
wire	 		wr_en_i;			// write enable port
wire	[8:0]	addr_i;				// write address input
reg		[8:0]	addr_start;			// start address
reg		[8:0] 	addr_i_reg;
reg 	[7:0]	wr_data_i;			//data input

// Other Signals
reg [1:0]	byte_cnt;
reg [1:0]	state;
reg			data_vld_cnt;

`ifndef EXT_CLK
	wire		clk;							// Internal Clock connection. Enabled when EXT_CLK compiler directive is commented
`else
`endif
wire			rst_n;
reg				i2c_busy;
wire			stretch_rst; 
reg  [3:0]		div_reg;		
wire [3:0]		div_next;  
reg	 [11:0]		stretch_cnt; 
wire			stretch_wire;

//Parameters
parameter	SLAVE_ADDRESS		=	`SLAVE_ADDRESS1;
parameter	ADDR_10BIT_ENABLE	=	`ADDR_10BIT_ENABLE;

// i2c slave peripheral instantiation
i2cslave_controller_top 
#(
		.SLAVE_ADDRESS		(SLAVE_ADDRESS),	//	10-bit slave address. If 7-bit addressing mode is enabled, then the controller will take only slave_addr[6:0].
		.ADDR_10BIT_ENABLE	(ADDR_10BIT_ENABLE)				//	1'b1 = Enable, 1'b0 = Disable
)i2c_slave_top_inst (
		.clk				(clk),
		.reset				(rst_n),
		.scl				(SCL),
		.sda				(SDA),
		.start				(start),			
		.stop				(stop),		
		.data_vld			(data_vld),		
		.r_w				(r_w),
	`ifdef stretch_test
		.stretch_on			(stretch_wire),		
	`else
		.stretch_on			(1'b0),
	`endif
		.data_in			(data_in),	
		.data_out			(data_out)				
	
);

// EBR instantiation.
`ifdef Ultraplus
	RAM_DQ_512x8 RAM_inst (		// For Ultraplus and Crosslink-NX
			.clk_i			(clk), 
			.clk_en_i		(1'b1), 
			.wr_en_i		(wr_en_i), 
			.wr_data_i		(data_out), 
			.addr_i			(addr_i), 
			.rd_data_o		(data_in),
			.rst_i			(rst_n)
			);
`elsif LIFCL
	RAM_DQ_512x8 RAM_inst (		// For Ultraplus and Crosslink-NX
			.clk_i			(clk), 
			.clk_en_i		(1'b1), 
			.wr_en_i		(wr_en_i), 
			.wr_data_i		(data_out), 
			.addr_i			(addr_i), 
			.rd_data_o		(data_in),
			.rst_i			(rst_n)
			);
`else
	RAM_DQ_512x8 RAM_inst (		// For ECP3, ECP5, XO2, XO3 and Crosslink
			.Clock			(clk), 
			.ClockEn		(1'b1), 
			.WE				(wr_en_i), 
			.Data			(data_out), 
			.Address		(addr_i), 
			.Q				(data_in),
			.Reset			(rst_n)
			);
`endif


assign rst_n = ~rst;
assign wr_en_i = ((data_vld) && (~r_w) && (byte_cnt == 1)) ? 1'b1 : 1'b0; // Write Enable control


//LED Indicator Instantiation
LED_Blink LED_Blink_inst(
	.LED_Out		(LED_Out),
	.rst			(rst_n),
	.clk			(clk)
	);


/**********************************************************************************
* Start Address Routine
**********************************************************************************/
always @ (posedge clk or posedge rst_n)
	if (rst_n)
		begin
			addr_start <= 0;
			data_vld_cnt <=0;
		end
	else 
		begin
			if ((start == 1) && (data_vld_cnt == 0))
				begin
					data_vld_cnt <= 1;
				end
			else if ((data_vld) && (~r_w) && (data_vld_cnt == 1)) 
				begin
					addr_start <= data_out;
					data_vld_cnt <= 0;
				end
		end

/**********************************************************************************
* Address Increment FSM.
**********************************************************************************/
always @ (posedge data_vld or posedge start or posedge rst_n or posedge stop) 
begin
	if ((rst_n) || (start) || (stop))
		begin
			state <= 0;
			addr_i_reg <= addr_start;
			byte_cnt <= 0;
		end
	else case (state)
		s0_r_w: begin
				if (~r_w)
					begin
						addr_i_reg <= data_out; //First received byte will be the new start address.
//						addr_start <= data_out; 
						state <= s1_rcv;
					end
				else if (r_w)
					begin
						addr_i_reg <= addr_i_reg + 1;
						state <= s2_send;
					end
				else
					state <= s0_r_w;
			end
		s1_rcv: begin
				if (byte_cnt == 0)
					begin
						byte_cnt <= byte_cnt + 1; // Skip writing the first read data byte to the start address
					end
				else if (byte_cnt == 1)
					addr_i_reg <= addr_i_reg + 1;
				else
					state <= s1_rcv;
			end
		s2_send: begin
				addr_i_reg <= addr_i_reg + 1;
			end
		default: state <= s0_r_w;
									
	endcase				
end
assign addr_i = addr_i_reg;


/**********************************************************************************
* Internal Oscillator
**********************************************************************************/
/*OSCH #("10.23") osc_int (
               .STDBY(1'b0),									 
               .OSC(clk),
               .SEDSTDBY()); */

`ifndef EXT_CLK
	`ifdef ECP3
		OSCF #("26.0") osc_int (	//26MHz									 
			   .OSC(clk));
	`elsif ECP5
		OSCG #(13) osc_int (		//23.8MHz										 
	   .OSC(clk));
	`elsif LIFMD
		OSCI #(2) osc_int (			//24MHz
			.HFOUTEN(1'b1),
			.HFCLKOUT(clk),
			.LFCLKOUT());			
	`elsif LIFCL			
		OSCA # (     
			.HF_CLK_DIV              ("18") //23.7MHz
			)                          
			u_OSC (                                    
			.HFOUTEN                 (1'b1),
			.HFSDSCEN                (1'b0),          
			.HFCLKOUT                (clk)    
			);				
	`elsif Ultraplus
		HSOSC #(
		.CLKHF_DIV ("0b01")			//24MHz
		) osc_int (
		.CLKHFPU (1'b1),  // I
		.CLKHFEN (1'b1),  // I
		.CLKHF   (clk)   // O
);			
	`else
		OSCH #("24.18") osc_int (	//24.18MHz for XO2 or XO3
					   .STDBY(1'b0),									 
					   .OSC(clk),
					   .SEDSTDBY());
	`endif	   
`else
`endif

`ifdef stretch_test	
/**********************************************************************************
* Stretch Test
**********************************************************************************/
	always @ (posedge start or posedge rst_n or posedge stop) // similar to o_i2cs_busy port from i2cslave_controller_top module
		if ((rst_n) || stop)
			i2c_busy <= 0;
		else
			begin
				if (~SDA)
					i2c_busy <= 1;
				else
					i2c_busy <= 0;
			end


	always @ (negedge clk or posedge rst_n or posedge stretch_rst) // Stretch Duration Counter
		if ((rst_n) || (stretch_rst))
			stretch_cnt <= 0;
		else 
		begin
			if ((div_reg == 9) && (i2c_busy) && (stretch_cnt != stretch_duration))
			stretch_cnt <= stretch_cnt + 1;
			else
			stretch_cnt <= 0;
		end
	assign #1 stretch_rst = ((div_reg == 9) && (i2c_busy) && (stretch_cnt == stretch_duration)) ? 1'b1 : 1'b0;


	always @ (negedge SCL or posedge rst_n or posedge start or posedge stretch_rst) // SCL Counter
		if ((rst_n) || (start) || (stretch_rst))
			div_reg <= 0;
		else 
		begin
			if ((i2c_busy) && (div_reg < 9))
				div_reg <= div_next;
			else
				div_reg <= 0;
		end	
	assign #1 div_next = div_reg + 1;
	assign stretch_wire = (div_reg == 9) ? 1'b1 : 1'b0;
`else
`endif



endmodule



	





