#include "xparameters.h"
#include "xil_io.h"
#include "xil_printf.h"
#include "sleep.h"

// ------------------------------------------------------------------
// Base Address and Register Offsets
// ------------------------------------------------------------------
// Base Address matched to your Vivado Address Editor
#define PWM_BASE_ADDR 0x00010000

// Register Byte Offsets (AXI increments by 4 bytes per 32-bit register)
#define REG_TB_OFFSET 0x00 // slv_reg0 (Time-Base)
#define REG_CC_OFFSET 0x04 // slv_reg1 (Counter Compare)
#define REG_AQ_OFFSET 0x08 // slv_reg2 (Action Qualifier)
#define REG_DB_OFFSET 0x0C // slv_reg3 (Dead Band)
#define REG_TZ_OFFSET 0x10 // slv_reg4 (Trip Zone)
#define REG_ET_OFFSET 0x14 // slv_reg5 (Event Trigger)

int main() {
    xil_printf("\r\n===============================================\r\n");
    xil_printf("   Initializing Custom AXI ePWM Module\r\n");
    xil_printf("===============================================\r\n");

    // ---------------------------------------------------------
    // 1. Time-Base Configuration
    // ---------------------------------------------------------
    // PRD = 20 (0x14), Mode = Up-Down (bit 16 = 1, bit 17 = 0)
    // Hex formulation: 0x00020000 | 0x00000014 = 0x00020014
    Xil_Out32(PWM_BASE_ADDR + REG_TB_OFFSET, 0x00020014);
    xil_printf("[SUCCESS] Time-Base Configured (400ns Period).\r\n");

    // ---------------------------------------------------------
    // 2. Counter Compare Configuration
    // ---------------------------------------------------------
    // CMPA = 10 (0x0A)
    Xil_Out32(PWM_BASE_ADDR + REG_CC_OFFSET, 0x0000000A);
    xil_printf("[SUCCESS] Counter Compare Configured (50%% Duty Cycle base).\r\n");

    // ---------------------------------------------------------
    // 3. Action Qualifier Configuration
    // ---------------------------------------------------------
    // EPWMxA: Set High on CAU (10 at bits 5:4), Clear Low on CAD (01 at bits 7:6) -> 0x060
    // EPWMxB: Clear Low on CAU (01 at bits 17:16), Set High on CAD (10 at bits 19:18) -> 0x0A0000
    // Combined Hex: 0x000A0060
    Xil_Out32(PWM_BASE_ADDR + REG_AQ_OFFSET, 0x000A0060);
    xil_printf("[SUCCESS] Action Qualifier Configured.\r\n");

    // ---------------------------------------------------------
    // 4. Dead Band Configuration
    // ---------------------------------------------------------
    // DBRED = 5 (0x005), DBFED = 5 (0x005)
    // IN_MODE = 00 (A is source), POL_sel = 10 (Invert B), OUT_mode = 11 (Enable RED/FED)
    // Combined Hex: 0x03801405
    Xil_Out32(PWM_BASE_ADDR + REG_DB_OFFSET, 0x03801405);
    xil_printf("[SUCCESS] Dead Band Configured (50ns Delay).\r\n");

    xil_printf("\r\nSystem Active! Outputting to PMOD JC pins...\r\n");

    // ---------------------------------------------------------
    // Main Operating Loop
    // ---------------------------------------------------------
    // Infinite loop to keep the processor running and maintaining the hardware state
    while(1) {
        // Sleep for 1 second to prevent the processor from polling excessively
        usleep(1000000);
    }

    return 0;
}
