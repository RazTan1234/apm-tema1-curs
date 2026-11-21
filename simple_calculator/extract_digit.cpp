#include "simple_calculator.h"

uint10 div10(uint10 r) {
    #pragma HLS INLINE off
    return r / 10;
}

void extract_digit(bool hex_dec, int10 result, 
                short int &d0, short int &d1, short int &d2, short int &d3) {
    short int sign = 0;
    uint10 r = result;

    if (result < 0) {
        // sign = 1
        sign = 1;
        r = -result;
    } else {
        sign = 0;
        r = result;
    }
    d0 = 0; d1 = 0; d2 = 0; d3 = 0;

    if (hex_dec == 0) {
        d0 = r - 10*div10(r);
        r = r / 10;
        d1 = r - 10*div10(r);
        r = r /10;
        d2 = r  - 10*div10(r);
    } else {
        d0 = r(3, 0);
        d1 = r(7, 4);
        d2 = r(9, 8);
    }
    d3 = sign;
}
