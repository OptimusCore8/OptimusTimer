module optimus_timer0(
    input logic clk,
    input logic rst,

    //8 bit CPU BUS INTERFACE

    input logic [2:0] addr,
    output logic [7:0] rdata,
    input logic [7:0] wdata,
    input logic we,

    //External inputs and outputs 
    input logic incap,
    output logic oc0a,
    output logic oc0b
);
// Register Addresses
localparam TIMCTRL00=3'h0;
localparam TIMCTRL01=3'h1;
localparam TIMFLAG0=3'h2;
localparam TIMCNT0=3'h3;
localparam OCR0A=3'h4;
localparam OCR0B=3'h5;
localparam TIMCAP0=3'h6;
/*3'h7 is reserved for future use*/

//Internal Registers
logic [7:0] timctrl00;
logic [7:0] timctrl01;
logic [7:0] timflag0;
logic [7:0] timcnt0;
logic [7:0] ocr0a;
logic [7:0] ocr0b;
logic [7:0] timcap0;

//useful control fields
logic [2:0] wgm;
logic [3:0] cs;

//Assign control fields to registers
assign wgm=timctrl00[2:0];
assign cs=timctrl01[3:0];

//1. Prescaler generator and Tick generator
logic [9:0] prescaler;
logic tick;

always_ff @(posedge clk or posedge rst) begin
    if (rst==1'b1) begin
        prescaler<=10'h0;
    end
    else if (cs==4'h0) begin
        prescaler<=10'h0;
    end
    else begin
        prescaler<=prescaler+1;
    end
end
always_comb begin
    case(cs)
        4'h0: tick=1'b0;//stopped
        4'h1: tick=1'b1;//Ns=1;
        4'h2: tick=(prescaler[1:0]==2'h3);
        4'h3: tick=(prescaler[2:0]==3'h7);
        4'h4: tick=(prescaler[3:0]==4'hF);
        4'h5: tick=(prescaler[4:0]==5'h1F);
        4'h6: tick=(prescaler[5:0]==6'h3F);
        4'h7: tick=(prescaler[6:0]==7'h7F);
        4'h8: tick=(prescaler[7:0]==8'hFF);
        4'h9: tick=(prescaler[8:0]==9'h1FF);
        4'ha: tick=(prescaler[9:0]==10'h3FF);
        default: tick=1'b0;
    endcase
end
//Wave form Generation Logic
logic upcount;
logic incap_sync0,incap_sync1,incap_prev;
always_ff @(posedge clk or posedge rst) begin
    if (rst == 1'b1) begin
        timcnt0   <= 8'h0;
        timctrl00 <= 8'h0;
        timctrl01 <= 8'h0;
        timflag0  <= 8'h0;
        ocr0a     <= 8'h0;
        ocr0b     <= 8'h0;
        timcap0   <= 8'h0;
        upcount   <= 1'b1;
        oc0a      <= 1'b0;
        oc0b      <= 1'b0;
        incap_sync0 <= 1'b0;
        incap_sync1 <= 1'b0;
        incap_prev  <= 1'b0;
    end 
    else begin
        case (wgm)
            3'h0: begin // Normal Mode
                if (tick == 1'b1) begin
                    timcnt0 <= timcnt0 + 8'd1;
                    if (timcnt0 == 8'hFF) begin
                        timflag0[0] <= 1'b1; // Overflow Flag
                    end
                    if (timcnt0== ocr0a) timflag0[1] <= 1'b1; // Compare Match A Flag
                    if (timcnt0== ocr0b) timflag0[2] <= 1'b1; // Compare Match B Flag
                    // Channel A (Non-PWM mode)
                    case (timctrl00[7:6])
                        2'b00: oc0a <= 1'b0;
                        2'b01: if (timcnt0 == ocr0a) oc0a <= ~oc0a; // Toggle on match
                        2'b10: if (timcnt0 == ocr0a) oc0a <= 1'b0;  // Clear on match
                        2'b11: if (timcnt0 == ocr0a) oc0a <= 1'b1;  // Set on match
                    endcase

                    // Channel B (Non-PWM mode)
                    case (timctrl00[5:4])
                        2'b00: oc0b <= 1'b0;
                        2'b01: if (timcnt0 == ocr0b) oc0b <= ~oc0b; // Toggle on match
                        2'b10: if (timcnt0 == ocr0b) oc0b <= 1'b0;  // Clear on match
                        2'b11: if (timcnt0 == ocr0b) oc0b <= 1'b1;  // Set on match
                    endcase
                end
            end
            3'h1: begin // PWM Phase Correct (TOP = 255)
                if (tick == 1'b1) begin
                    if (upcount == 1'b1) begin
                        if (timcnt0 == 8'hFF) begin
                            upcount <= 1'b0;
                            timcnt0 <= 8'hFE;
                        end 
                        else begin
                            timcnt0 <= timcnt0 + 8'd1;
                        end
                    end 
                    else begin
                        if (timcnt0 == 8'h00) begin
                            upcount     <= 1'b1;
                            timcnt0     <= 8'h01;
                            timflag0[0] <= 1'b1; // TOV0 sets at BOTTOM in Phase Correct
                        end 
                        else begin
                            timcnt0 <= timcnt0 - 8'd1;
                        end
                    end

                    if (timcnt0 == ocr0a) timflag0[1] <= 1'b1;
                    if (timcnt0 == ocr0b) timflag0[2] <= 1'b1;

                    // Channel A (COM0A1:0 = timctrl00[7:6])
                    case (timctrl00[7:6])
                        2'b00: oc0a <= 1'b0;
                        2'b01: oc0a <= 1'b0; // Reserved
                        2'b10: if (timcnt0 == ocr0a) oc0a <= ~upcount;
                        2'b11: if (timcnt0 == ocr0a) oc0a <= upcount;
                    endcase

                    // Channel B (COM0B1:0 = timctrl00[5:4])
                    case (timctrl00[5:4])
                        2'b00: oc0b <= 1'b0;
                        2'b01: oc0b <= 1'b0;
                        2'b10: if (timcnt0 == ocr0b) oc0b <= ~upcount;
                        2'b11: if (timcnt0 == ocr0b) oc0b <= upcount;
                    endcase
                end
            end
            3'h2: begin // CTC Mode (WGM = 010, TOP = OCR0A)
                if (tick == 1'b1) begin
                    if (timcnt0 == ocr0a) begin
                        timcnt0     <= 8'h00;
                        timflag0[1] <= 1'b1; // Compare Match A Flag
                    end else begin
                        timcnt0     <= timcnt0 + 8'd1;
                    end

                    if (timcnt0 == 8'hFF) timflag0[0] <= 1'b1; // Overflow Flag
                    if (timcnt0 == ocr0b) timflag0[2] <= 1'b1; // Compare Match B Flag

                    // Channel A (Non-PWM mode)
                    case (timctrl00[7:6])
                        2'b00: oc0a <= 1'b0;
                        2'b01: if (timcnt0 == ocr0a) oc0a <= ~oc0a; // Toggle on match
                        2'b10: if (timcnt0 == ocr0a) oc0a <= 1'b0;  // Clear on match
                        2'b11: if (timcnt0 == ocr0a) oc0a <= 1'b1;  // Set on match
                    endcase

                    // Channel B (Non-PWM mode)
                    case (timctrl00[5:4])
                        2'b00: oc0b <= 1'b0;
                        2'b01: if (timcnt0 == ocr0b) oc0b <= ~oc0b; // Toggle on match
                        2'b10: if (timcnt0 == ocr0b) oc0b <= 1'b0;  // Clear on match
                        2'b11: if (timcnt0 == ocr0b) oc0b <= 1'b1;  // Set on match
                    endcase
                end
            end
            3'h3: begin // FAST PWM (WGM = 011, TOP = 255)
                if (tick == 1'b1) begin
                    timcnt0 <= timcnt0 + 8'd1;
                    if (timcnt0 == 8'hFF) begin
                        timflag0[0] <= 1'b1; // TOV0 sets at TOP (0xFF)
                    end

                    if (timcnt0 == ocr0a) timflag0[1] <= 1'b1;
                    if (timcnt0 == ocr0b) timflag0[2] <= 1'b1;

                    // Channel A (COM0A1:0 = timctrl00[7:6])
                    case (timctrl00[7:6])
                        2'b00: oc0a <= 1'b0;
                        2'b01: oc0a <= 1'b0; // Disconnected when TOP = 0xFF
                        2'b10: begin
                            if (timcnt0 == ocr0a)      oc0a <= 1'b0; // Clear on compare match
                            if (timcnt0 == 8'hFF)      oc0a <= 1'b1; // Set at BOTTOM (wrap to 0)
                        end
                        2'b11: begin
                            if (timcnt0 == ocr0a)      oc0a <= 1'b1; // Set on compare match
                            if (timcnt0 == 8'hFF)      oc0a <= 1'b0; // Clear at BOTTOM (wrap to 0)
                        end
                    endcase

                    // Channel B (COM0B1:0 = timctrl00[5:4])
                    case (timctrl00[5:4])
                        2'b00: oc0b <= 1'b0;
                        2'b01: oc0b <= 1'b0; // Reserved
                        2'b10: begin
                            if (timcnt0 == ocr0b)      oc0b <= 1'b0; // Clear on compare match
                            if (timcnt0 == 8'hFF)      oc0b <= 1'b1; // Set at BOTTOM (wrap to 0)
                        end
                        2'b11: begin
                            if (timcnt0 == ocr0b)      oc0b <= 1'b1; // Set on compare match
                            if (timcnt0 == 8'hFF)      oc0b <= 1'b0; // Clear at BOTTOM (wrap to 0)
                        end
                    endcase
                end
            end
            3'h5: begin // PWM Phase Correct (TOP = OCR0A)
                if (tick == 1'b1) begin
                    if (upcount == 1'b1) begin
                        if (timcnt0 == ocr0a) begin
                            upcount <= 1'b0;
                            timcnt0 <= timcnt0 - 8'd1;
                        end 
                        else begin
                            timcnt0 <= timcnt0 + 8'd1;
                        end
                    end 
                    else begin
                        if (timcnt0 == 8'h00) begin
                            upcount     <= 1'b1;
                            timcnt0     <= 8'h01;
                            timflag0[0] <= 1'b1; // TOV0 sets at BOTTOM in Phase Correct
                        end 
                        else begin
                            timcnt0 <= timcnt0 - 8'd1;
                        end
                    end

                    if (timcnt0 == ocr0a) timflag0[1] <= 1'b1;
                    if (timcnt0 == ocr0b) timflag0[2] <= 1'b1;

                    // Channel A (COM0A1:0 = timctrl00[7:6])
                    case (timctrl00[7:6])
                        2'b00: oc0a <= 1'b0;
                        2'b01: if (timcnt0 == ocr0a) oc0a <= ~oc0a; // Toggle on match
                        2'b10: if (timcnt0 == ocr0a) oc0a <= ~upcount;
                        2'b11: if (timcnt0 == ocr0a) oc0a <= upcount;
                    endcase

                    // Channel B (COM0B1:0 = timctrl00[5:4])
                    case (timctrl00[5:4])
                        2'b00: oc0b <= 1'b0;
                        2'b01: oc0b <= 1'b0; // Reserved
                        2'b10: if (timcnt0 == ocr0b) oc0b <= ~upcount;
                        2'b11: if (timcnt0 == ocr0b) oc0b <= upcount;
                    endcase
                end
            end
            3'h7: begin // FAST PWM (WGM = 111, TOP = OCR0A)
                if (tick == 1'b1) begin
                    timcnt0 <= timcnt0 + 8'd1;
                    if (timcnt0 == ocr0a) begin
                        timcnt0     <= 8'h00;
                        timflag0[0] <= 1'b1; // TOV0 sets at TOP (OCR0A)
                        timflag0[1] <= 1'b1; // Compare Match A Flag
                    end

                    if (timcnt0 == ocr0b) timflag0[2] <= 1'b1; // Compare Match B Flag

                    // Channel A (COM0A1:0 = timctrl00[7:6])
                    case (timctrl00[7:6])
                        2'b00: oc0a <= 1'b0;
                        2'b01: if (timcnt0 == ocr0a) oc0a <= ~oc0a; // Toggle on match
                        2'b10: begin
                            if (timcnt0 == ocr0a)      oc0a <= 1'b0;
                        end
                        2'b11: begin
                            if (timcnt0 == ocr0a)      oc0a <= 1'b1;
                        end
                    endcase

                    // Channel B (COM0B1:0 = timctrl00[5:4])
                    case (timctrl00[5:4])
                        2'b00: oc0b <= 1'b0;
                        2'b01: oc0b <= 1'b0; // Reserved
                        2'b10: begin
                            if (timcnt0 == ocr0b)      oc0b <= 1'b0; // Clear on compare match
                            if (timcnt0 == ocr0a)      oc0b <= 1'b1; // Set at BOTTOM (wrap to 0)
                        end
                        2'b11: begin
                            if (timcnt0 == ocr0b)      oc0b <= 1'b1; // Set on compare match
                            if (timcnt0 == ocr0a)      oc0b <= 1'b0; // Clear at BOTTOM (wrap to 0)
                        end
                    endcase
                end
            end            
            3'h6: begin // Special Dual-Edge 12-Bit Input Capture Mode
                incap_sync0 <= incap;
                incap_sync1 <= incap_sync0;
                incap_prev  <= incap_sync1;

                // Free-running counter & 4-bit nibble overflow trackers
                if (tick == 1'b1) begin
                    timcnt0 <= timcnt0 + 8'd1;
                    if (timcnt0 == 8'hFF) begin
                        timflag0[0] <= 1'b1; // Standard TOV0 flag
                        if (timflag0[7] == 1'b0) timcap0[3:0] <= timcap0[3:0] + 4'd1;
                        if (timflag0[6] == 1'b0) timcap0[7:4] <= timcap0[7:4] + 4'd1;
                    end
                end

                // Rising Edge Capture -> OCR0A & TIMCAP0[3:0]
                if ((incap_sync1 == ~incap_prev) && incap_sync1 && timctrl01[4] && ~timflag0[7]) begin
                    ocr0a<= timcnt0;
                    timflag0[7]<= 1'b1;
                end

                // Falling Edge Capture -> OCR0B & TIMCAP0[7:4]
                if ((incap_sync1 == ~incap_prev) && ~incap_sync1 && timctrl01[5] && ~timflag0[6]) begin
                    ocr0b<= timcnt0;
                    timflag0[6]<= 1'b1;
                end
            end
            default: begin
                // Reserved WGM modes, do nothing
            end
        endcase
        if (we==1'b1) begin
            case(addr)
                TIMCTRL00: timctrl00 <= wdata;
                TIMCTRL01: begin
                    timctrl01[5:0] <= wdata[5:0];
                    if (wdata[7] && (wgm == 3'h0 || wgm == 3'h2)) begin
                        case (timctrl00[7:6])
                            2'b01: oc0a <= ~oc0a;
                            2'b10: oc0a <= 1'b0;
                            2'b11: oc0a <= 1'b1;
                            default: ;
                        endcase
                    end
                    if (wdata[6] && (wgm == 3'h0 || wgm == 3'h2)) begin
                        case (timctrl00[5:4])
                            2'b01: oc0b <= ~oc0b;
                            2'b10: oc0b <= 1'b0;
                            2'b11: oc0b <= 1'b1;
                            default: ;
                        endcase
                    end
                end
                TIMFLAG0:timflag0<= timflag0 & ~wdata; // Clear flags on write
                TIMCNT0:timcnt0 <= wdata;
                OCR0A: if (wgm != 3'h6) ocr0a<= wdata;
                OCR0B: if (wgm != 3'h6) ocr0b<= wdata;
                TIMCAP0:if (wgm != 3'h6) timcap0<= wdata; // Read-only, ignore writes
            endcase
        end
    end
end
always_comb begin
    case (addr)
        TIMCTRL00:rdata = timctrl00;
        TIMCTRL01:rdata = timctrl01;
        TIMFLAG0:rdata = timflag0;
        TIMCNT0:rdata = timcnt0;
        OCR0A: rdata = ocr0a;
        OCR0B: rdata = ocr0b;
        TIMCAP0:rdata = timcap0;
        default:rdata = 8'h00;
    endcase
end
endmodule