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
//  File Name: i2c_ebr_master_top.v
// 
//  Description: This module acts as the Processor Interface for the Generic Soft I2C Master RD.
//
//  Code Revision History :
//-------------------------------------------------------------------------
// Ver: | Author	| Mod. Date		|Changes Made:
// V1.0 | AISLA 	| 2020-Jun-11	|Initial version                             
//-------------------------------------------------------------------------
`timescale 1ns / 100ps
`include "../Testbench/tb_defines.v"

module i2c_ebr_master_top (
				inout wire			SCL,				// Serial clock line
				inout wire			SDA,				// Serial data line
	`ifdef EXT_CLK
				input wire			clk,				// External Clock pin operating at 24MHz. Disabled when EXT_CLK compiler directive is commented
	`else
	`endif
				input wire			BEGIN,				// Push button switch to begin desired I2C transaction defined in Transaction_Type.
				input wire [1:0]	Transaction_Type,		// 2'b00 = Read, 2'b01 = Write, 2'b10 = Write with Repeat Start
				input wire			rst,				// Reset Signal
				input wire			ADR_OPT,			// Address Option. Select between 2 pre-defined I2C addresses (10'b111_100_0001 and 10'b111_100_0011)
				input wire			ADR_MODE,			// Address mode. 1'b0 = 7-bit addressing, 1'b1 10-bit addressing. If 10-bit addressing mode is disabled, then the controller will take only slave_addr_reg[6:0].
				output wire 		LED_Out				// LED Blink Indicator will blink after programming.
);
`ifndef EXT_CLK
	wire		clk;							// Internal Clock connection. Enabled when EXT_CLK compiler directive is commented
`else
`endif

// i2c_master_controller signal drivers
wire			int_n;
reg [9:0] 		slave_addr_reg;  
reg [7:0] 		byte_cnt_reg;
reg [7:0] 		clk_div_lsb;
reg [5:0] 		config_reg;
reg [7:0] 		mode_reg;
wire [7:0] 		cmd_status_reg;
wire      	 	start_ack;
wire [7:0] 		transmit_data;
wire       		write;
wire       		read;
wire [7:0] 		receive_data;
wire			rst_n;

// EBR Address Increment signal drivers
reg 			temp_reg;
reg [7:0]		addr_i_reg;
wire[7:0]		addr_i_next;
reg[3:0]		div_reg;
wire[3:0]		div_next;
reg[1:0]		cnt_RS; // Repeat Start Counter

// Start tick generetor to prevent debounce.
wire			start_tick;
wire			START_n;
reg[24:0]		start_tick_cnt;

//EBR Ports
reg				clk_en_i;
reg	 			wr_en_i;
wire [7:0]		wr_data_i;
wire [7:0]		rd_data_o;


//Master FSM Parameters
reg [5:0] state;
parameter 	S0_Wait_Start	= 2'd0, 			// Wait for START button
			S1_Write		= 2'd1, 			// Routine to write after pressing START
			S2_Read			= 2'd2, 			// Routine to read after pressing START
			S3_Write_RS		= 2'd3, 			// Routine to write after pressing START. Repeat Start is initiated in-between.
			
			
			
//Other Parameters
			SLAVE_ADDRESS1	= `SLAVE_ADDRESS1,	// 0x3C1 or 0x41 depending on whether 10-bit address mode is enabled or disabled. Refer to "tb_defines.v".
			SLAVE_ADDRESS2	= `SLAVE_ADDRESS2,	// 0x3C3 or 0x43 depending on whether 10-bit address mode is enabled or disabled. Refer to "tb_defines.v".
			EBR_ADDR_START	= 8'h00,			// EBR Start Address
			WRITEMODE     	= 1'b0,				// Write Mode
			READMODE      	= 1'b1,				// Read Mode
			CLK_DIV         = `CLK_DIV,			// CLK_DIV parameter will be based on the compiler directive settings.
			MasterR			= 2'b00, 			// Master Read State
			MasterW			= 2'b01,			// Master Write State
			MasterWRS		= 2'b10				// Master Write with Repeat Start State
			;


			

assign rst_n 	= ~rst;
assign START_n 	= ~BEGIN;



// i2c_master_controller instantiation
i2c_master_controller_top i2c_master_controller_top_inst (
		.io_scl						(SCL),
		.io_sda						(SDA),	
		.o_int_n					(int_n),
		.i_slave_addr_reg			(slave_addr_reg),
		.i_byte_cnt_reg				(byte_cnt_reg),
		.i_clk_div_lsb				(clk_div_lsb),
		.i_config_reg				(config_reg),
		.i_mode_reg					(mode_reg),
		.o_cmd_status_reg			(cmd_status_reg),
		.o_start_ack				(start_ack),
		.i_transmit_data			(transmit_data),
		.o_transmit_data_request	(write),
		.o_received_data_valid		(read),
		.o_receive_data				(receive_data),
		.i_rst_n					(rst),
		.i_clk						(clk)
		);


// EBR instantiation.
`ifdef Ultraplus
	RAM_DQ_512x8 RAM_inst (		// For Ultraplus and Crosslink-NX
			.clk_i			(clk), 
			.clk_en_i		(1'b1), 
			.wr_en_i		(1'b0), 
			.wr_data_i		(8'hFF), 
			.addr_i			({1'b0,addr_i_reg}), 
			.rd_data_o		(transmit_data),
			.rst_i			(rst_n)
			);
`elsif LIFCL
	RAM_DQ_512x8 RAM_inst (		// For Ultraplus and Crosslink-NX
			.clk_i			(clk), 
			.clk_en_i		(1'b1), 
			.wr_en_i		(1'b0), 
			.wr_data_i		(8'hFF), 
			.addr_i			({1'b0,addr_i_reg}), 
			.rd_data_o		(transmit_data),
			.rst_i			(rst_n)
			);
`else
	RAM_DQ_512x8 RAM_inst (		// For ECP3, ECP5, XO2, XO3 and Crosslink
			.Clock			(clk), 
			.ClockEn		(1'b1), 
			.WE				(1'b0), 
			.Data			(8'hFF), 
			.Address		({1'b0,addr_i_reg}), 
			.Q				(transmit_data),
			.Reset			(rst_n)
			);
`endif

//LED Indicator Instantiation
LED_Blink LED_Blink_inst(
	.LED_Out		(LED_Out),
	.rst			(rst_n),
	.clk			(clk)
	);
	

//Internal Oscillator Instantiation. Dependent on the device family used.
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


//-------------------------------------------------------------------------------
//-----------------Start tick generetor to prevent debounce----------------------
//-------------------------------------------------------------------------------
`ifndef SIM_TEST					
	always@(posedge clk or posedge rst_n) //Start Tick Counter
		if(rst_n)
			begin
				start_tick_cnt <= 0;
			end
		else
			begin
				if(START_n)
					start_tick_cnt <= start_tick_cnt + 1;
				else
					start_tick_cnt <= 0;
			end
			
	assign start_tick = (start_tick_cnt == 500_000) ? 1'b1:1'b0;
`else
	assign start_tick = START_n;
`endif



//-------------------------------------------------------------------------------
//---------------------------I2C master state machine----------------------------
//-------------------------------------------------------------------------------
always@(posedge clk or posedge rst_n)
begin
	if(rst_n) begin
		slave_addr_reg	<= 7'b0;
        byte_cnt_reg	<= 8'b0;
        clk_div_lsb		<= 8'b0;
        config_reg		<= 6'b0;
        mode_reg		<= 8'b0;
		state			<= S0_Wait_Start;
	end
	else case (state)	

	S0_Wait_Start : begin
				if ((start_tick == 1) && (Transaction_Type == MasterW)) // Wait for START  //WRITE
					begin
						slave_addr_reg <= ((ADR_OPT == 0) ? SLAVE_ADDRESS1 : SLAVE_ADDRESS2);	// Pre-defined Addresses
						byte_cnt_reg   <= 8'h04;					// 4 bytes will be sent
						clk_div_lsb    <= CLK_DIV[7:0];				// Clock Divider LSB
						mode_reg       <= {`I2C_MODE,ADR_MODE,1'b1,WRITEMODE,CLK_DIV[10:8]};
						config_reg     <= 6'b001001;				// config_reg[3] - TX_IE – interrupt generation on transmit completion and a STOP is issued, i_config_reg[0] - Generate START Condition
						state		   <= S1_Write;
					end
				else if ((start_tick == 1) && (Transaction_Type == MasterR))  	// Wait for START  //READ Data
					begin
						slave_addr_reg <= ((ADR_OPT == 0) ? SLAVE_ADDRESS1 : SLAVE_ADDRESS2);	// 7'b100_0001
						byte_cnt_reg   <= 8'h03;					// 3 bytes will be read
						clk_div_lsb    <= CLK_DIV[7:0];				// Clock Divider LSB
						mode_reg       <= {`I2C_MODE,ADR_MODE,1'b1,READMODE,CLK_DIV[10:8]}; //
						config_reg     <= 6'b000101;				// config_reg[2] - RX_IE - interrupt generation on receive completion and a STOP is issued. i_config_reg[0] - Generate START Condition
						state		   <= S2_Read;
					end
				else if ((start_tick == 1) && (Transaction_Type == MasterWRS)) // Wait for START  //WRITE Data
					begin
						slave_addr_reg <= ((ADR_OPT == 0) ? SLAVE_ADDRESS1 : SLAVE_ADDRESS2);	// 7'b100_0001
						byte_cnt_reg   <= 8'h02;					// 2 bytes will be sent
						clk_div_lsb    <= CLK_DIV[7:0];				// Clock Divider LSB
						mode_reg       <= {`I2C_MODE,ADR_MODE,1'b1,WRITEMODE,CLK_DIV[10:8]}; 
						config_reg     <= 6'b001001;				// config_reg[3] - TX_IE – interrupt generation on transmit completion and a STOP is issued. i_config_reg[0] - Generate START Condition
						state		   <= S3_Write_RS;
					end
				else
				 state <= S0_Wait_Start;	
	end 

	S1_Write : begin
				if(start_ack == 1) begin
						config_reg     	<= 6'b001000;
				end
				else if (~int_n) begin					
						state		<= S0_Wait_Start;
						config_reg     <= 6'b000010; //Clear all bits in the Command Status Register except the I2C_BUSY bit.
					end	
				else
					state		<= S1_Write;	
				end



	S2_Read : begin
				if((start_ack == 1)) begin 
						config_reg     	<= 6'b000000;
				end
				else if (~int_n) begin					
						state		<= S0_Wait_Start;
						config_reg     <= 6'b000010; //Clear all bits in the Command Status Register except the I2C_BUSY bit.
					end	
				else
					state		<= S2_Read;	
				end


	S3_Write_RS : begin
					if(cnt_RS == 2) 
						begin
							config_reg     	<= 6'b001000;
						end
					else if (~int_n) 
						begin					
							state		<= S0_Wait_Start;
							config_reg     <= 6'b000010; //Clear all bits in the Command Status Register except the I2C_BUSY bit.
						end	
					else
						state		<= S3_Write_RS;	

				end	

endcase
end	


//-------------------------------------------------------------------------------
//------------------start_ack counter for Repeat Start state---------------------
//-------------------------------------------------------------------------------
always @ (posedge start_ack or posedge rst_n or negedge int_n)
	if ((rst_n) || (~int_n))
		cnt_RS <= 0;
	else
		begin
			if ((state == S3_Write_RS) && (cnt_RS == 2))
				cnt_RS <= 2;
			else
				cnt_RS <= cnt_RS + 1;
		end




//-------------------------------------------------------------------------------
//------------------------Address increment for EBR------------------------------
//-------------------------------------------------------------------------------
always @ (posedge write or posedge start_ack or posedge rst_n)
	if ((start_ack) || (rst_n))
		begin
			addr_i_reg	<= 0;
			temp_reg	<= 0;
		end
	else
		begin
			if (temp_reg == 0)
				begin
					addr_i_reg	<= EBR_ADDR_START;
					temp_reg	<= 1;
				end
			else
				addr_i_reg	<= addr_i_next;
		end


assign addr_i_next = addr_i_reg + 1;
	
endmodule	

	


