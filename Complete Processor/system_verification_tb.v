`timescale 1ns/1ps
`include "window_gen.v"
`include "line_buffer.v"
`include "pixel_rdr.v"
`include "image_memory.v"
`include "mac3.v"
`include "ReLU_func.v"
`include "feature_mat_mem.v"
`include "pool_addr_gen.v"
`include "max_pool.v"
`include "proc_img_mem.v"
`include "neuron.v"
`include "arg_max_func.v"

module system_verification_tb;

parameter PIXEL_SIZE = 8, WT_BI_SIZE = 12;
parameter IMG_ROW = 16, IMG_COL = 16;
parameter FT_ROW = IMG_ROW - 3 + 1, FT_COL = IMG_COL - 3 + 1;
parameter POOL_ROW = FT_ROW/2, POOL_COL = FT_ROW/2;

reg clk;
reg [31:0] cycles = 'd0;
reg rst;
reg lb_st;

wire [PIXEL_SIZE-1:0] row_in_stream;
wire pixel_valid;
wire [PIXEL_SIZE-1:0] img_rd_addr;
wire [PIXEL_SIZE-1:0] pixel_in;

wire [PIXEL_SIZE*IMG_COL-1:0] row_a_reg;
wire [PIXEL_SIZE*IMG_COL-1:0] row_b_reg;
wire [PIXEL_SIZE*IMG_COL-1:0] row_c_reg;
wire rows_rdy;
wire pixel_req;

wire [9*PIXEL_SIZE-1:0] window;
wire win_set_done;
wire win_valid;
wire next_win_req;

wire signed [WT_BI_SIZE-1:0] bias0;
wire [(9*WT_BI_SIZE)-1:0] weights0;
wire signed [WT_BI_SIZE-1:0] bias1;
wire [(9*WT_BI_SIZE)-1:0] weights1;

wire signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] conv_sum0;
wire wr_valid_0;
wire signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] conv_sum1;
wire wr_valid_1;

wire signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] final_sum0;
wire [7:0] ft_rd_addr0;
wire ft_rd_valid0;
wire signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] ft_rd_data0;
wire ft_mem_full0;
wire signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] final_sum1;
wire [7:0] ft_rd_addr1;
wire ft_rd_valid1;
wire signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] ft_rd_data1;
wire ft_mem_full1;

wire pool_done0;
wire ft_rd_data_valid0;
wire pool_done1;
wire ft_rd_data_valid1;

wire [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] max_out0;
wire max_valid0;
wire [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] max_out1;
wire max_valid1;

wire [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] proc_img_rd_data0;
wire proc_img_mem_full0;
wire [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] proc_img_rd_data1;
wire proc_img_mem_full1;

reg signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] exp_conv0 [0:FT_ROW*FT_COL-1];
reg signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] exp_relu0 [0:FT_ROW*FT_COL-1];
reg signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] exp_pool0 [0:POOL_ROW*POOL_COL-1];
integer conv_idx0;
reg signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] exp_conv1 [0:FT_ROW*FT_COL-1];
reg signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] exp_relu1 [0:FT_ROW*FT_COL-1];
reg signed [(PIXEL_SIZE + WT_BI_SIZE + 4)-1:0] exp_pool1 [0:POOL_ROW*POOL_COL-1];
integer conv_idx1;
integer conv_errors0, relu_errors0, pool_errors0;
integer conv_errors1, relu_errors1, pool_errors1;

wire nxt_rd_req, nxt_rd_req0, nxt_rd_req1, nxt_rd_req2;
assign nxt_rd_req = nxt_rd_req0 && nxt_rd_req1 && nxt_rd_req2;

wire nxt_rd_req_gated0;
wire nxt_rd_req_gated1;
assign nxt_rd_req_gated0 = nxt_rd_req && (tb_neuron_0.req_cnt <= POOL_ROW*POOL_COL);
assign nxt_rd_req_gated1 = nxt_rd_req && (tb_neuron_0.req_cnt > POOL_ROW*POOL_COL);

image_memory #(.FILE_NAME("../Complete Processor/mem_files/image.mem"),
                .PIXEL_SIZE(PIXEL_SIZE), .IMG_ROW(IMG_ROW), .IMG_COL(IMG_COL))
            tb_mem (.clk(clk), .rst(rst), .rd_addr(img_rd_addr), .pixel_out(pixel_in));
pixel_rdr #(.PIXEL_SIZE(PIXEL_SIZE)) 
            tb_rdr (.pixel_out(row_in_stream), .pixel_valid(pixel_valid), .rd_addr(img_rd_addr), .clk(clk), .rst(rst),
                    .pixel_in(pixel_in), .pixel_req(pixel_req));
line_buffer #(.PIXEL_SIZE(PIXEL_SIZE), .IMG_ROW(IMG_ROW), .IMG_COL(IMG_COL))
            tb_lb (.clk(clk), .rst(rst), .lb_st(lb_st), .row_in_stream(row_in_stream),
                    .pixel_valid(pixel_valid), .win_set_done(win_set_done),
                    .row_a_reg(row_a_reg), .row_b_reg(row_b_reg), .row_c_reg(row_c_reg),
                    .rows_rdy(rows_rdy), .pixel_req(pixel_req));
window_gen #(.PIXEL_SIZE(PIXEL_SIZE), .IMG_ROW(IMG_ROW), .IMG_COL(IMG_COL))
            tb_win_gen (.clk(clk), .rst(rst), .row_a_reg(row_a_reg), .row_b_reg(row_b_reg), .row_c_reg(row_c_reg),
                        .rows_rdy(rows_rdy), .next_win_req(next_win_req),
                        .window(window), .win_set_done(win_set_done), .win_valid(win_valid));
                        
mac_int #(.WT_FILE_NAME("../Complete Processor/mem_files/weights_c0.mem"),
            .BIAS_FILE_NAME("../Complete Processor/mem_files/bias_c0.mem"),
            .PIXEL_SIZE(PIXEL_SIZE), .WT_BI_SIZE(WT_BI_SIZE))
                tb_mac_0 (.clk(clk), .rst(rst), 
                    .pixel_win(window), .win_valid(win_valid),
                    .conv_sum(conv_sum0), .next_win_req(next_win_req), .wr_valid(wr_valid_0));
ReLU_func #(.PIXEL_SIZE(PIXEL_SIZE), .WT_BI_SIZE(WT_BI_SIZE))
                tb_ReLU_0 (.in(conv_sum0), .out(final_sum0));

feature_mat_mem #(.PIXEL_SIZE(PIXEL_SIZE), .WT_BI_SIZE(WT_BI_SIZE), .FT_ROW(FT_ROW), .FT_COL(FT_COL))
                tb_feature_mat_mem_0 (.clk(clk), .rst(rst), .wr_valid(wr_valid_0), .wr_data(final_sum0),
                                        .rd_addr(ft_rd_addr0), .rd_valid(ft_rd_valid0), .rd_data_valid(ft_rd_data_valid0),
                                        .rd_data(ft_rd_data0), .mem_full(ft_mem_full0));
pool_addr_gen #(.FT_COL(FT_COL), .FT_ROW(FT_ROW))
                tb_pool_addr_gen_0 (.clk(clk), .rst(rst), .ft_mem_full(ft_mem_full0),
                                .rd_addr(ft_rd_addr0), .rd_valid(ft_rd_valid0), .pool_done(pool_done0));
max_pool #(.PIXEL_SIZE(PIXEL_SIZE), .WT_BI_SIZE(WT_BI_SIZE))
                tb_max_pool_0 (.clk(clk), .rst(rst), .feature_data(ft_rd_data0), .feature_valid(ft_rd_data_valid0),
                        .max_out(max_out0), .max_valid(max_valid0));
proc_img_mem #(.PIXEL_SIZE(PIXEL_SIZE), .WT_BI_SIZE(WT_BI_SIZE), .POOL_ROW(POOL_ROW), .POOL_COL(POOL_COL))
                tb_proc_img_mem_0 (.clk(clk), .rst(rst),
                                .wr_data(max_out0), .wr_valid(max_valid0),
                                .rd_data(proc_img_rd_data0), .mem_full(proc_img_mem_full0), 
                                .nxt_rd_req(nxt_rd_req_gated0));


mac_int #(.WT_FILE_NAME("../Complete Processor/mem_files/weights_c1.mem"),
            .BIAS_FILE_NAME("../Complete Processor/mem_files/bias_c1.mem"),
            .PIXEL_SIZE(PIXEL_SIZE), .WT_BI_SIZE(WT_BI_SIZE))
                tb_mac_1 (.clk(clk), .rst(rst),
                    .pixel_win(window), .win_valid(win_valid),
                    .conv_sum(conv_sum1), .next_win_req(next_win_req), .wr_valid(wr_valid_1));
ReLU_func #(.PIXEL_SIZE(PIXEL_SIZE), .WT_BI_SIZE(WT_BI_SIZE))
                tb_ReLU_1 (.in(conv_sum1), .out(final_sum1));

feature_mat_mem #(.PIXEL_SIZE(PIXEL_SIZE), .WT_BI_SIZE(WT_BI_SIZE), .FT_ROW(FT_ROW), .FT_COL(FT_COL))
                tb_feature_mat_mem_1 (.clk(clk), .rst(rst), .wr_valid(wr_valid_1), .wr_data(final_sum1),
                                        .rd_addr(ft_rd_addr1), .rd_valid(ft_rd_valid1), .rd_data_valid(ft_rd_data_valid1),
                                        .rd_data(ft_rd_data1), .mem_full(ft_mem_full1));
pool_addr_gen #(.FT_COL(FT_COL), .FT_ROW(FT_ROW))
                tb_pool_addr_gen_1 (.clk(clk), .rst(rst), .ft_mem_full(ft_mem_full1),
                                .rd_addr(ft_rd_addr1), .rd_valid(ft_rd_valid1), .pool_done(pool_done1));
max_pool #(.PIXEL_SIZE(PIXEL_SIZE), .WT_BI_SIZE(WT_BI_SIZE))
                tb_max_pool_1 (.clk(clk), .rst(rst), .feature_data(ft_rd_data1), .feature_valid(ft_rd_data_valid1),
                        .max_out(max_out1), .max_valid(max_valid1));
proc_img_mem #(.PIXEL_SIZE(PIXEL_SIZE), .WT_BI_SIZE(WT_BI_SIZE), .POOL_ROW(POOL_ROW), .POOL_COL(POOL_COL))
                tb_proc_img_mem_1 (.clk(clk), .rst(rst),
                                .wr_data(max_out1), .wr_valid(max_valid1),
                                .rd_data(proc_img_rd_data1), .mem_full(proc_img_mem_full1), 
                                .nxt_rd_req(nxt_rd_req_gated1));

wire signed [(((PIXEL_SIZE + WT_BI_SIZE + 4) + WT_BI_SIZE) + 8)-1:0] nop0;
wire nop0_valid;
wire signed [(((PIXEL_SIZE + WT_BI_SIZE + 4) + WT_BI_SIZE) + 8)-1:0] nop1;
wire nop1_valid;
wire signed [(((PIXEL_SIZE + WT_BI_SIZE + 4) + WT_BI_SIZE) + 8)-1:0] nop2;
wire nop2_valid;

reg signed [(((PIXEL_SIZE + WT_BI_SIZE + 4) + WT_BI_SIZE) + 8)-1:0] exp_neu0 [0:0];
reg signed [(((PIXEL_SIZE + WT_BI_SIZE + 4) + WT_BI_SIZE) + 8)-1:0] exp_neu1 [0:0];
reg signed [(((PIXEL_SIZE + WT_BI_SIZE + 4) + WT_BI_SIZE) + 8)-1:0] exp_neu2 [0:0];

wire [23:0] neuron_input_mux;
assign neuron_input_mux = (tb_neuron_0.wt_addr < POOL_ROW*POOL_COL) ? proc_img_rd_data0 : proc_img_rd_data1;

neuron #(.WT_FILE_NAME("../Complete Processor/mem_files/weights_n0.mem"),
        .BIAS_FILE_NAME("../Complete Processor/mem_files/bias_n0.mem"),
        .PIXEL_SIZE(PIXEL_SIZE), .WT_BI_SIZE(WT_BI_SIZE), .POOL_ROW(POOL_ROW), .POOL_COL(POOL_COL))
                tb_neuron_0 (.clk(clk), .rst(rst),
                        .neuron_output(nop0), .output_valid(nop0_valid), .nxt_rd_req(nxt_rd_req0), 
                        .neuron_input(neuron_input_mux),
                        .start_mac((proc_img_mem_full0 && proc_img_mem_full1)));
neuron #(.WT_FILE_NAME("../Complete Processor/mem_files/weights_n1.mem"),
        .BIAS_FILE_NAME("../Complete Processor/mem_files/bias_n1.mem"),
        .PIXEL_SIZE(PIXEL_SIZE), .WT_BI_SIZE(WT_BI_SIZE), .POOL_ROW(POOL_ROW), .POOL_COL(POOL_COL))
                tb_neuron_1 (.clk(clk), .rst(rst),
                        .neuron_output(nop1), .output_valid(nop1_valid), .nxt_rd_req(nxt_rd_req1), 
                        .neuron_input(neuron_input_mux),
                        .start_mac((proc_img_mem_full0 && proc_img_mem_full1)));
neuron #(.WT_FILE_NAME("../Complete Processor/mem_files/weights_n2.mem"),
        .BIAS_FILE_NAME("../Complete Processor/mem_files/bias_n2.mem"),
        .PIXEL_SIZE(PIXEL_SIZE), .WT_BI_SIZE(WT_BI_SIZE), .POOL_ROW(POOL_ROW), .POOL_COL(POOL_COL))
                tb_neuron_2 (.clk(clk), .rst(rst),
                        .neuron_output(nop2), .output_valid(nop2_valid), .nxt_rd_req(nxt_rd_req2), 
                        .neuron_input(neuron_input_mux),
                        .start_mac((proc_img_mem_full0 && proc_img_mem_full1)));
                        
arg_max_func #(.PIXEL_SIZE(PIXEL_SIZE), .WT_BI_SIZE(WT_BI_SIZE), .POOL_ROW(POOL_ROW), .POOL_COL(POOL_COL))
                arg_max_0 (.score1(nop0), .score1_valid(nop0_valid),
                        .score2(nop1), .score2_valid(nop1_valid),
                        .score3(nop2), .score3_valid(nop2_valid), .rst(rst), .clk(clk));

initial begin
    clk = 0;
    forever #5 clk = ~clk;
end

always @(posedge clk) begin
    cycles <= cycles + 1;
end

initial begin
    $readmemb("../Complete Processor/mem_files/conv0_expected.mem", exp_conv0);
    $readmemb("../Complete Processor/mem_files/relu0_expected.mem", exp_relu0);
    $readmemb("../Complete Processor/mem_files/pool0_expected.mem", exp_pool0);
    $readmemb("../Complete Processor/mem_files/conv1_expected.mem", exp_conv1);
    $readmemb("../Complete Processor/mem_files/relu1_expected.mem", exp_relu1);
    $readmemb("../Complete Processor/mem_files/pool1_expected.mem", exp_pool1);
    
    conv_idx0 = 0; conv_errors0 = 0; relu_errors0 = 0; pool_errors0 = 0;
    conv_idx1 = 0; conv_errors1 = 0; relu_errors1 = 0; pool_errors1 = 0;

    rst = 1;
    lb_st = 0;
    #25; rst = 'd0;
    #20;
    lb_st = 1;
    #10; lb_st = 0;

    $display("-----------------------------------------------------------");
    $display("   STARTING FULL PIPELINE HARDWARE VERIFICATION            ");
    $display("-----------------------------------------------------------");

    wait(proc_img_mem_full0 == 1'b1 && proc_img_mem_full1 == 1'b1);
    #50; 
        
    $display("\nChecking Final Max-Pool Matrix (7x7) against Expected for PATH 1...");
    for (integer i = 0; i < POOL_ROW*POOL_COL; i = i + 1) begin
        if (tb_proc_img_mem_0.proc_img_arr[i] !== exp_pool0[i]) begin
            $display("  [POOL ERROR for PATH 1] Index %0d: Expected = %0d, Got = %0d", i, exp_pool0[i], tb_proc_img_mem_0.proc_img_arr[i]);
            pool_errors0 = pool_errors0 + 1;
        end
    end

    $display("\nChecking Final Max-Pool Matrix (7x7) against Expected for PATH 2...");
    for (integer j = 0; j < POOL_ROW*POOL_COL; j = j + 1) begin
        if (tb_proc_img_mem_1.proc_img_arr[j] !== exp_pool1[j]) begin
            $display("  [POOL ERROR for PATH 2] Index %0d: Expected = %0d, Got = %0d", j, exp_pool1[j], tb_proc_img_mem_1.proc_img_arr[j]);
            pool_errors1 = pool_errors1 + 1;
        end
    end

    $display("\n===================================================");
    $display("               VERIFICATION SUMMARY                ");
    $display("===================================================");
    $display(" PATH 1 -> CONV ERRORS: %0d/%0d | ReLU ERRORS: %0d/%0d | POOL ERRORS: %0d/%0d", conv_errors0, FT_ROW*FT_COL, relu_errors0, FT_ROW*FT_COL, pool_errors0, POOL_ROW*POOL_COL);
    $display(" PATH 2 -> CONV ERRORS: %0d/%0d | ReLU ERRORS: %0d/%0d | POOL ERRORS: %0d/%0d", conv_errors1, FT_ROW*FT_COL, relu_errors1, FT_ROW*FT_COL, pool_errors1, POOL_ROW*POOL_COL);
    
    if (conv_errors0 == 0 &&  pool_errors0 == 0 && 
        conv_errors1 == 0 && pool_errors1 == 0) begin
        $display("\n    STATUS: [ SUCCESS! ALL CLEAR FOR BOTH PATHS ]");
    end
    
    else begin
        $display("\n    STATUS: [ FAILED! CHECK MODULES ]");
    end
    
    $display("=======================================================\n");

    $display("Waiting for neural network classification...");

    $readmemb("../Complete Processor/mem_files/neuron0_expected.mem", exp_neu0);
    $readmemb("../Complete Processor/mem_files/neuron1_expected.mem", exp_neu1);
    $readmemb("../Complete Processor/mem_files/neuron2_expected.mem", exp_neu2);
    wait(arg_max_0.score1_valid && arg_max_0.score2_valid && arg_max_0.score3_valid);
    if (nop0 == exp_neu0[0]) $display("Neuron 1 output valid.");
    else $display("Neuron 1 Output is INVALID.");
    if (nop1 == exp_neu1[0]) $display("Neuron 2 output valid.");
    else $display("Neuron 2 Output is INVALID.");
    if (nop2 == exp_neu2[0]) $display("Neuron 3 output valid.");
    else $display("Neuron 3 Output is INVALID.");
    #25; 
    
    $display("Simulation completed in %0d clock cycles.", cycles);
    $finish;
end

always @(posedge clk) begin
    if (wr_valid_0) begin
        if (conv_sum0 !== exp_conv0[conv_idx0]) begin
            $display("  [CONV ERROR for Path 1] Window %0d: Expected = %0d, Got = %0d", conv_idx0, exp_conv0[conv_idx0], conv_sum0);
            conv_errors0 = conv_errors0 + 1;
        end
           
        if (final_sum0 !== exp_relu0[conv_idx0]) begin
            $display("  [RELU ERROR] Window %0d: Expected = %0d, Got = %0d", conv_idx0, exp_relu0[conv_idx0], final_sum0);
            relu_errors0 = relu_errors0 + 1;
        end
        
        conv_idx0 = conv_idx0 + 1;
    end

    if (wr_valid_1) begin
        if (conv_sum1 !== exp_conv1[conv_idx1]) begin
            $display("  [CONV ERROR for Path 2] Window %0d: Expected = %0d, Got = %0d", conv_idx1, exp_conv1[conv_idx1], conv_sum1);
            conv_errors1 = conv_errors1 + 1;
        end

        if (final_sum1 !== exp_relu1[conv_idx1]) begin
            $display("  [RELU ERROR] Window %0d: Expected = %0d, Got = %0d", conv_idx1, exp_relu1[conv_idx1], final_sum1);
            relu_errors1 = relu_errors1 + 1;
        end

        conv_idx1 = conv_idx1 + 1;
    end
end

initial begin
    #25000;
    $display("TIMEOUT REACHED: Simulation forcibly stopped.");
    $finish;
end

initial begin
    $dumpfile("system_verification.vcd");
    $dumpvars(0, system_verification_tb);
end
endmodule