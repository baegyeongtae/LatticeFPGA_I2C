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
//  File Name: delay_gen.v
// 
//  Description: Delay module used by various modules in the reference design.
//
//  Code Revision History :
//-------------------------------------------------------------------------
// Ver: | Author	| Mod. Date		|Changes Made:
// V1.0 | 		 	| 				|Initial version   
// V1.1 | AISLA 	| 2020-Jun-11	|Code Debugging to enable Hardware Validation                            
//-------------------------------------------------------------------------
`timescale 1 ns / 1 ps

module delay_gen(
   input  wire        sys_clk,
   input  wire        rst,
   input  wire        start_delay,
   input  wire [15:0] count_threshold,
   output reg         delay_done
);


   // internal signals
   reg  [15:0] count;

   always @(posedge sys_clk or posedge rst or posedge delay_done) begin 
      if((rst) || (delay_done)) begin
         count <= 16'b0;
      end else begin
         if(start_delay) begin
            count <= 16'b1;
         end else if((count == count_threshold) || (count == 0)) begin
            count <= 16'b0;
         end else begin
            count <= count + 16'b1;
         end
      end
   end

   always @(posedge sys_clk or posedge rst) begin
      if(rst) begin
         delay_done <= 1'b0;
      end else begin
         delay_done <= (count == count_threshold);
      end
   end

endmodule

