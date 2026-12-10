#ifndef SIMPLE_CALCULATOR_TB_H
#define SIMPLE_CALCULATOR_TB_H

#include "simple_calculator.h"

void simple_calculator(int5 a, int5 b, bool hex_dec, uint4 code, uint4 select_digit,
uint16 *leds, uint8 *segment_data, uint4 *segment_en);

void simple_calculator_sw(int5 a, int5 b, bool hex_dec, uint4 code, uint4 select_digit,
uint16 *leds, uint8 *segment_data, uint4 *segment_en);

#endif
