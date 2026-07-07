`timescale 1ns / 1ps

module action_qualifier_submodule (
    input  wire        clk,
    input  wire        rst_n,
    
    // Events from Time-Base
    input  wire        CTR_zero,
    input  wire        CTR_prd,
    
    // Events from Counter Compare
    input  wire        CMPA_match_up,
    input  wire        CMPA_match_down,
    input  wire        CMPB_match_up,
    input  wire        CMPB_match_down,
    
    // Configuration Registers (from AXI4-Lite)
    // [11:10]=CBD, [9:8]=CBU, [7:6]=CAD, [5:4]=CAU, [3:2]=PRD, [1:0]=ZRO
    // 00 = Do nothing, 01 = Clear, 10 = Set, 11 = Toggle
    input  wire [11:0] AQCTLA,
    input  wire [11:0] AQCTLB,
    
    // Output PWM signals
    output reg         EPWMxA,
    output reg         EPWMxB
);

    reg [1:0] action_A;
    reg [1:0] action_B;

    // Priority logic for Channel A (Highest priority at top of if-else chain)
    always @(*) begin
        action_A = 2'b00; 
        if (CMPB_match_down)      action_A = AQCTLA[11:10];
        else if (CMPB_match_up)   action_A = AQCTLA[9:8];
        else if (CMPA_match_down) action_A = AQCTLA[7:6];
        else if (CMPA_match_up)   action_A = AQCTLA[5:4];
        else if (CTR_prd)         action_A = AQCTLA[3:2];
        else if (CTR_zero)        action_A = AQCTLA[1:0];
    end

    // Priority logic for Channel B
    always @(*) begin
        action_B = 2'b00; 
        if (CMPB_match_down)      action_B = AQCTLB[11:10];
        else if (CMPB_match_up)   action_B = AQCTLB[9:8];
        else if (CMPA_match_down) action_B = AQCTLB[7:6];
        else if (CMPA_match_up)   action_B = AQCTLB[5:4];
        else if (CTR_prd)         action_B = AQCTLB[3:2];
        else if (CTR_zero)        action_B = AQCTLB[1:0];
    end

    // Output State Machine
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            EPWMxA <= 1'b0;
            EPWMxB <= 1'b0;
        end else begin
            // Apply action for EPWMxA
            case (action_A)
                2'b01:   EPWMxA <= 1'b0;
                2'b10:   EPWMxA <= 1'b1;
                2'b11:   EPWMxA <= ~EPWMxA;
                default: EPWMxA <= EPWMxA; 
            endcase
            
            // Apply action for EPWMxB
            case (action_B)
                2'b01:   EPWMxB <= 1'b0;
                2'b10:   EPWMxB <= 1'b1;
                2'b11:   EPWMxB <= ~EPWMxB;
                default: EPWMxB <= EPWMxB; 
            endcase
        end
    end

endmodule

