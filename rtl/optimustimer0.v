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


