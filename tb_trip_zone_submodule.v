`timescale 1ns / 1ps

module tb_trip_zone_submodule();

    reg clk=0;
    reg rst_n;

    // Simulated Inputs
    reg EPWMxA_in;
    reg EPWMxB_in;
    reg TZ_OSHT;
    reg TZ_CBC;
    reg CTR_zero;
    reg CLR_OSHT;
    reg [1:0] TZCTL_A;
    reg [1:0] TZCTL_B;

    // Outputs
    wire EPWMxA_out;
    wire EPWMxB_out;
    wire EPWMxA_en;
    wire EPWMxB_en;
    wire TZ_INT;

    // Instantiation
    trip_zone_submodule uut (
        .clk(clk),
        .rst_n(rst_n),
        .EPWMxA_in(EPWMxA_in),
        .EPWMxB_in(EPWMxB_in),
        .TZ_OSHT(TZ_OSHT),
        .TZ_CBC(TZ_CBC),
        .CTR_zero(CTR_zero),
        .CLR_OSHT(CLR_OSHT),
        .TZCTL_A(TZCTL_A),
        .TZCTL_B(TZCTL_B),
        .EPWMxA_out(EPWMxA_out),
        .EPWMxB_out(EPWMxB_out),
        .EPWMxA_en(EPWMxA_en),
        .EPWMxB_en(EPWMxB_en),
        .TZ_INT(TZ_INT)
    );

    // 100 MHz Clock Generation
    always #5 clk = ~clk;

    // Background task to simulate an ideal incoming PWM wave
    always begin
        #25 EPWMxA_in = ~EPWMxA_in;
        EPWMxB_in = ~EPWMxA_in; // Complementary
    end

    initial begin
        // Initialization
        clk = 0;
        rst_n = 0;
        EPWMxA_in = 0;
        EPWMxB_in = 1;
        TZ_OSHT = 0;
        TZ_CBC = 0;
        CTR_zero = 0;
        CLR_OSHT = 0;
        
        // Configure TZ Actions: A -> Force Low (10), B -> High-Z (00)
        TZCTL_A = 2'b10;
        TZCTL_B = 2'b00;

        #20 rst_n = 1;
        #50; // Let normal PWM run

        // ----------------------------------------------------
        // Test 1: Cycle-by-Cycle (CBC) Fault
        // ----------------------------------------------------
        // Inject a transient CBC fault
        #12 TZ_CBC = 1; 
        #10 TZ_CBC = 0; 
        
        // Outputs should immediately reflect the fault state.
        // Wait some time to show it stays in fault state.
        #60; 

        // Simulate end of PWM period (CTR_zero pulse)
        CTR_zero = 1; 
        #10 CTR_zero = 0;
        
        // Outputs should immediately recover and resume normal PWM.
        #80;

        // ----------------------------------------------------
        // Test 2: One-Shot (OSHT) Fault
        // ----------------------------------------------------
        // Inject a catastrophic OSHT fault
        #17 TZ_OSHT = 1;
        #10 TZ_OSHT = 0;

        // Outputs should reflect fault state.
        #60;

        // Simulate end of PWM period (CTR_zero pulse)
        CTR_zero = 1; 
        #10 CTR_zero = 0;

        // Because it is OSHT, the CTR_zero pulse should NOT clear the fault.
        // Outputs should still be stuck.
        #80;

        // Simulate Microblaze software writing the clear register
        CLR_OSHT = 1;
        #10 CLR_OSHT = 0;

        // Outputs should now recover to normal PWM.
        #100 $finish;
    end

endmodule
