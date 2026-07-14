`timescale 1ns / 1ps

module AXI_PWM_top (
    // Clock and Reset
    input wire  S_AXI_ACLK,
    input wire  S_AXI_ARESETN,

    // AXI4-Lite Write Address Channel
    input wire [4:0] S_AXI_AWADDR,
    input wire  S_AXI_AWVALID,
    output wire S_AXI_AWREADY,

    // AXI4-Lite Write Data Channel
    input wire [31:0] S_AXI_WDATA,
    input wire [3:0] S_AXI_WSTRB,
    input wire  S_AXI_WVALID,
    output wire S_AXI_WREADY,

    // AXI4-Lite Write Response Channel
    output wire [1:0] S_AXI_BRESP,
    output wire S_AXI_BVALID,
    input wire  S_AXI_BREADY,

    // AXI4-Lite Read Address Channel
    input wire [4:0] S_AXI_ARADDR,
    input wire  S_AXI_ARVALID,
    output wire S_AXI_ARREADY,

    // AXI4-Lite Read Data Channel
    output wire [31:0] S_AXI_RDATA,
    output wire [1:0] S_AXI_RRESP,
    output wire S_AXI_RVALID,
    input wire  S_AXI_RREADY,

    // PWM External Outputs
    output wire EPWMxA,
    output wire EPWMxB
);

    // ------------------------------------------------------------------
    // AXI4-Lite Slave Registers (8 registers, 32-bit each)
    // ------------------------------------------------------------------
    reg [31:0] slv_reg0; // Time-Base
    reg [31:0] slv_reg1; // Counter Compare
    reg [31:0] slv_reg2; // Action Qualifier
    reg [31:0] slv_reg3; // Dead Band
    reg [31:0] slv_reg4; // Trip Zone
    reg [31:0] slv_reg5; // Event Trigger
    reg [31:0] slv_reg6; // Unused/Reserved
    reg [31:0] slv_reg7; // Unused/Reserved

    // AXI4-Lite Handshaking Signals
    reg awready_reg;
    reg wready_reg;
    reg bvalid_reg;
    reg arready_reg;
    reg rvalid_reg;
    reg [31:0] rdata_reg;

    assign S_AXI_AWREADY = awready_reg;
    assign S_AXI_WREADY  = wready_reg;
    assign S_AXI_BRESP   = 2'b00; // OKAY response
    assign S_AXI_BVALID  = bvalid_reg;
    assign S_AXI_ARREADY = arready_reg;
    assign S_AXI_RDATA   = rdata_reg;
    assign S_AXI_RRESP   = 2'b00; // OKAY response
    assign S_AXI_RVALID  = rvalid_reg;

    // Write State Machine
    always @(posedge S_AXI_ACLK or negedge S_AXI_ARESETN) begin
        if (!S_AXI_ARESETN) begin
            awready_reg <= 1'b0;
            wready_reg  <= 1'b0;
            bvalid_reg  <= 1'b0;
            slv_reg0 <= 0; slv_reg1 <= 0; slv_reg2 <= 0; slv_reg3 <= 0;
            slv_reg4 <= 0; slv_reg5 <= 0; slv_reg6 <= 0; slv_reg7 <= 0;
        end else begin
            // Address Ready
            if (~awready_reg && S_AXI_AWVALID && S_AXI_WVALID) begin
                awready_reg <= 1'b1;
            end else begin
                awready_reg <= 1'b0;
            end

            // Data Ready
            if (~wready_reg && S_AXI_WVALID && S_AXI_AWVALID) begin
                wready_reg <= 1'b1;
            end else begin
                wready_reg <= 1'b0;
            end

            // Write Data to Registers
            if (awready_reg && wready_reg) begin
                case (S_AXI_AWADDR[4:2])
                    3'h0: slv_reg0 <= S_AXI_WDATA;
                    3'h1: slv_reg1 <= S_AXI_WDATA;
                    3'h2: slv_reg2 <= S_AXI_WDATA;
                    3'h3: slv_reg3 <= S_AXI_WDATA;
                    3'h4: slv_reg4 <= S_AXI_WDATA;
                    3'h5: slv_reg5 <= S_AXI_WDATA;
                    3'h6: slv_reg6 <= S_AXI_WDATA;
                    3'h7: slv_reg7 <= S_AXI_WDATA;
                endcase
            end

            // Write Response
            if (awready_reg && wready_reg && ~bvalid_reg) begin
                bvalid_reg <= 1'b1;
            end else if (S_AXI_BREADY && bvalid_reg) begin
                bvalid_reg <= 1'b0;
            end
        end
    end

    // Read State Machine
    always @(posedge S_AXI_ACLK or negedge S_AXI_ARESETN) begin
        if (!S_AXI_ARESETN) begin
            arready_reg <= 1'b0;
            rvalid_reg  <= 1'b0;
            rdata_reg   <= 32'd0;
        end else begin
            // Read Address Ready
            if (~arready_reg && S_AXI_ARVALID) begin
                arready_reg <= 1'b1;
            end else begin
                arready_reg <= 1'b0;
            end

            // Read Data Validation
            if (arready_reg && ~rvalid_reg) begin
                rvalid_reg <= 1'b1;
                case (S_AXI_ARADDR[4:2])
                    3'h0: rdata_reg <= slv_reg0;
                    3'h1: rdata_reg <= slv_reg1;
                    3'h2: rdata_reg <= slv_reg2;
                    3'h3: rdata_reg <= slv_reg3;
                    3'h4: rdata_reg <= slv_reg4;
                    3'h5: rdata_reg <= slv_reg5;
                    3'h6: rdata_reg <= slv_reg6;
                    3'h7: rdata_reg <= slv_reg7;
                endcase
            end else if (S_AXI_RREADY && rvalid_reg) begin
                rvalid_reg <= 1'b0;
            end
        end
    end

    // ------------------------------------------------------------------
    // Submodule Instantiations
    // ------------------------------------------------------------------
    wire [15:0] tbctr_wire;
    wire ctr_dir_wire, ctr_zero_wire, ctr_prd_wire;
    wire cmpa_up_wire, cmpa_down_wire, cmpb_up_wire, cmpb_down_wire;
    wire epwmxa_aq_wire, epwmxb_aq_wire;
    wire epwmxa_db_wire, epwmxb_db_wire;

    time_base_submodule inst_tb (
        .clk(S_AXI_ACLK), .rst_n(S_AXI_ARESETN),
        .TBPRD(slv_reg0[15:0]), .CTRMODE(slv_reg0[17:16]), .TBPHS(slv_reg0[31:18]),
        .SYNCI(1'b0), .TBCTR(tbctr_wire), .CTR_dir(ctr_dir_wire),
        .CTR_zero(ctr_zero_wire), .CTR_prd(ctr_prd_wire), .SYNCO()
    );

    counter_compare_submodule inst_cc (
        .clk(S_AXI_ACLK), .rst_n(S_AXI_ARESETN),
        .TBCTR(tbctr_wire), .CTR_dir(ctr_dir_wire), .CTR_zero(ctr_zero_wire), .CTR_prd(ctr_prd_wire),
        .CMPA_shadow(slv_reg1[15:0]), .CMPB_shadow(slv_reg1[31:16]), .SHADOW_MODE(2'b00),
        .CMPA_match_up(cmpa_up_wire), .CMPA_match_down(cmpa_down_wire),
        .CMPB_match_up(cmpb_up_wire), .CMPB_match_down(cmpb_down_wire)
    );

    action_qualifier_submodule inst_aq (
        .clk(S_AXI_ACLK), .rst_n(S_AXI_ARESETN),
        .CTR_zero(ctr_zero_wire), .CTR_prd(ctr_prd_wire),
        .CMPA_match_up(cmpa_up_wire), .CMPA_match_down(cmpa_down_wire),
        .CMPB_match_up(cmpb_up_wire), .CMPB_match_down(cmpb_down_wire),
        .AQCTLA(slv_reg2[11:0]), .AQCTLB(slv_reg2[23:12]),
        .EPWMxA(epwmxa_aq_wire), .EPWMxB(epwmxb_aq_wire)
    );

    deadband inst_db (
        .clk(S_AXI_ACLK), .rst_n(S_AXI_ARESETN),
        .EPWMxA_in(epwmxa_aq_wire), .EPWMxB_in(epwmxb_aq_wire),
        .DBRED(slv_reg3[9:0]), .DBFED(slv_reg3[19:10]), .IN_MODE(slv_reg3[21:20]),
        .POL_sel(slv_reg3[23:22]), .OUT_mode(slv_reg3[25:24]),
        .EPWMxA_out(epwmxa_db_wire), .EPWMxB_out(epwmxb_db_wire)
    );

    trip_zone_submodule inst_tz (
        .clk(S_AXI_ACLK), .rst_n(S_AXI_ARESETN),
        .EPWMxA_in(epwmxa_db_wire), .EPWMxB_in(epwmxb_db_wire),
        .TZ_OSHT(1'b0), .TZ_CBC(1'b0), .CTR_zero(ctr_zero_wire),
        .CLR_OSHT(slv_reg4[4]), .TZCTL_A(slv_reg4[1:0]), .TZCTL_B(slv_reg4[3:2]),
        .EPWMxA_out(EPWMxA), .EPWMxB_out(EPWMxB), .EPWMxA_en(), .EPWMxB_en(), .TZ_INT()
    );

    event_trigger_submodule inst_et (
        .clk(S_AXI_ACLK), .rst_n(S_AXI_ARESETN),
        .CTR_zero(ctr_zero_wire), .CTR_prd(ctr_prd_wire),
        .CMPA_match_up(cmpa_up_wire), .CMPA_match_down(cmpa_down_wire),
        .CMPB_match_up(cmpb_up_wire), .CMPB_match_down(cmpb_down_wire),
        .INTSEL(slv_reg5[2:0]), .INTPRD(slv_reg5[4:3]), .SOCASEL(slv_reg5[7:5]),
        .SOCAPRD(slv_reg5[9:8]), .SOCBSEL(3'b000), .SOCBPRD(2'b00),
        .EPWMxINT(), .EPWMxSOCA(), .EPWMxSOCB()
    );

endmodule