`timescale 1ns / 1ps

module counter_compare_submodule (
    input  wire        clk,
    input  wire        rst_n,

    // Inputs from Time Base module
    input  wire [15:0] TBCTR,
    input  wire        CTR_dir,   // 1 for Up, 0 for Down
    input  wire        CTR_zero,  // Pulse when TBCTR is 0
    input  wire        CTR_prd,   // Pulse when TBCTR is PRD

    // Inputs from AXI4 Lite Shadow Registers
    input  wire [15:0] CMPA_shadow,
    input  wire [15:0] CMPB_shadow,
    input  wire [1:0]  SHADOW_MODE, // 00: Load on Zero, 01: Load on PRD, 10: Load on Zero or PRD

    // Match Event Outputs to Action Qualifier
    output wire        CMPA_match_up,
    output wire        CMPA_match_down,
    output wire        CMPB_match_up,
    output wire        CMPB_match_down
);

    reg [15:0] CMPA_active;
    reg [15:0] CMPB_active;
    reg        load_condition;

    // Combinational logic to determine shadow register load timing
    always @(*) begin
        case (SHADOW_MODE)
            2'b00: load_condition = CTR_zero;
            2'b01: load_condition = CTR_prd;
            2'b10: load_condition = CTR_zero | CTR_prd;
            default: load_condition = 1'b0; 
        endcase
    end

    // Sequential block for shadow to active register transfer
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            CMPA_active <= 16'd0;
            CMPB_active <= 16'd0;
        end else if (load_condition) begin
            CMPA_active <= CMPA_shadow;
            CMPB_active <= CMPB_shadow;
        end
    end

    // Match event generation using direct boolean evaluation
    assign CMPA_match_up   = (TBCTR == CMPA_active) && (CTR_dir == 1'b1);
    assign CMPA_match_down = (TBCTR == CMPA_active) && (CTR_dir == 1'b0);
    
    assign CMPB_match_up   = (TBCTR == CMPB_active) && (CTR_dir == 1'b1);
    assign CMPB_match_down = (TBCTR == CMPB_active) && (CTR_dir == 1'b0);

endmodule
