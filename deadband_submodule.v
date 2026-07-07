`timescale 1ns / 1ps

module deadband(
    input wire clk,
    input wire rst_n, 

    //inputs from action qualifier
    input wire EPWMxA_in,
    input wire EPWMxB_in,

    //inputs from PS-processor
    input wire [9:0] DBRED,    // 10-bit Rising Edge Delay(RED)
    input wire [9:0] DBFED,    // 10-bit Falling Edge Delay(FED)
    input wire [1:0] IN_MODE,  // Decides the source for the delay counters
    input wire [1:0] POL_sel,  // Decides whether signals should be inverted 
    input wire [1:0] OUT_mode, // Lets u bypass deadband if required

    //outputs from the deadband submodule
    output reg EPWMxA_out, // Primary PWM signal
    output reg EPWMxB_out  // Secondary PWM signal
);

    // Internal wires for input routing based on IN_MODE
    wire red_in;
    wire fed_in;

    // IN_MODE: [1] controls FED source, [0] controls RED source. 
    // 0 = Route EPWMxA_in, 1 = Route EPWMxB_in
    assign red_in = (IN_MODE[0] == 1'b0) ? EPWMxA_in : EPWMxB_in;
    assign fed_in = (IN_MODE[1] == 1'b0) ? EPWMxA_in : EPWMxB_in;

    // Internal counters and state variables
    reg [9:0] red_cnt;
    reg [9:0] fed_cnt;
    reg       red_delayed;
    reg       fed_delayed;

    // Rising Edge Delay (RED) Logic
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            red_cnt     <= 10'd0;
            red_delayed <= 1'b0;
        end else begin
            if (red_in == 1'b0) begin
                red_cnt     <= 10'd0;
                red_delayed <= 1'b0;
            end else if (red_cnt < DBRED) begin
                red_cnt     <= red_cnt + 1'b1;
                red_delayed <= 1'b0; // Hold low until delay is met
            end else begin
                red_delayed <= 1'b1; // Delay met, allow signal to go high
            end
        end
    end

    // Falling Edge Delay (FED) Logic
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            fed_cnt     <= 10'd0;
            fed_delayed <= 1'b0;
        end else begin
            if (fed_in == 1'b1) begin
                fed_cnt     <= 10'd0;
                fed_delayed <= 1'b1;
            end else if (fed_cnt < DBFED) begin
                fed_cnt     <= fed_cnt + 1'b1;
                fed_delayed <= 1'b1; // Hold high until delay is met
            end else begin
                fed_delayed <= 1'b0; // Delay met, allow signal to go low
            end
        end
    end

    // Output multiplexers and polarity inversion
    wire path_A;
    wire path_B;

    // OUT_mode: [1] enables FED on path B, [0] enables RED on path A
    // 0 = Bypass (use ideal signal), 1 = Use delayed signal
    assign path_A = (OUT_mode[0] == 1'b1) ? red_delayed : EPWMxA_in;
    assign path_B = (OUT_mode[1] == 1'b1) ? fed_delayed : EPWMxB_in;

    // Final output assignment with Polarity Select applied to the flip-flops
    // POL_sel: [1] inverts path B, [0] inverts path A
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            EPWMxA_out <= 1'b0;
            EPWMxB_out <= 1'b0;
        end else begin
            EPWMxA_out <= (POL_sel[0] == 1'b1) ? ~path_A : path_A;
            EPWMxB_out <= (POL_sel[1] == 1'b1) ? ~path_B : path_B;
        end
    end

endmodule
