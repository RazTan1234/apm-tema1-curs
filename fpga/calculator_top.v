`timescale 1ns / 1ps

// Top-level pentru placa Nexys A7-100T.
// Leaga modulul generat de Vitis HLS (simple_calculator) la switch-uri,
// LED-uri si afisajul cu 7 segmente.
//
//   SW[4:0]   = a        (cu semn, -16..15)
//   SW[9:5]   = b        (cu semn, -16..15)
//   SW[10]    = nefolosit (LED[10] ramane stins, asa e definit in HLS)
//   SW[11]    = hex_dec  (0 = zecimal, 1 = hexazecimal)
//   SW[15:12] = code     (operatia)
//
//   LED[15:0] = leds din HLS = {code, hex_dec, 0, b, a}: fiecare LED arata switch-ul de sub el
//   AN[3:0]   = segment_en din HLS: AN3 = semn, AN2 = sute, AN1 = zeci, AN0 = unitati
//   AN[7:4]   = stinse
//
// Modulul HLS primeste select_digit (one-hot) si scoate segmentele cifrei selectate;
// aici generam select_digit prin baleiere (multiplexare in timp).
//
// Functioneaza cu ambele variante de RTL generat de HLS:
//   - Vitis 2025.2, clock 50ns: modul pur combinational, fara port ap_clk;
//   - Vitis HLS 2023.1, clock 10ns: modul secvential (latenta ~6 cicluri), cu port ap_clk.
// create_project.tcl detecteaza varianta si defineste HLS_HAS_CLK cand exista ap_clk.
module CALCULATOR_TOP #(
    // Fiecare cifra ramane aprinsa 2^(REFRESH_BITS-2) perioade de ceas (minim 2).
    // 18 -> 2^16 * 10ns = 655us pe cifra, ~381Hz pentru tot afisajul (fara flicker).
    parameter REFRESH_BITS = 18
)(
    input  wire        CLK100MHZ,
    input  wire [15:0] SW,
    output wire [15:0] LED,
    output wire [7:0]  AN,
    output wire        CA, CB, CC, CD, CE, CF, CG,
    output wire        DP
);
    // Sincronizare switch-uri (2 bistabile): switch-urile sunt asincrone fata de ceas,
    // iar varianta secventiala a modulului HLS le citeste in registre si intr-un FSM.
    (* ASYNC_REG = "TRUE" *) reg [15:0] sw_meta = 16'h0000;
    (* ASYNC_REG = "TRUE" *) reg [15:0] sw_sync = 16'h0000;

    always @(posedge CLK100MHZ) begin
        sw_meta <= SW;
        sw_sync <= sw_meta;
    end

    // Reset la pornire pentru modulul HLS: activ in primele 15 perioade de ceas.
    reg [3:0] por_count = 4'd0;
    wire hls_reset = (por_count != 4'hF);

    always @(posedge CLK100MHZ)
        if (hls_reset)
            por_count <= por_count + 1'b1;

    // Contor liber pentru baleierea afisajului (valoarea initiala vine din bitstream).
    reg [REFRESH_BITS-1:0] refresh_counter = {REFRESH_BITS{1'b0}};

    always @(posedge CLK100MHZ)
        refresh_counter <= refresh_counter + 1'b1;

    // cei mai semnificativi 2 biti aleg cifra: 0001 -> 0010 -> 0100 -> 1000 -> 0001 ...
    wire [1:0] digit_index  = refresh_counter[REFRESH_BITS-1 -: 2];
    wire [3:0] select_digit = 4'b0001 << digit_index;

    wire [7:0] segment_data; // {dp, g, f, e, d, c, b, a}, activ pe 0
    wire [3:0] segment_en;   // AN[3:0], activ pe 0

    simple_calculator calculator (
`ifdef HLS_HAS_CLK
        .ap_clk       (CLK100MHZ),
`endif
        .ap_rst       (hls_reset),
        .a            (sw_sync[4:0]),
        .b            (sw_sync[9:5]),
        .hex_dec      (sw_sync[11]),
        .code         (sw_sync[15:12]),
        .select_digit (select_digit),
        .leds         (LED),
        .segment_data (segment_data),
        .segment_en   (segment_en)
    );

    assign {DP, CG, CF, CE, CD, CC, CB, CA} = segment_data;
    assign AN = {4'b1111, segment_en};
endmodule
