`timescale 1ns / 1ps

module trip_zone_submodule (
    input  wire        clk,
    input  wire        rst_n,

    // Inputs from Dead Band
    input  wire        EPWMxA_in,
    input  wire        EPWMxB_in,

    // Trip triggers (Hardware pins / comparators)
    input  wire        TZ_OSHT,
    input  wire        TZ_CBC,

    // Inputs from Time-Base and AXI4-Lite
    input  wire        CTR_zero,
    input  wire        CLR_OSHT, 
    
    // Configuration: 00=High-Z, 01=Force High, 10=Force Low, 11=Do Nothing
    input  wire [1:0]  TZCTL_A,
    input  wire [1:0]  TZCTL_B,

    // Outputs
    output reg         EPWMxA_out,
    output reg         EPWMxB_out,
    output reg         EPWMxA_en,  // Enable pin for top-level tri-state buffer
    output reg         EPWMxB_en,  // Enable pin for top-level tri-state buffer
    output wire        TZ_INT      // Interrupt to processor
);

    reg osht_flag;
    reg cbc_flag;

    // Trip event latching logic
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            osht_flag <= 1'b0;
            cbc_flag  <= 1'b0;
        end else begin
            // OSHT latch and software clear
            if (TZ_OSHT) begin
                osht_flag <= 1'b1;
            end else if (CLR_OSHT) begin
                osht_flag <= 1'b0;
            end

            // CBC latch and hardware auto-clear at CTR=0
            if (TZ_CBC) begin
                cbc_flag <= 1'b1;
            end else if (CTR_zero) begin
                cbc_flag <= 1'b0;
            end
        end
    end

    // Assert interrupt if either fault is active
    assign TZ_INT = osht_flag | cbc_flag;

    // Combinational override logic
    always @(*) begin
        // Default: Pass through signals and enable outputs
        EPWMxA_out = EPWMxA_in;
        EPWMxB_out = EPWMxB_in;
        EPWMxA_en  = 1'b1;
        EPWMxB_en  = 1'b1;

        if (osht_flag | cbc_flag) begin
            // Channel A Action Override
            case (TZCTL_A)
                2'b00: EPWMxA_en  = 1'b0; // High-Z (Disable output)
                2'b01: EPWMxA_out = 1'b1; // Force High
                2'b10: EPWMxA_out = 1'b0; // Force Low
                2'b11: ; // Do Nothing
                default : ;
            endcase

            // Channel B Action Override
            case (TZCTL_B)
                2'b00: EPWMxB_en  = 1'b0; // High-Z (Disable output)
                2'b01: EPWMxB_out = 1'b1; // Force High
                2'b10: EPWMxB_out = 1'b0; // Force Low
                2'b11: ; // Do Nothing
                default : ;
            endcase
        end
    end

endmodule
