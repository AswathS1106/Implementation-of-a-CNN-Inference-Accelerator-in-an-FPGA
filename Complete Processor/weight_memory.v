`timescale 1ns/1ps

module weight_memory #(parameter WT_FILE_NAME = "default_file.mem",
                    BIAS_FILE_NAME = "default_file.mem",
                    WT_BI_SIZE = 12 )
(   output reg [9*WT_BI_SIZE-1:0] weights,
    output reg signed [WT_BI_SIZE-1:0] bias );

reg signed [WT_BI_SIZE-1:0] weights_reg [0:9-1];
reg signed [WT_BI_SIZE-1:0] bias_reg [0:0];

integer i;

    initial begin
        $readmemb(WT_FILE_NAME, weights_reg);
        for (i=0; i<9; i=i+1) weights[i*WT_BI_SIZE+:WT_BI_SIZE] = weights_reg[i];

        $readmemb(BIAS_FILE_NAME, bias_reg);
        bias = bias_reg[0];
    end
endmodule
