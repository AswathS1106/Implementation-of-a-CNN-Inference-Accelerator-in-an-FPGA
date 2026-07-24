`timescale 1ns/1ps

module mac #(parameter PIXEL_SIZE = 8, WT_BI_SIZE = 12) (
    input clk,
    input rst,
    input clear,

    input [PIXEL_SIZE-1 :0] pixel,
    input signed [WT_BI_SIZE-1:0] weight,

    input valid_in,

    output wire signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] sum
);
    
reg signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] sum_reg;
assign sum = sum_reg;

wire signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] p_ext = {{(WT_BI_SIZE + 4){1'b0}}, pixel};
wire signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] w_ext = {{(PIXEL_SIZE + 4){weight[WT_BI_SIZE-1]}}, weight};


initial begin
    sum_reg = 'd0;
end

always @(posedge clk) begin

    if (rst || clear) sum_reg <= 'd0;

    else if (valid_in) sum_reg <= sum_reg + (p_ext * w_ext);
end
endmodule

module mac_int #(parameter WT_FILE_NAME = "default_file.mem", BIAS_FILE_NAME = "default_file.mem",
                 parameter PIXEL_SIZE = 8, WT_BI_SIZE = 12)
(   output reg signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1 :0] conv_sum,//Sum goes to Relu
    output reg next_win_req,//Signal to Win. Gen. for new window. Current window consumed
    output reg wr_valid,//Signal saying valid data sent to feature matrix memory

    input clk,
    input rst,

    //input wire signed [WT_BI_SIZE-1:0] bias,
    //input wire [WT_BI_SIZE*9-1:0] weights,//Follows Q3.8 fixed point signed arithmatic
    input [PIXEL_SIZE*9-1:0] pixel_win,//pixel window from the win. gen.
    input win_valid//signal saying window is valid and can be used
);


    reg signed [WT_BI_SIZE-1:0] weights [0:9-1];
    reg signed [WT_BI_SIZE-1:0] bias [0:0];

    wire signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1 :0] mac0_sum;
    reg [PIXEL_SIZE-1 :0] mac0_pixel;
    reg signed [WT_BI_SIZE-1:0] mac0_weight;
    reg mac0_valid_in;

    wire signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] mac1_sum;
    reg [PIXEL_SIZE-1:0] mac1_pixel;
    reg signed [WT_BI_SIZE-1:0] mac1_weight;
    reg mac1_valid_in;
    
    wire signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] mac2_sum;
    reg [PIXEL_SIZE-1 :0] mac2_pixel;
    reg signed [WT_BI_SIZE-1 :0] mac2_weight;
    reg mac2_valid_in;

    reg clear;

    reg [2:0] state, next_state; 
    localparam IDLE = 'd0;
    localparam LOAD0 = 'd1;
    localparam LOAD1 = 'd2;
    localparam LOAD2 = 'd3;
    localparam WAIT = 'd4;
    localparam SUM = 'd5;
    localparam DONE = 'd6;

    mac #(.PIXEL_SIZE(PIXEL_SIZE), .WT_BI_SIZE(WT_BI_SIZE))
    mac0 (.clk(clk), .rst(rst), .clear(clear), .pixel(mac0_pixel), .weight(mac0_weight), .valid_in(mac0_valid_in), .sum(mac0_sum));
    mac #(.PIXEL_SIZE(PIXEL_SIZE), .WT_BI_SIZE(WT_BI_SIZE))
    mac1 (.clk(clk), .rst(rst), .clear(clear), .pixel(mac1_pixel), .weight(mac1_weight), .valid_in(mac1_valid_in), .sum(mac1_sum));
    mac #(.PIXEL_SIZE(PIXEL_SIZE), .WT_BI_SIZE(WT_BI_SIZE))
    mac2 (.clk(clk), .rst(rst), .clear(clear), .pixel(mac2_pixel), .weight(mac2_weight), .valid_in(mac2_valid_in), .sum(mac2_sum));

    initial begin
        mac0_pixel = 'd0;
        mac0_weight = 'sd0;
        mac0_valid_in = 'd0;
        mac1_pixel = 'd0;
        mac1_weight = 'sd0;
        mac1_valid_in = 'd0;
        mac2_pixel = 'd0;
        mac2_weight = 'sd0;
        mac2_valid_in = 'd0;
        state = 'd0;
        next_state = 'd0;
        clear = 'd0;

        $readmemb(WT_FILE_NAME, weights);
        $readmemb(BIAS_FILE_NAME, bias);
    end

    always @(*) begin //Pixel/Weight Mux
        case(state)
        LOAD0:
        begin
            mac0_pixel  = pixel_win[0*PIXEL_SIZE+:PIXEL_SIZE];
            mac0_weight = $signed(weights[0]);

            mac1_pixel  = pixel_win[3*PIXEL_SIZE+:PIXEL_SIZE];
            mac1_weight = $signed(weights[3]);

            mac2_pixel  = pixel_win[6*PIXEL_SIZE+:PIXEL_SIZE];
            mac2_weight = $signed(weights[6]);
        end

        LOAD1:
        begin
            mac0_pixel  = pixel_win[1*PIXEL_SIZE+:PIXEL_SIZE];
            mac0_weight = $signed(weights[1]);

            mac1_pixel  = pixel_win[4*PIXEL_SIZE+:PIXEL_SIZE];
            mac1_weight = $signed(weights[4]);

            mac2_pixel  = pixel_win[7*PIXEL_SIZE+:PIXEL_SIZE];
            mac2_weight = $signed(weights[7]);
        end

        LOAD2:
        begin
            mac0_pixel  = pixel_win[2*PIXEL_SIZE+:PIXEL_SIZE];
            mac0_weight = $signed(weights[2]);

            mac1_pixel  = pixel_win[5*PIXEL_SIZE+:PIXEL_SIZE];
            mac1_weight = $signed(weights[5]);

            mac2_pixel  = pixel_win[8*PIXEL_SIZE+:PIXEL_SIZE];
            mac2_weight = $signed(weights[8]);
        end

        default:
        begin
            mac0_pixel  = 'd0;
            mac0_weight = 'sd0;

            mac1_pixel  =  'd0;
            mac1_weight =  'sd0;

            mac2_pixel  =  'd0;
            mac2_weight =  'sd0;
        end
        endcase
    end

    always @(*) begin //Next State Logic
        next_state = state;
    
        case (state)

            IDLE:
            begin
                if (win_valid) 
                    next_state = LOAD0;

                else next_state = IDLE;
            end 

            LOAD0:
                next_state = LOAD1;

            LOAD1:
                next_state = LOAD2;

            LOAD2:
                next_state = WAIT;

            WAIT:
                next_state = SUM;

            SUM:
                next_state = DONE;

            DONE:
                next_state = IDLE;

            default: next_state = IDLE;
        endcase
    end

    always @(posedge clk) begin //State updater
        if (rst)
            state <= IDLE;
        else
            state <= next_state;
    end

    always @(posedge clk) begin
        if(rst) conv_sum <= 'd0;
        else if (state == SUM) conv_sum <= mac0_sum + mac1_sum + mac2_sum + bias[0];
    end

    always @(*) begin //Control signal controller
    
    mac0_valid_in = 0;
    mac1_valid_in = 0;
    mac2_valid_in = 0;

    next_win_req = 0;
    clear = 0;
    wr_valid = 0;
    
    case(state)
        IDLE:
        begin
            if (win_valid) next_win_req = 'd0;
            clear = 'd0;
        end

        LOAD0, LOAD1, LOAD2:
        begin
            mac0_valid_in = 'd1;
            mac1_valid_in = 'd1;
            mac2_valid_in = 'd1;
        end

        DONE:
        begin
            clear = 'd1;
            wr_valid = 'd1;
            next_win_req = 'd1;
        end

        default:; //does nothing

        endcase
    end
endmodule
