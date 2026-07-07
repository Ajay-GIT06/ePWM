`timescale 1ns / 1ps

module tb_time_base_submodule();
    // 1. Initialize clock at declaration to prevent Vivado XSim 'x' state propagation
    reg clk = 0; 
    
    reg rst_n, SYNCI;
    reg [15:0] TBPRD, TBPHS;
    reg [1:0] CTRMODE;
    
    wire [15:0] TBCTR;
    wire CTR_dir, CTR_zero, CTR_prd, SYNCO;

    time_base_submodule uut (
        .clk(clk), .rst_n(rst_n), .TBPRD(TBPRD), .CTRMODE(CTRMODE),
        .TBPHS(TBPHS), .SYNCI(SYNCI), .TBCTR(TBCTR), .CTR_dir(CTR_dir),
        .CTR_zero(CTR_zero), .CTR_prd(CTR_prd), .SYNCO(SYNCO)
    );

    // Clock generation now safely starts with clk = 0
    always #5 clk = ~clk;

    initial begin
        // 2. Removed clk = 0 from here
        rst_n = 0; TBPRD = 16'd10; CTRMODE = 2'b11; TBPHS = 16'd0; SYNCI = 0;
        $display("--- Starting Time-Base Tests ---");
        
        #20 rst_n = 1;

        // Test 1: Count-Up Mode
        CTRMODE = 2'b00; 
        #110; // Wait 11 clock cycles
        @(posedge clk); #1; // Sample immediately after the clock edge
        if (TBCTR == 16'd0 && CTR_dir == 1'b1) 
            $display("Test Case 1 (Count-Up reset): PASS");
        else 
            $display("Test Case 1 (Count-Up reset): FAIL (TBCTR=%d)", TBCTR);

        // Test 2: Hardware Sync Override
        SYNCI = 1; TBPHS = 16'd5;
        @(posedge clk); #1;
        SYNCI = 0;
        if (TBCTR == 16'd5) 
            $display("Test Case 2 (Hardware Sync): PASS");
        else 
            $display("Test Case 2 (Hardware Sync): FAIL (TBCTR=%d)", TBCTR);

        #50;
        $display("--- Time-Base Tests Complete ---");
        $stop;
    end
endmodule
