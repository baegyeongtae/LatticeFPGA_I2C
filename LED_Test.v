module LED_Blink (
	output	reg		LED_Out,
	input	wire		rst,
	input	wire		clk
	);
	
//wire clk;
reg [24:0] cnt;
/*
OSCH #("10.23") osc_int (
               .STDBY(1'b0),									 
               .OSC(clk),
               .SEDSTDBY()); 
*/			   
always @ (posedge clk or posedge rst) // Start Address Routine
	if (rst)
		begin
			cnt <= 0;
			LED_Out <= 0;
		end
	else 
		begin
			if (cnt == 5000000)
				begin
					LED_Out <= ~LED_Out;
					cnt		<= 0;
				end
			else
				cnt	<= cnt +1;
		end
endmodule