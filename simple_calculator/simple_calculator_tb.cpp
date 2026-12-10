#include <cstdio>
#include <cstring>
#include "simple_calculator_tb.h"

// Testbench pentru simple_calculator. Returneaza 0 doar daca TOATE verificarile trec
// (Vitis HLS considera C simulation esuata daca main() intoarce o valoare diferita de 0).
//
//  1. fontul de 7 segmente din simple_calculator.h, verificat segment cu segment
//  2. vectori de test calculati de mana, cititi exact cum apar pe placa (AN3 AN2 AN1 AN0)
//  3. comparatie exhaustiva hardware (simple_calculator) vs model (simple_calculator_sw)
//     pe tot spatiul de intrare: 32 a x 32 b x 2 hex_dec x 16 code x 16 select_digit

// ---------------------------------------------------------------------------
// 1. Fontul de 7 segmente
// segment_data = {dp, g, f, e, d, c, b, a}, activ pe 0 (0 = segment aprins)
// ---------------------------------------------------------------------------
static unsigned segments_from_letters(const char *lit) {
    unsigned v = 0xFF;
    for (const char *p = lit; *p != '\0'; ++p) {
        v &= ~(1u << (*p - 'a'));
    }
    return v;
}

static int check_font() {
    // segmentele aprinse pentru fiecare cifra hexa (font standard: b si d mici)
    static const char *const lit[16] = {
        "abcdef",  "bc",     "abdeg",  "abcdg",   // 0 1 2 3
        "bcfg",    "acdfg",  "acdefg", "abc",     // 4 5 6 7
        "abcdefg", "abcdfg", "abcefg", "cdefg",   // 8 9 A b
        "adef",    "bcdeg",  "adefg",  "aefg"     // C d E F
    };
    int errors = 0;
    for (int d = 0; d < 16; d++) {
        const unsigned expected = segments_from_letters(lit[d]);
        if (seven_seg_code[d] != expected) {
            std::printf("FONT ERROR: cifra %X are codul 0x%02X, asteptat 0x%02X (%s)\n",
                        d, seven_seg_code[d], expected, lit[d]);
            errors++;
        }
    }
    if (seven_seg_neg != segments_from_letters("g")) {
        std::printf("FONT ERROR: semnul minus are codul 0x%02X\n", seven_seg_neg);
        errors++;
    }
    if (seven_seg_off != 0xFF) {
        std::printf("FONT ERROR: codul pentru stins este 0x%02X\n", seven_seg_off);
        errors++;
    }
    return errors;
}

// ---------------------------------------------------------------------------
// 2. Vectori de test calculati de mana
// ---------------------------------------------------------------------------
static char segments_to_char(unsigned seg) {
    if (seg == seven_seg_off) return ' ';
    if (seg == seven_seg_neg) return '-';
    for (int d = 0; d < 16; d++) {
        if (seg == seven_seg_code[d]) return "0123456789ABCDEF"[d];
    }
    return '?';
}

struct DirectedTest {
    int a, b, code, hex_dec;
    const char *display;  // ce se vede pe placa: AN3 AN2 AN1 AN0
    unsigned leds;        // {code, hex_dec, 0, b, a}
};

static const DirectedTest directed_tests[] = {
    //  a    b  code hex  display  leds
    {   7,   5,  0,  0,  " 012", 0x00A7 },  // ADD   7 + 5 = 12
    {   7,   5,  0,  1,  " 00C", 0x08A7 },  // ADD   12 = 0x0C
    {   2,   2,  0,  0,  " 004", 0x0042 },  // ADD   2 + 2 = 4
    {  10,  13,  0,  0,  " 023", 0x01AA },  // ADD   10 + 13 = 23
    {  11,  -2,  0,  0,  " 009", 0x03CB },  // ADD   11 + (-2) = 9
    { -16,  10,  0,  0,  "-006", 0x0150 },  // ADD   -16 + 10 = -6
    { -16, -16,  0,  0,  "-032", 0x0210 },  // ADD   minimul posibil: -32
    { -16, -16,  0,  1,  "-020", 0x0A10 },  // ADD   -32 = -0x20
    {  -1, -16,  0,  0,  "-017", 0x021F },  // ADD   -1 + (-16) = -17
    {  12,  14,  0,  1,  " 01A", 0x09CC },  // ADD   26 = 0x1A
    {  15,  12,  0,  1,  " 01B", 0x098F },  // ADD   27 = 0x1B
    {  15,  14,  0,  1,  " 01D", 0x09CF },  // ADD   29 = 0x1D
    {  15,  15,  0,  1,  " 01E", 0x09EF },  // ADD   30 = 0x1E
    {   0,   0,  0,  0,  " 000", 0x0000 },  // ADD   0
    {  15, -16,  1,  0,  " 031", 0x120F },  // SUB   15 - (-16) = 31 (maximul posibil)
    {  15, -16,  1,  1,  " 01F", 0x1A0F },  // SUB   31 = 0x1F
    { -16,  15,  1,  0,  "-031", 0x11F0 },  // SUB   -16 - 15 = -31
    { -16,   1,  1,  1,  "-011", 0x1830 },  // SUB   -17 = -0x11
    {   6,   3,  2,  0,  " 002", 0x2066 },  // AND   00110 & 00011 = 00010
    {  -6,  13,  2,  0,  " 008", 0x21BA },  // AND   11010 & 01101 = 01000
    {   6,   3,  3,  0,  " 007", 0x3066 },  // OR    00110 | 00011 = 00111
    {  -6,  13,  3,  0,  "-001", 0x31BA },  // OR    11010 | 01101 = 11111 = -1
    {   6,   3,  4,  0,  "-003", 0x4066 },  // NAND  ~(00010) = 11101 = -3
    {   6,   3,  5,  0,  " 005", 0x5066 },  // XOR   00110 ^ 00011 = 00101
    {  -1,  -1,  5,  1,  " 000", 0x5BFF },  // XOR   x ^ x = 0
    { -16,   0,  6,  0,  " 016", 0x6010 },  // NEG   -(-16) = 16
    { -16,   0,  6,  1,  " 010", 0x6810 },  // NEG   16 = 0x10
    { -15,   0,  6,  1,  " 00F", 0x6811 },  // NEG   15 = 0x0F
    {   5,   0,  6,  0,  "-005", 0x6005 },  // NEG   -5
    {   0,   0,  7,  0,  "-001", 0x7000 },  // NOT   ~00000 = 11111 = -1
    {  -8,   0,  7,  0,  " 007", 0x7018 },  // NOT   ~11000 = 00111 = 7
    {   1,   2,  9,  0,  " 003", 0x9041 },  // code 9  -> ADD
    {  -1,   0, 10,  1,  "-001", 0xA81F },  // code 10 -> ADD
    {   1,   2, 15,  1,  " 003", 0xF841 },  // code 15 -> ADD
};

static int run_directed_tests() {
    // ordinea de citire a cifrelor: AN3, AN2, AN1, AN0
    static const unsigned select_value[4] = {0x8, 0x4, 0x2, 0x1};
    static const unsigned enable_value[4] = {0x7, 0xB, 0xD, 0xE};
    // select_digit care nu este one-hot: afisajul trebuie sa fie stins
    static const unsigned blank_select[] = {0x0, 0x3, 0x5, 0x6, 0x7, 0x9, 0xA, 0xC, 0xF};

    const int count = (int)(sizeof(directed_tests) / sizeof(directed_tests[0]));
    int errors = 0;

    for (int t = 0; t < count; t++) {
        const DirectedTest &v = directed_tests[t];
        char shown[5] = {0, 0, 0, 0, 0};
        bool ok = true;

        for (int i = 0; i < 4; i++) {
            uint16 leds;
            uint8 seg;
            uint4 en;
            simple_calculator((int5)v.a, (int5)v.b, v.hex_dec != 0, (uint4)v.code,
                              (uint4)select_value[i], &leds, &seg, &en);
            shown[i] = segments_to_char(seg.to_uint());
            if (en.to_uint() != enable_value[i] || leds.to_uint() != v.leds) {
                ok = false;
            }
        }
        for (unsigned i = 0; i < sizeof(blank_select) / sizeof(blank_select[0]); i++) {
            uint16 leds;
            uint8 seg;
            uint4 en;
            simple_calculator((int5)v.a, (int5)v.b, v.hex_dec != 0, (uint4)v.code,
                              (uint4)blank_select[i], &leds, &seg, &en);
            if (seg.to_uint() != 0xFF || en.to_uint() != 0xF || leds.to_uint() != v.leds) {
                ok = false;
            }
        }
        if (std::strcmp(shown, v.display) != 0) {
            ok = false;
        }
        if (!ok) {
            std::printf("DIRECTED ERROR #%d: a=%d b=%d code=%d hex_dec=%d -> afisaj \"%s\" "
                        "(asteptat \"%s\"), leds asteptat 0x%04X\n",
                        t, v.a, v.b, v.code, v.hex_dec, shown, v.display, v.leds);
            errors++;
        }
    }
    std::printf("Teste directe: %d vectori, %d erori\n", count, errors);
    return errors;
}

// ---------------------------------------------------------------------------
// 3. Comparatie exhaustiva hardware vs model software
// ---------------------------------------------------------------------------
static int run_exhaustive_test() {
    const int max_reported = 10;
    long checked = 0;
    int errors = 0;

    for (int i = 0; i < 32; i++) {
        for (int j = 0; j < 32; j++) {
            for (int k = 0; k < 2; k++) {
                for (int c = 0; c < 16; c++) {
                    for (int s = 0; s < 16; s++) {
                        const int5 a = (int5)i;
                        const int5 b = (int5)j;
                        const bool hex_dec = (k != 0);
                        const uint4 code = (uint4)c;
                        const uint4 select_digit = (uint4)s;

                        uint16 leds_hw, leds_sw;
                        uint8 segment_data_hw, segment_data_sw;
                        uint4 segment_en_hw, segment_en_sw;

                        simple_calculator(a, b, hex_dec, code, select_digit,
                                          &leds_hw, &segment_data_hw, &segment_en_hw);
                        simple_calculator_sw(a, b, hex_dec, code, select_digit,
                                             &leds_sw, &segment_data_sw, &segment_en_sw);
                        checked++;

                        if ((segment_data_hw != segment_data_sw) ||
                            (segment_en_hw != segment_en_sw) ||
                            (leds_hw != leds_sw)) {
                            if (errors < max_reported) {
                                std::printf("EXHAUSTIVE ERROR: a=%d b=%d hex_dec=%d code=%d select_digit=0x%X"
                                            " -> hw: seg=0x%02X en=0x%X leds=0x%04X"
                                            " | sw: seg=0x%02X en=0x%X leds=0x%04X\n",
                                            a.to_int(), b.to_int(), k, c, s,
                                            segment_data_hw.to_uint(), segment_en_hw.to_uint(),
                                            leds_hw.to_uint(),
                                            segment_data_sw.to_uint(), segment_en_sw.to_uint(),
                                            leds_sw.to_uint());
                            }
                            errors++;
                        }
                    }
                }
            }
        }
    }
    std::printf("Test exhaustiv: %ld combinatii, %d erori\n", checked, errors);
    return errors;
}

int main() {
    int errors = 0;

    const int font_errors = check_font();
    std::printf("Font 7 segmente: %d erori\n", font_errors);
    errors += font_errors;

    errors += run_directed_tests();
    errors += run_exhaustive_test();

    if (errors == 0) {
        std::printf("Test passed\n");
        return 0;
    }
    std::printf("Test failed (%d erori)\n", errors);
    return 1;
}
