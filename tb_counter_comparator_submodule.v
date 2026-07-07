`timescale 1ns / 1ps

module tb_counter_compare_submodule();

    // Inputs
    reg clk=0;
    reg rst_n;
    reg [15:0] TBCTR;
    reg        CTR_dir;
    reg        CTR_zero;
    reg        CTR_prd;
    reg [15:0] CMPA_shadow;
    reg [15:0] CMPB_shadow;
    reg [1:0]  SHADOW_MODE;

    // Outputs
    wire CMPA_match_up;
    wire CMPA_match_down;
    wire CMPB_match_up;
    wire CMPB_match_down;

    // Instantiation
    counter_compare_submodule uut (
        .clk(clk),
        .rst_n(rst_n),
        .TBCTR(TBCTR),
        .CTR_dir(CTR_dir),
        .CTR_zero(CTR_zero),
        .CTR_prd(CTR_prd),
        .CMPA_shadow(CMPA_shadow),
        .CMPB_shadow(CMPB_shadow),
        .SHADOW_MODE(SHADOW_MODE),
        .CMPA_match_up(CMPA_match_up),
        .CMPA_match_down(CMPA_match_down),
        .CMPB_match_up(CMPB_match_up),
        .CMPB_match_down(CMPB_match_down)
    );

    // 100 MHz Clock Gen
    always #5 clk = ~clk;

    initial begin
        // Initialization
        clk = 0;
        rst_n = 0;
        TBCTR = 16'd0;
        CTR_dir = 1'b1; 
        CTR_zero = 0;
        CTR_prd = 0;
        CMPA_shadow = 16'd5;
        CMPB_shadow = 16'd8;
        SHADOW_MODE = 2'b00; // Load on CTR_zero

        #20 rst_n = 1;

        // Trigger Shadow Load
        #10 CTR_zero = 1;
        #10 CTR_zero = 0;

        // Simulate Up-Count Phase
        #10 TBCTR = 16'd4;
        #10 TBCTR = 16'd5; // CMPA_match_up triggers
        #10 TBCTR = 16'd6;
        #10 TBCTR = 16'd7;
        #10 TBCTR = 16'd8; // CMPB_match_up triggers
        #10 TBCTR = 16'd9;
        
        #10 CTR_prd = 1; // Reached simulated period
        #10 CTR_prd = 0;

        // Simulate Down-Count Phase
        CTR_dir = 1'b0; 
        #10 TBCTR = 16'd9;
        #10 TBCTR = 16'd8; // CMPB_match_down triggers
        #10 TBCTR = 16'd7;
        #10 TBCTR = 16'd6;
        #10 TBCTR = 16'd5; // CMPA_match_down triggers
        #10 TBCTR = 16'd4;

        $finish;
    end
endmodule   
