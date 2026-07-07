`timescale 1ns / 1ps

module tb_event_trigger_submodule();

    // Inputs
    reg clk=0;
    reg rst_n;
    reg CTR_zero;
    reg CTR_prd;
    reg CMPA_match_up;
    reg CMPA_match_down;
    reg CMPB_match_up;
    reg CMPB_match_down;
    
    // Config Registers
    reg [2:0] INTSEL;
    reg [1:0] INTPRD;
    reg [2:0] SOCASEL;
    reg [1:0] SOCAPRD;
    reg [2:0] SOCBSEL;
    reg [1:0] SOCBPRD;

    // Outputs
    wire EPWMxINT;
    wire EPWMxSOCA;
    wire EPWMxSOCB;

    // Instantiation
    event_trigger_submodule uut (
        .clk(clk),
        .rst_n(rst_n),
        .CTR_zero(CTR_zero),
        .CTR_prd(CTR_prd),
        .CMPA_match_up(CMPA_match_up),
        .CMPA_match_down(CMPA_match_down),
        .CMPB_match_up(CMPB_match_up),
        .CMPB_match_down(CMPB_match_down),
        .INTSEL(INTSEL),
        .INTPRD(INTPRD),
        .SOCASEL(SOCASEL),
        .SOCAPRD(SOCAPRD),
        .SOCBSEL(SOCBSEL),
        .SOCBPRD(SOCBPRD),
        .EPWMxINT(EPWMxINT),
        .EPWMxSOCA(EPWMxSOCA),
        .EPWMxSOCB(EPWMxSOCB)
    );

    // 100 MHz Clock Generation
    always #5 clk = ~clk;

    // Task to generate a 1-clock-cycle event pulse
    task pulse_signal;
        output reg sig;
        begin
            sig = 1'b1;
            #10;
            sig = 1'b0;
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

        // Configuration setup
        INTSEL  = 3'b001; // Select CTR_zero for CPU interrupt
        INTPRD  = 2'b11;  // Prescale: Fire on the 3rd event
        
        SOCASEL = 3'b100; // Select CMPA_match_up for ADC trigger
        SOCAPRD = 2'b01;  // Prescale: Fire on the 1st event (every time)
        
        SOCBSEL = 3'b000; // Disabled
        SOCBPRD = 2'b00;  // Disabled

        #20 rst_n = 1;

        // -----------------------
        // Simulate PWM Cycle 1
        // -----------------------
        #20 pulse_signal(CTR_zero);        // INT counter goes to 1. No output.
        #20 pulse_signal(CMPA_match_up);   // SOCA fires immediately.
        #20 pulse_signal(CTR_prd);
        #20 pulse_signal(CMPA_match_down);

        // -----------------------
        // Simulate PWM Cycle 2
        // -----------------------
        #20 pulse_signal(CTR_zero);        // INT counter goes to 2. No output.
        #20 pulse_signal(CMPA_match_up);   // SOCA fires immediately.
        #20 pulse_signal(CTR_prd);
        #20 pulse_signal(CMPA_match_down);

        // -----------------------
        // Simulate PWM Cycle 3
        // -----------------------
        #20 pulse_signal(CTR_zero);        // 3rd event! INT fires, counter resets to 0.
        #20 pulse_signal(CMPA_match_up);   // SOCA fires immediately.
        #20 pulse_signal(CTR_prd);
        #20 pulse_signal(CMPA_match_down);

        // -----------------------
        // Simulate PWM Cycle 4
        // -----------------------
        #20 pulse_signal(CTR_zero);        // INT counter goes to 1 again.
        
        #50 $finish;
    end
endmodule
