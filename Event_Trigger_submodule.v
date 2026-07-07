`timescale 1ns / 1ps

module event_trigger_submodule (
    input  wire        clk,
    input  wire        rst_n,

    // Event Inputs from TB and CC modules
    input  wire        CTR_zero,
    input  wire        CTR_prd,
    input  wire        CMPA_match_up,
    input  wire        CMPA_match_down,
    input  wire        CMPB_match_up,
    input  wire        CMPB_match_down,

    // Configuration from AXI4-Lite
    input  wire [2:0]  INTSEL,   // Selects the interrupt event
    input  wire [1:0]  INTPRD,   // Prescale (00=Disable, 01=1st, 10=2nd, 11=3rd)
    input  wire [2:0]  SOCASEL,  // Selects the SOCA event
    input  wire [1:0]  SOCAPRD,  // Prescale for SOCA
    input  wire [2:0]  SOCBSEL,  // Selects the SOCB event
    input  wire [1:0]  SOCBPRD,  // Prescale for SOCB

    // Outputs
    output reg         EPWMxINT,
    output reg         EPWMxSOCA,
    output reg         EPWMxSOCB
);

    // Selected event wires
    reg int_event;
    reg soca_event;
    reg socb_event;

    // Event counters for prescaling
    reg [1:0] int_cnt;
    reg [1:0] soca_cnt;
    reg [1:0] socb_cnt;

    // Combinational block: Event Multiplexers
    always @(*) begin
        case (INTSEL)
            3'b001: int_event = CTR_zero;
            3'b010: int_event = CTR_prd;
            3'b011: int_event = CTR_zero | CTR_prd;
            3'b100: int_event = CMPA_match_up;
            3'b101: int_event = CMPA_match_down;
            3'b110: int_event = CMPB_match_up;
            3'b111: int_event = CMPB_match_down;
            default: int_event = 1'b0;
        endcase

        case (SOCASEL)
            3'b001: soca_event = CTR_zero;
            3'b010: soca_event = CTR_prd;
            3'b011: soca_event = CTR_zero | CTR_prd;
            3'b100: soca_event = CMPA_match_up;
            3'b101: soca_event = CMPA_match_down;
            3'b110: soca_event = CMPB_match_up;
            3'b111: soca_event = CMPB_match_down;
            default: soca_event = 1'b0;
        endcase

        case (SOCBSEL)
            3'b001: socb_event = CTR_zero;
            3'b010: socb_event = CTR_prd;
            3'b011: socb_event = CTR_zero | CTR_prd;
            3'b100: socb_event = CMPA_match_up;
            3'b101: socb_event = CMPA_match_down;
            3'b110: socb_event = CMPB_match_up;
            3'b111: socb_event = CMPB_match_down;
            default: socb_event = 1'b0;
        endcase
    end

    // Sequential block: Counters and Pulse Generation
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            int_cnt   <= 2'd0;
            soca_cnt  <= 2'd0;
            socb_cnt  <= 2'd0;
            EPWMxINT  <= 1'b0;
            EPWMxSOCA <= 1'b0;
            EPWMxSOCB <= 1'b0;
        end else begin
            // Default: keep outputs low to form a 1-cycle pulse
            EPWMxINT  <= 1'b0;
            EPWMxSOCA <= 1'b0;
            EPWMxSOCB <= 1'b0;

            // Interrupt Path Prescaler Logic
            if (INTPRD != 2'b00 && int_event) begin
                if (int_cnt >= INTPRD - 1'b1) begin
                    EPWMxINT <= 1'b1;
                    int_cnt  <= 2'd0; // Reset counter after firing
                end else begin
                    int_cnt <= int_cnt + 1'b1;
                end
            end

            // SOCA Path Prescaler Logic
            if (SOCAPRD != 2'b00 && soca_event) begin
                if (soca_cnt >= SOCAPRD - 1'b1) begin
                    EPWMxSOCA <= 1'b1;
                    soca_cnt  <= 2'd0; 
                end else begin
                    soca_cnt <= soca_cnt + 1'b1;
                end
            end

            // SOCB Path Prescaler Logic
            if (SOCBPRD != 2'b00 && socb_event) begin
                if (socb_cnt >= SOCBPRD - 1'b1) begin
                    EPWMxSOCB <= 1'b1;
                    socb_cnt  <= 2'd0; 
                end else begin
                    socb_cnt <= socb_cnt + 1'b1;
                end
            end
        end
    end

endmodule
