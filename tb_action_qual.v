`timescale 1ns / 1ps

module tb_action_qualifier_submodule();

    // Inputs
    reg clk=0;
    reg rst_n;
    reg CTR_zero;
    reg CTR_prd;
    reg CMPA_match_up;
    reg CMPA_match_down;
    reg CMPB_match_up;
    reg CMPB_match_down;
    reg [11:0] AQCTLA;
    reg [11:0] AQCTLB;

    // Outputs
    wire EPWMxA;
    wire EPWMxB;

    // Instantiation
    action_qualifier_submodule uut (
        .clk(clk),
        .rst_n(rst_n),
        .CTR_zero(CTR_zero),
        .CTR_prd(CTR_prd),
        .CMPA_match_up(CMPA_match_up),
        .CMPA_match_down(CMPA_match_down),
        .CMPB_match_up(CMPB_match_up),
        .CMPB_match_down(CMPB_match_down),
        .AQCTLA(AQCTLA),
        .AQCTLB(AQCTLB),
        .EPWMxA(EPWMxA),
        .EPWMxB(EPWMxB)
    );

    // 100 MHz Clock Gen
    always #5 clk = ~clk;

    // Task to pulse a signal for one clock cycle
    task pulse_signal;
        output reg target_signal;
        begin
            target_signal = 1'b1;
            #10;
            target_signal = 1'b0;
            #10;
        end
    endtask

    initial begin
        // Initialization
        clk = 0;
        rst_n = 0;
        CTR_zero = 0;
        CTR_prd = 0;
        CMPA_match_up = 0;
        CMPA_match_down = 0;
        CMPB_match_up = 0;
        CMPB_match_down = 0;
        
        // AQ Configuration Setup
        // Action: 00=Do Nothing, 01=Clear, 10=Set, 11=Toggle
        // Channel A: Set on CMPA Up (10), Clear on CMPA Down (01)
        AQCTLA = 12'b00_00_01_10_00_00; 
        
        // Channel B: Clear on CMPB Up (01), Set on CMPB Down (10)
        AQCTLB = 12'b10_01_00_00_00_00;

        #20 rst_n = 1;

        // Simulate a full PWM period cycle of events
        pulse_signal(CTR_zero);
        
        #30; // Wait for counter to reach CMPA
        pulse_signal(CMPA_match_up); // EPWMxA should go HIGH
        
        #30; // Wait for counter to reach CMPB
        pulse_signal(CMPB_match_up); // EPWMxB should go LOW
        
        #30; // Wait for counter to reach PRD
        pulse_signal(CTR_prd);
        
        #30; // Wait for counter to count down to CMPB
        pulse_signal(CMPB_match_down); // EPWMxB should go HIGH
        
        #30; // Wait for counter to count down to CMPA
        pulse_signal(CMPA_match_down); // EPWMxA should go LOW

        #50 $finish;
    end
endmodule
