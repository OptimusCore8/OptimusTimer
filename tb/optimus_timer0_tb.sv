`timescale 1ps/1ps

module tb;
    logic       clk;
    logic       rst;
    logic [2:0] addr;
    logic [7:0] wdata;
    logic [7:0] rdata;
    logic       we;
    logic       incap;
    logic       oc0a;
    logic       oc0b;

    optimus_timer0 dut (.*);

    // Register Address Constants
    localparam TIMCTRL00 = 3'h0;
    localparam TIMCTRL01 = 3'h1;
    localparam TIMFLAG0  = 3'h2;
    localparam TIMCNT0   = 3'h3;
    localparam OCR0A     = 3'h4;
    localparam OCR0B     = 3'h5;
    localparam TIMCAP0   = 3'h6;

    // 10ps Clock Period
    always begin
        #5 clk = ~clk;
    end

    // Helper Task: CPU Register Write
    task write_reg(input logic [2:0] reg_addr, input logic [7:0] data);
        begin
            @(posedge clk);
            addr  <= reg_addr;
            wdata <= data;
            we    <= 1'b1;
            @(posedge clk);
            we    <= 1'b0;
        end
    endtask

    // Helper Task: CPU Register Read
    task read_reg(input logic [2:0] reg_addr, output logic [7:0] data_out);
        begin
            @(posedge clk);
            addr     <= reg_addr;
            we       <= 1'b0;
            #1;
            data_out = rdata;
        end
    endtask

    // Helper Task: Clean Reset Between Tests
    task apply_reset();
        begin
            rst   <= 1'b1;
            we    <= 1'b0;
            incap <= 1'b0;
            #20;
            @(posedge clk);
            rst   <= 1'b0;
        end
    endtask

    logic [7:0] rx;

    initial begin
        clk   = 0;
        rst   = 1;
        addr  = 0;
        wdata = 0;
        we    = 0;
        incap = 0;

        $dumpfile("timer0.vcd");
        $dumpvars(1, tb);

        // ============================================================
        // TEST 1: Normal Mode (WGM=0) + Overflow (TOV0) + W1C Clear
        // ============================================================
        $display("--- TEST 1: Normal Mode & Overflow ---");
        apply_reset();
        write_reg(TIMCNT0,   8'hFC); // Preload counter near 0xFF
        write_reg(TIMCTRL00, 8'h00); // WGM = 000 (Normal)
        write_reg(TIMCTRL01, 8'h01); // CS = 0001 (/1 prescaler)
        #60;                         // Let it wrap FC -> FD -> FE -> FF -> 00
        read_reg(TIMFLAG0, rx);
        $display("TIMFLAG0 after overflow (expect bit0=1): %b", rx);
        write_reg(TIMFLAG0, 8'h01);  // W1C clear TOV0
        read_reg(TIMFLAG0, rx);
        $display("TIMFLAG0 after W1C clear (expect 0): %b", rx);

        // ============================================================
        // TEST 2: Prescaler /4 Check (CS=4'h2)
        // ============================================================
        $display("--- TEST 2: Prescaler /4 ---");
        apply_reset();
        write_reg(TIMCTRL01, 8'h02); // CS = 0010 (/4 prescaler)
        #160;                        // 16 clocks -> counter should reach 4
        read_reg(TIMCNT0, rx);
        $display("TIMCNT0 after 16 clocks at /4 (expect 4): %0d", rx);

        // ============================================================
        // TEST 3: CTC Mode (WGM=2, TOP=OCR0A) + OC0A Toggle
        // ============================================================
        $display("--- TEST 3: CTC Mode Toggle ---");
        apply_reset();
        write_reg(OCR0A,     8'd5);  // TOP = 5
        write_reg(TIMCTRL00, 8'h42); // COM0A=01 (Toggle), WGM=010 (CTC)
        write_reg(TIMCTRL01, 8'h01); // CS = 0001 (/1)
        #150;                        // Watch oc0a toggle every 6 ticks in GTKWave

        // ============================================================
        // TEST 4: Fast PWM (WGM=3, TOP=255) & Fast PWM (WGM=7, TOP=OCR0A)
        // ============================================================
        $display("--- TEST 4: Fast PWM Modes ---");
        apply_reset();
        write_reg(OCR0A,     8'd64); // ~25% duty cycle
        write_reg(TIMCTRL00, 8'h83); // COM0A=10 (Non-inverting), WGM=011 (Fast PWM)
        write_reg(TIMCTRL01, 8'h01); // CS = 0001 (/1)
        #3000;                       // Full 256-tick PWM period

        apply_reset();
        write_reg(OCR0A,     8'd20); // TOP = 20
        write_reg(OCR0B,     8'd5);  // 25% duty cycle on OC0B
        write_reg(TIMCTRL00, 8'h27); // COM0B=10, WGM=111 (Fast PWM TOP=OCR0A)
        write_reg(TIMCTRL01, 8'h01);
        #500;

        // ============================================================
        // TEST 5: Phase Correct PWM (WGM=1 & WGM=5)
        // ============================================================
        $display("--- TEST 5: Phase Correct PWM ---");
        apply_reset();
        write_reg(OCR0A,     8'd10); // TOP = 10
        write_reg(OCR0B,     8'd4);  // Compare B = 4
        write_reg(TIMCTRL00, 8'h25); // COM0B=10, WGM=101 (Phase Correct TOP=OCR0A)
        write_reg(TIMCTRL01, 8'h01);
        #500;

        // ============================================================
        // TEST 6: Custom Dual-Edge 12-Bit Input Capture (WGM=6)
        // ============================================================
        $display("--- TEST 6: Custom Dual-Edge 12-Bit Input Capture ---");
        apply_reset();
        write_reg(TIMCNT0,   8'hF0); // Start near 0xFF so we cross an overflow!
        write_reg(TIMCTRL00, 8'h06); // WGM = 110 (Custom Input Capture)
        write_reg(TIMCTRL01, 8'h31); // TCFEE=1, TCREE=1, CS=0001 (/1)

        #50;                         // Counter is around 0xF5
        @(posedge clk) incap <= 1'b1;// Rising edge -> latches OCR0A, sets TCRE
        #200;                        // Counter wraps past 0xFF -> increments TIMCAP0[7:4]
        @(posedge clk) incap <= 1'b0;// Falling edge -> latches OCR0B, sets TCFE
        #30;

        // Send a second pulse while locked -> should be IGNORED until flags cleared!
        @(posedge clk) incap <= 1'b1;
        #40;
        @(posedge clk) incap <= 1'b0;
        #20;

        read_reg(OCR0A, rx);
        $display("Captured Rising Edge  OCR0A   : 8'h%0h", rx);
        read_reg(OCR0B, rx);
        $display("Captured Falling Edge OCR0B   : 8'h%0h", rx);
        read_reg(TIMCAP0, rx);
        $display("Overflow Nibbles      TIMCAP0 : 8'h%0h (upper=fall ovf, lower=rise ovf)", rx);
        read_reg(TIMFLAG0, rx);
        $display("Flags                 TIMFLAG0: %b (expect TCRE=1, TCFE=1)", rx);

        // Clear TCRE & TCFE via W1C
        write_reg(TIMFLAG0, 8'hC0);
        read_reg(TIMFLAG0, rx);
        $display("Flags after W1C clear TIMFLAG0: %b", rx);

        #50;
        $finish;
    end
endmodule
