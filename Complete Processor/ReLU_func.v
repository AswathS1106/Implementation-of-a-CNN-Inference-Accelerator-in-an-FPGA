`timescale 1ns/1ps

module ReLU_func #(parameter PIXEL_SIZE = 8, WT_BI_SIZE = 12)
(   output reg signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1 :0] out,
    input signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] in );

always @ (*) begin
    if (in[(PIXEL_SIZE + WT_BI_SIZE + 4)-1]) out = 'd0;
    else out = in;
end

endmodule
