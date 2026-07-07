`timescale 1ns / 1ps

module tb_deadband();

    reg clk=0;
    reg rst_n;

    // Simulated Inputs from Action Qualifier
    reg EPWMxA_in;
    reg EPWMxB_in;

    // Simulated Configuration Registers
    reg [9:0] DBRED;
    reg [9:0] DBFED;
    reg [1:0] IN_MODE;
    reg [1:0] POL_sel;
    reg [1:0] OUT_mode;

    // Outputs
    wire EPWMxA_out;
    wire EPWMxB_out;

    // Instantiation
    deadband uut (
        .clk(clk),
        .rst_n(rst_n),
        .EPWMxA_in(EPWMxA_in),
        .EPWMxB_in(EPWMxB_in),
        .DBRED(DBRED),
        .DBFED(DBFED),
        .IN_MODE(IN_MODE),
        .POL_sel(POL_sel),
        .OUT_mode(OUT_mode),
        .EPWMxA_out(EPWMxA_out),
        .EPWMxB_out(EPWMxB_out)
    );

    // 100 MHz Clock Generation
    always #5 clk = ~clk;

    initial begin
        // Initialization
        clk = 0;
        rst_n = 0;
        EPWMxA_in = 0;
        EPWMxB_in = 0; // Ignored in AHC mode, but kept at 0
        
        // Setup for Active High Complementary (AHC) Mode
        DBRED = 10'd5;       // Delay rising edge by 5 clock cycles
        DBFED = 10'd5;       // Delay falling edge by 5 clock cycles
        IN_MODE = 2'b00;     // EPWMxA_in is the source for both RED and FED
        OUT_mode = 2'b11;    // Enable delayed signals on both path A and path B
        POL_sel = 2'b10;     // Invert path B to make it complementary to path A

        #20 rst_n = 1;

        // Simulate Action Qualifier toggling EPWMxA_in HIGH
        #20;
        EPWMxA_in = 1'b1; 
        
        // At this point:
        // EPWMxB_out should drop LOW almost immediately.
        // EPWMxA_out should wait 5 clock cycles (50ns) before going HIGH.

        // Wait for the ideal PWM pulse width
        #200;

        // Simulate Action Qualifier toggling EPWMxA_in LOW
        EPWMxA_in = 1'b0;
        
        // At this point:
        // EPWMxA_out should drop LOW almost immediately.
        // EPWMxB_out should wait 5 clock cycles (50ns) before going HIGH.

        #100 $finish;
    end
endmodule