# Rezolvare - Simple Calculator (Vitis HLS) pe Nexys A7-100T

## Pe scurt: cum ajungi pe placa
1. **(optional) HLS.** Vitis HLS 2023.1 (laborator): din folderul repo-ului, `vitis_hls -f run_hls.tcl`.
   Vitis 2025.2: deschide folderul ca workspace si ruleaza C Simulation + C Synthesis pe `simple_calculator`.
   Daca sari peste acest pas, se foloseste RTL-ul deja generat si verificat din `hls_rtl/vitis_hls_2023_1/`.
2. **Vivado:** Tools -> Run Tcl Script... -> `create_project.tcl`.
3. **Simulare (obligatoriu):** Run Behavioral Simulation -> in Tcl Console trebuie sa apara `TEST PASSED`.
4. **Placa:** Generate Bitstream -> Open Hardware Manager -> Auto Connect -> Program Device.

Pe Windows, pune folderul intr-o cale **fara spatii si fara diacritice** (ex. `C:\APM\apm_simple_calculator`).

## Ce contine
- `simple_calculator/` - componenta HLS (codul din repo). Partea sintetizabila
  (`operation.cpp`, `extract_digit.cpp`, `display_digits.cpp`, `simple_calculator.cpp`) este neschimbata.
- `simple_calculator/simple_calculator_sw.cpp`, `simple_calculator_tb.cpp` - model de referinta si testbench rescrise (vezi mai jos)
- `run_hls.tcl` - fluxul HLS complet pentru Vitis HLS 2023.1 (csim, sinteza, export IP), ceas 10 ns
- `hls_rtl/vitis_hls_2023_1/` - RTL generat de Vitis HLS 2023.1 (din arhiva `solution1.zip`), verificat prin simulare
- `fpga/calculator_top.v` - top-ul pentru placa: sincronizare switch-uri, reset la pornire, baleierea afisajului, modulul HLS
- `fpga/nexys_a7.xdc` - pinii placii (verificati pin cu pin fata de `Nexys-A7-100T-Master.xdc` de la Digilent)
- `fpga/calculator_top_tb.v` - testbench Vivado pentru tot designul de placa
- `create_project.tcl` - creeaza automat proiectul Vivado

## Doua variante de RTL generat de HLS (ambele merg)
| | Vitis 2025.2 (`hls_config.cfg`) | Vitis HLS 2023.1 (`run_hls.tcl`, arhiva) |
|---|---|---|
| Ceas tinta | 50 ns | 10 ns |
| Modul generat | pur combinational, fara `ap_clk` | secvential, cu `ap_clk`, latenta 5-6 cicluri |

`create_project.tcl` citeste `simple_calculator.v`. Daca gaseste `ap_clk`, defineste `HLS_HAS_CLK`, iar top-ul leaga
`ap_clk` la ceasul de 100 MHz (de aceea ceasul tinta in `run_hls.tcl` este 10 ns). Varianta secventiala fara ceas legat
NU functioneaza: am verificat ca simularea pica in acest caz.

## Arhiva `solution1.zip` (comparatie)
- Proiect Vitis HLS **2023.1**, facut pe 10.12 pe un PC Windows (`C:/Users/student/...`), din codul profesorului
  descarcat ca zip (cu testbench-ul vechi); C Simulation: `Test passed`.
- Codul sintetizat difera putin de cel din repo: `display_digits` primeste in plus `bool is_neg`, iar minusul se aprinde la
  `is_neg || d3 == 1`. Este echivalent functional, pentru ca `d3` este deja `(result < 0)`.
- RTL-ul ei afiseaza corect si semnul minus. Simulat cu top-ul de aici pe toate cele 65536 pozitii ale switch-urilor:
  0 erori. La viteza placii, dupa schimbarea cifrei, iesirea este gresita cel mult ~12 cicluri din 65536 (invizibil).

## Verificari facute
- **Caractere ascunse: nu exista.** Toate fisierele text, si toate versiunile lor din istoricul git, sunt ASCII curat:
  fara BOM, zero-width, caractere bidi, NBSP, caractere de control, trigraph-uri sau `\` la final de comentariu.
  RTL-ul din arhiva avea doar terminatii de linie Windows (CRLF), convertite la LF fara alta modificare.
- Codul C: comparatie exhaustiva HW vs model, pe toate cele 2^19 combinatii de intrari.
- Designul de placa: simulat ciclu cu ciclu, cu ambele variante de RTL, pe toate cele 65536 pozitii ale switch-urilor.

## ATENTIE: RTL-ul vechi din istoricul repo-ului profesorului este GRESIT
In primul commit (`5d23786`) exista Verilog generat de Vitis 2025.2 (sters apoi la "clean up"). Acel RTL **nu afiseaza
niciodata semnul minus**: intrarea pentru AN3 din multiplexorul de iesire este legata fix la `8'd255` (stins).

Cauza: autorul a modificat `extract_digit.cpp` (corectura pentru semn) **dupa** ultima sinteza. Logurile din istoric arata
asta: dupa ultima sinteza, doua rulari de C Simulation pica exact pe semn (`segment_data_hw = 0b11111111`,
`segment_data_sw = 0b10111111`), iar ultima C Simulation recompileaza doar `extract_digit.cpp` si trece.

**Codul C actual este corect.** Nu folosi RTL sau IP din acea versiune veche. Testbench-ul Vivado o detecteaza
(erori pe `AN3`, `seg=ff`, asteptat `bf`).

## Ce am modificat in codul C si de ce
1. `simple_calculator_tb.cpp`: `main()` nu returna nimic, asa ca Vitis raporta "0 errors" chiar daca testul pica.
   Acum returneaza 1 la orice eroare.
2. `simple_calculator_tb.cpp`: testul vechi verifica doar `code` 0..7 si `select_digit` one-hot. Pe placa `code`
   vine din 4 switch-uri, deci se poate ajunge si la 8..15. Testul nou verifica:
   - fontul de 7 segmente, segment cu segment;
   - 34 de vectori calculati de mana, cititi exact ca pe placa (ex. `"-032"`);
   - comparatie exhaustiva HW vs model: 32 a x 32 b x 2 baze x 16 coduri x 16 select = 524288 combinatii.
3. `simple_calculator_sw.cpp`: modelul vechi dadea `~a` pentru codurile 8..15, dar hardware-ul da `a + b` (ramura
   `default`). Pentru `select_digit` care nu e one-hot, lasa iesirile neinitializate. Modelul nou e scris pe `int`-uri
   obisnuite, independent de `ap_int`, si urmeaza hardware-ul pe tot spatiul de intrare.
4. `simple_calculator.h`, `simple_calculator_tb.h`: include guards (nu schimba nimic functional).

## Maparea pe placa
| Switch | Semnal | | LED / afisaj | Semnal |
|---|---|---|---|---|
| SW4..SW0 | `a` (cu semn, -16..15) | | LED[i] | arata SW[i] (`leds = {code, hex_dec, 0, b, a}`) |
| SW9..SW5 | `b` (cu semn, -16..15) | | LED10 | mereu stins |
| SW10 | nefolosit | | AN3 | semnul (`-` sau stins) |
| SW11 | `hex_dec` (0 = zecimal, 1 = hexa) | | AN2, AN1, AN0 | sute, zeci, unitati |
| SW15..SW12 | `code` (operatia) | | AN7..AN4 | stinse |

| code | Operatie | | code | Operatie |
|---|---|---|---|---|
| 0000 | a + b | | 0100 | ~(a & b) |
| 0001 | a - b | | 0101 | a ^ b |
| 0010 | a & b | | 0110 | -a |
| 0011 | a \| b | | 0111 | ~a |
| 1000..1111 | a + b (ramura `default`) | | | |

Rezultatul este intre -32 si 31, deci AN2 (sutele) arata mereu `0`.

## Pasi detaliati

### 1a. Vitis HLS 2023.1 (laborator)
Din folderul repo-ului: `vitis_hls -f run_hls.tcl`. Scriptul ruleaza C Simulation (se opreste daca pica), C Synthesis
si export IP. Proiectul HLS apare in `calculator_hls/`. In consola, la C Simulation, trebuie sa apara:
```
Font 7 segmente: 0 erori
Teste directe: 34 vectori, 0 erori
Test exhaustiv: 524288 combinatii, 0 erori
Test passed
```

### 1b. Vitis 2025.2 (alternativ)
**File -> Open Workspace** -> folderul repo-ului (cel care contine `_ide/` si `simple_calculator/`). Pe componenta
`simple_calculator`: **C SIMULATION -> Run** (acelasi mesaj ca mai sus), apoi **C SYNTHESIS -> Run**. Din linia de
comanda, din folderul `simple_calculator/` (aceleasi comenzi pe care le-a rulat IDE-ul, conform logurilor):
```
vitis-run --mode hls --csim --config hls_config.cfg --work_dir simple_calculator
v++ -c --mode hls --config hls_config.cfg --work_dir simple_calculator
```
`_ide/settings.json` contine caile de pe calculatorul autorului (`/home/cristi/...`). Asta afecteaza doar
auto-completarea din editor, nu compilarea.

### 2. Vivado - crearea proiectului
**Tools -> Run Tcl Script...** -> `create_project.tcl`. In Tcl Console scriptul afiseaza ce RTL a folosit si daca
modulul are `ap_clk`. Dupa fiecare noua sinteza HLS, ruleaza din nou scriptul.

### 3. Vivado - simulare (OBLIGATORIU inainte de bitstream)
**Run Simulation -> Run Behavioral Simulation**. Simularea se opreste singura (~84 ms simulati) si afiseaza in Tcl Console:
```
Verificari: 262144, erori: 0
TEST PASSED
```
Daca simularea se opreste inainte de mesaj, apasa **Run All**.

### 4. Placa
**Generate Bitstream -> Open Hardware Manager -> Open Target -> Auto Connect -> Program Device**.
Avertismente normale, pe care le poti ignora: `SW[10]` nefolosit; porturi nefolosite (`ap_rst`) in modulele generate de HLS.

## Teste pe placa
`_` = cifra stinsa. Switch-urile sunt scrise de la stanga la dreapta, exact ca pe placa (SW15 e cel mai din stanga).
LED-urile trebuie sa copieze switch-urile (mai putin LED10).

| # | Operatie | a | b | Baza | SW15..SW12 (code) | SW11 | SW10 | SW9..SW5 (b) | SW4..SW0 (a) | Afisaj AN3..AN0 |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | ADD | 7 | 5 | zec | `0000` | `0` | `0` | `00101` | `00111` | `_012` |
| 2 | ADD | 7 | 5 | hex | `0000` | `1` | `0` | `00101` | `00111` | `_00C` |
| 3 | ADD | -16 | -16 | zec | `0000` | `0` | `0` | `10000` | `10000` | `-032` |
| 4 | SUB | 15 | -16 | zec | `0001` | `0` | `0` | `10000` | `01111` | `_031` |
| 5 | SUB | 15 | -16 | hex | `0001` | `1` | `0` | `10000` | `01111` | `_01F` |
| 6 | AND | -6 | 13 | zec | `0010` | `0` | `0` | `01101` | `11010` | `_008` |
| 7 | OR | 6 | 3 | zec | `0011` | `0` | `0` | `00011` | `00110` | `_007` |
| 8 | NAND | 6 | 3 | zec | `0100` | `0` | `0` | `00011` | `00110` | `-003` |
| 9 | XOR | 6 | 3 | zec | `0101` | `0` | `0` | `00011` | `00110` | `_005` |
| 10 | NEG a | -16 | - | zec | `0110` | `0` | `0` | `00000` | `10000` | `_016` |
| 11 | NEG a | 5 | - | zec | `0110` | `0` | `0` | `00000` | `00101` | `-005` |
| 12 | NOT a | 0 | - | zec | `0111` | `0` | `0` | `00000` | `00000` | `-001` |
| 13 | code 9 -> ADD | 1 | 2 | zec | `1001` | `0` | `0` | `00010` | `00001` | `_003` |

Testele 3, 8, 11 si 12 verifica semnul minus, adica exact greseala din RTL-ul vechi.
