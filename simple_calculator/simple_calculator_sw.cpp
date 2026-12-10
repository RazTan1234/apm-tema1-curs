#include "simple_calculator_tb.h"

// Model software de referinta pentru simple_calculator.
//
// Este scris intentionat diferit de implementarea HLS: toate calculele se fac
// pe int-uri C obisnuite (nu pe ap_int), astfel incat o greseala de latime sau
// de semn la tipurile ap_int sa nu poata aparea identic in ambele modele.
//
// Acopera TOT spatiul de intrare (inclusiv valorile la care se poate ajunge
// de pe switch-urile placii):
//   - code 0..7  : operatiile din tabel
//   - code 8..15 : a + b (ramura default din operations())
//   - select_digit care nu este one-hot (0, 3, 5, ...) : afisaj stins,
//     segment_data = 0xFF, segment_en = 0xF (ramura else din display_digits())
void simple_calculator_sw(int5 a, int5 b, bool hex_dec, uint4 code, uint4 select_digit,
uint16 *leds, uint8 *segment_data, uint4 *segment_en) {
    const int ai = a.to_int();          // -16..15
    const int bi = b.to_int();          // -16..15
    const int op = (int)code.to_uint(); // 0..15
    const int sel = (int)select_digit.to_uint();

    // LED-urile: {code[3:0], hex_dec, 0, b[4:0], a[4:0]}
    *leds = (unsigned)((op << 12) | ((hex_dec ? 1 : 0) << 11) | ((bi & 0x1F) << 5) | (ai & 0x1F));

    int result;
    switch (op) {
        case 0:  result = ai + bi;    break; // ADD
        case 1:  result = ai - bi;    break; // SUB
        case 2:  result = ai & bi;    break; // AND
        case 3:  result = ai | bi;    break; // OR
        case 4:  result = ~(ai & bi); break; // NAND
        case 5:  result = ai ^ bi;    break; // XOR
        case 6:  result = -ai;        break; // NEG a
        case 7:  result = ~ai;        break; // NOT a
        default: result = ai + bi;    break; // 8..15 -> ADD
    }

    const bool negative = (result < 0);
    const int magnitude = negative ? -result : result;
    const int base = hex_dec ? 16 : 10;

    const int d0 = magnitude % base;
    const int d1 = (magnitude / base) % base;
    const int d2 = (magnitude / (base * base)) % base;

    switch (sel) {
        case 0x1:
            *segment_data = seven_seg_code[d0];
            *segment_en = 0xE;
            break;
        case 0x2:
            *segment_data = seven_seg_code[d1];
            *segment_en = 0xD;
            break;
        case 0x4:
            *segment_data = seven_seg_code[d2];
            *segment_en = 0xB;
            break;
        case 0x8:
            *segment_data = negative ? seven_seg_neg : seven_seg_off;
            *segment_en = 0x7;
            break;
        default:
            *segment_data = seven_seg_off;
            *segment_en = 0xF;
            break;
    }
}
