`timescale 1ns / 1ps

// Testbench pentru CALCULATOR_TOP (top-ul de placa + RTL-ul generat de Vitis HLS).
//
// Trece prin TOATE cele 65536 pozitii ale switch-urilor si, pentru fiecare, verifica
// toate cele 4 cifre ale afisajului si LED-urile fata de un model de referinta scris
// direct aici, in Verilog.
//
// Baleierea este accelerata: REFRESH_BITS = 7, adica 32 de perioade de ceas pe cifra
// (pe placa sunt 65536). Fiecare cifra este citita in ULTIMUL ciclu al ferestrei ei,
// dupa ce s-au consumat sincronizarea switch-urilor (2 cicluri) si latenta modulului
// HLS (0 cicluri in varianta combinationala, maxim ~10 in varianta secventiala).
//
// Durata simulata: ~84 ms. La final afiseaza "TEST PASSED" sau "TEST FAILED".
module CALCULATOR_TOP_TB;
    localparam integer REFRESH_BITS = 7;
    localparam integer WINDOW = 1 << (REFRESH_BITS - 2); // perioade de ceas pe cifra

    reg         clk = 1'b0;
    reg  [15:0] sw  = 16'h0000;
    wire [15:0] led;
    wire [7:0]  an;
    wire        ca, cb, cc, cd, ce, cf, cg, dp;

    CALCULATOR_TOP #(.REFRESH_BITS(REFRESH_BITS)) dut (
        .CLK100MHZ (clk),
        .SW        (sw),
        .LED       (led),
        .AN        (an),
        .CA(ca), .CB(cb), .CC(cc), .CD(cd), .CE(ce), .CF(cf), .CG(cg),
        .DP        (dp)
    );

    always #5 clk = ~clk; // 100MHz

    // font 7 segmente {dp, g, f, e, d, c, b, a}, activ pe 0
    function [7:0] font;
        input [3:0] digit;
        case (digit)
            4'h0: font = 8'hC0;  4'h1: font = 8'hF9;  4'h2: font = 8'hA4;  4'h3: font = 8'hB0;
            4'h4: font = 8'h99;  4'h5: font = 8'h92;  4'h6: font = 8'h82;  4'h7: font = 8'hF8;
            4'h8: font = 8'h80;  4'h9: font = 8'h90;  4'hA: font = 8'h88;  4'hB: font = 8'h83;
            4'hC: font = 8'hC6;  4'hD: font = 8'hA1;  4'hE: font = 8'h86;  default: font = 8'h8E;
        endcase
    endfunction

    localparam [7:0] SEG_MINUS = 8'hBF;
    localparam [7:0] SEG_OFF   = 8'hFF;

    integer s, step;
    integer a, b, code, result, magnitude, base;
    integer errors, checks;
    reg       negative;
    reg [7:0] seg;                 // segmentele citite de la DUT
    reg [7:0] expected_an;
    reg [7:0] expected_seg [0:3];  // AN0..AN3

    initial begin
        errors = 0;
        checks = 0;

        // Contorul de baleiere porneste de la 0 si creste la fiecare front crescator.
        // Fiecare iteratie dureaza exact o baleiere (4 * WINDOW perioade), deci ramane aliniata:
        // switch-urile se schimba la inceputul cifrei AN0, iar cifra AN<step> se citeste
        // in ultimul ciclu al ferestrei ei.
        for (s = 0; s < 65536; s = s + 1) begin
            sw = s;

            // ---- modelul de referinta ----
            a    = (sw[4] ? -32 : 0) + sw[4:0];   // complement fata de 2 pe 5 biti
            b    = (sw[9] ? -32 : 0) + sw[9:5];
            code = sw[15:12];
            case (code)
                0:       result = a + b;
                1:       result = a - b;
                2:       result = a & b;
                3:       result = a | b;
                4:       result = ~(a & b);
                5:       result = a ^ b;
                6:       result = -a;
                7:       result = ~a;
                default: result = a + b;
            endcase
            negative  = (result < 0);
            magnitude = negative ? -result : result;
            base      = sw[11] ? 16 : 10;

            expected_seg[0] = font(magnitude % base);
            expected_seg[1] = font((magnitude / base) % base);
            expected_seg[2] = font((magnitude / (base * base)) % base);
            expected_seg[3] = negative ? SEG_MINUS : SEG_OFF;

            for (step = 0; step < 4; step = step + 1) begin
                // pana la ultimul ciclu al ferestrei cifrei AN<step>
                repeat ((step == 0) ? (WINDOW - 1) : WINDOW) @(negedge clk);
                #1;

                checks = checks + 1;
                seg = {dp, cg, cf, ce, cd, cc, cb, ca};
                expected_an = {4'b1111, ~(4'b0001 << step)};

                if (an !== expected_an || seg !== expected_seg[step] || led !== (sw & 16'hFBFF)) begin
                    errors = errors + 1;
                    if (errors <= 10)
                        $display("EROARE: SW=%b (a=%0d b=%0d code=%0d hex=%0d) AN%0d: AN=%b seg=%h LED=%h | asteptat AN=%b seg=%h LED=%h",
                                 sw, a, b, code, sw[11], step, an, seg, led,
                                 expected_an, expected_seg[step], sw & 16'hFBFF);
                end
            end

            @(negedge clk); // inceputul urmatoarei baleieri (AN0)
        end

        $display("Verificari: %0d, erori: %0d", checks, errors);
        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED");
        $finish;
    end
endmodule
