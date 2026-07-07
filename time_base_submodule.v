`timescale 1ns / 1ps

module time_base_submodule (
    input  wire        clk,
    input  wire        rst_n,      // Active-low reset
    
    // inputs
    input  wire [15:0] TBPRD,      // Period Register 
    input  wire [1:0]  CTRMODE,    // 00: Up, 01: Down, 10: Up-Down, 11: Freeze
    input  wire [15:0] TBPHS,      // Phase offset value
    input  wire        SYNCI,      // Synchronization input pulse
    
    //outputs
    output wire [15:0] TBCTR,      // Current counter value
    output wire        CTR_dir,    // 1: Up, 0: Down
    output wire        CTR_zero,   // Pulse when TBCTR == 0
    output wire        CTR_prd,    // Pulse when TBCTR == TBPRD
    output wire        SYNCO       // Synchronization output pulse
);

    reg [15:0] state;
    reg [15:0] next_state;

    reg        current_dir; 
    reg        next_dir;
    reg [15:0] TBPRD_active; 

    always @(*) begin

        next_state = state;
        next_dir   = current_dir;

        case (CTRMODE)
            2'b00: begin // count-up mode
                next_dir = 1'b1; 
                if (state >= TBPRD_active) begin
                    next_state = 16'd0;
                end else begin
                    next_state = state + 1'b1;
                end
            end
            
            2'b01: begin // count-down mode
                next_dir = 1'b0; 
                if (state == 16'd0) begin
                    next_state = TBPRD_active;
                end else begin
                    next_state = state - 1'b1;
                end
            end
            
            2'b10: begin // up-down mode
                if (current_dir == 1'b1) begin
                    //counting up
                    if (state >= TBPRD_active) begin
                        next_state = state - 1'b1;
                        next_dir   = 1'b0; // switch to down
                    end else begin
                        next_state = state + 1'b1;
                    end
                end else begin
                    // counting down
                    if (state == 16'd0) begin
                        next_state = state + 1'b1;
                        next_dir   = 1'b1; // switch to up
                    end else begin
                        next_state = state - 1'b1;
                    end
                end
            end
            
            2'b11: begin // Freeze Mode
                next_state = state;
                next_dir   = current_dir;
            end
            
            default: begin
                next_state = state;
                next_dir   = current_dir;
            end
        endcase
    end


    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state        <= 16'd0;
            current_dir  <= 1'b1;  // Default to counting up
            TBPRD_active <= 16'd0;
        end 
        else if (SYNCI) begin
            // Hardware synchronization override
            state <= TBPHS;
        end 
        else begin
            // Normal operation: assign state <= next_state
            state       <= next_state;
            current_dir <= next_dir;
            
            // Shadow Register Update logic: Safe handoff at CTR = 0
            if (state == 16'd0) begin
                TBPRD_active <= TBPRD;
            end
        end
    end

    //output assignment
    assign TBCTR    = state;
    assign CTR_dir  = current_dir;
    
    // Generate 1-cycle pulses for Event Trigger and Action Qualifier
    assign CTR_zero = (state == 16'd0) ? 1'b1 : 1'b0;
    assign CTR_prd  = (state == TBPRD_active && TBPRD_active != 16'd0) ? 1'b1 : 1'b0;
    
    // Pass-through the sync signal for chaining multiple PWM modules
    assign SYNCO    = SYNCI;

endmodule
