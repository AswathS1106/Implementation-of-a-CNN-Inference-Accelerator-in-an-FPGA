`timescale 1ns/1ps

module window_gen #(parameter PIXEL_SIZE = 8, IMG_COL = 16, IMG_ROW = 16 )
(   output reg [9*PIXEL_SIZE-1:0] window,//a 3x3 window of unsigned 8-bit values
    output reg win_set_done,
    output reg win_valid,//Sends to MAC that next window has valid data

    input clk,
    input rst,

    input wire [PIXEL_SIZE*IMG_COL-1:0] row_a_reg,//an array of 16 8-bit unsigned values
    input wire [PIXEL_SIZE*IMG_COL-1:0] row_b_reg,//an array of 16 8-bit unsigned values
    input wire [PIXEL_SIZE*IMG_COL-1:0] row_c_reg,//an array of 16 8-bit unsigned values
    input rows_rdy,//Signal that rows are ready for use
    input next_win_req//Signal from MAC requesting next window
);

reg [3:0] i;
reg processing; // Captures the 1 clk cycle change of rows_rdy
reg wait_for_mac_req;

wire [3:0] current_i = rows_rdy ? 'd0 : i;
//Using comb. ckt. here to achieve 0 latency in case of i
//Otherwise it would cause the last value to miss

initial begin
    window = 'd0;
    win_valid = 'd0;
    win_set_done = 'd0;
    i = 0;
    processing = 'd0;
    wait_for_mac_req = 'd0;
end

always @(posedge clk) begin
    if (rst) begin
        window <= 'd0;
        win_set_done <= 'd0;
        win_valid <= 'd0;
        i <= 'd0;
        processing <= 'd0;
        win_valid <= 'd0;
        wait_for_mac_req <= 'd0;
    end

    else begin

        win_valid <= 'd0;//always set it to 0
        win_set_done <= 'd0;

        if (rows_rdy) begin
            processing <= 'd1;
            i <= 'd0;
            wait_for_mac_req <= 'd0;
        end

        if (wait_for_mac_req && next_win_req) begin
            win_set_done <= 'd1;
            wait_for_mac_req <= 'd0;
        end

        //The if cond. such that ckt. starts the moment rows_rdy is high
        //i.e. Ensuring that delayed rising of processing signal compared to rows_rdy doesn't happen
        if (rows_rdy || (processing && next_win_req)) begin
        window[0*PIXEL_SIZE+:PIXEL_SIZE] <= row_a_reg[current_i*PIXEL_SIZE+:PIXEL_SIZE];
        window[1*PIXEL_SIZE+:PIXEL_SIZE] <= row_a_reg[(current_i+1)*PIXEL_SIZE+:PIXEL_SIZE];
        window[2*PIXEL_SIZE+:PIXEL_SIZE] <= row_a_reg[(current_i+2)*PIXEL_SIZE+:PIXEL_SIZE];

        window[3*PIXEL_SIZE+:PIXEL_SIZE] <= row_b_reg[current_i*PIXEL_SIZE+:PIXEL_SIZE];
        window[4*PIXEL_SIZE+:PIXEL_SIZE] <= row_b_reg[(current_i+1)*PIXEL_SIZE+:PIXEL_SIZE];
        window[5*PIXEL_SIZE+:PIXEL_SIZE] <= row_b_reg[(current_i+2)*PIXEL_SIZE+:PIXEL_SIZE];

        window[6*PIXEL_SIZE+:PIXEL_SIZE] <= row_c_reg[current_i*PIXEL_SIZE+:PIXEL_SIZE];
        window[7*PIXEL_SIZE+:PIXEL_SIZE] <= row_c_reg[(current_i+1)*PIXEL_SIZE+:PIXEL_SIZE];
        window[8*PIXEL_SIZE+:PIXEL_SIZE] <= row_c_reg[(current_i+2)*PIXEL_SIZE+:PIXEL_SIZE];

        win_valid <= 'd1;

        if (current_i == IMG_COL - 3) begin //current_i == IMG_COL - KERNEL_COL
            wait_for_mac_req <= 'd1;
            processing <= 'd0;
        end

        else i <= current_i + 1;
        end
    end
end    

endmodule
