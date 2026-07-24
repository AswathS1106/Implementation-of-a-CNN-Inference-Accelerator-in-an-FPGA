`timescale 1ns/1ps

module pixel_rdr #(parameter PIXEL_SIZE = 8)
(   output reg [PIXEL_SIZE-1 :0] pixel_out, //Gives output
    output reg pixel_valid, //Output saying pixel is valid
    output reg [7:0] rd_addr,//Goes to image_memory module

    input clk,
    input rst,
    input [PIXEL_SIZE-1:0] pixel_in, //Comes from image_memory module
    input wire pixel_req //Request comes from line buffer
);

reg valid_pipe;

always @(posedge clk) begin
    if(rst) begin
        rd_addr     <= 0;
        pixel_out   <= 8'd0;
        pixel_valid <= 1'b0;
        valid_pipe <= 1'b0;
    end

    else begin
        // 1st cycle of delay from pixel_req
        valid_pipe  <= pixel_req;
        
        // 2nd cycle of delay to perfectly match pixel_out
        pixel_valid <= valid_pipe;
        
        // pixel_out directly captures pixel_in (which is already delayed 1 cycle by image_memory)
        pixel_out <= pixel_in;
        
        // Address only increments when an active request is made
        if(pixel_req) rd_addr <= rd_addr + 1;
    end
end

endmodule
