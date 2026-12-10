# Ruleaza fluxul complet Vitis HLS (varianta clasica, ex. 2023.1 din laborator):
# C simulation -> C synthesis -> export IP.
#
# Din folderul repo-ului (cel care contine acest fisier):
#     vitis_hls -f run_hls.tcl
#
# Proiectul HLS se creeaza in calculator_hls/ (RTL in calculator_hls/solution1/syn/verilog),
# unde il gaseste apoi create_project.tcl. Daca C simulation pica, scriptul se opreste.
#
# Ceasul este 10ns, adica exact ceasul de 100MHz al placii: in aceasta varianta modulul
# generat are port ap_clk (este secvential), iar create_project.tcl il leaga la CLK100MHZ.

set src [file join [file dirname [file normalize [info script]]] simple_calculator]

if {[catch {open_project -reset calculator_hls} err]} {
    error "open_project -reset a esuat: $err\
\nAcest script se ruleaza cu Vitis HLS (vitis_hls -f run_hls.tcl), NU in Vivado.\
\nIn Vivado ruleaza create_project.tcl (RTL-ul HLS este deja inclus in hls_rtl/)."
}
set_top simple_calculator

add_files [file join $src simple_calculator.h]
add_files [file join $src operation.cpp]
add_files [file join $src extract_digit.cpp]
add_files [file join $src display_digits.cpp]
add_files [file join $src simple_calculator.cpp]

add_files -tb [file join $src simple_calculator_tb.h] -cflags "-Wno-unknown-pragmas"
add_files -tb [file join $src simple_calculator_tb.cpp] -cflags "-Wno-unknown-pragmas"
add_files -tb [file join $src simple_calculator_sw.cpp] -cflags "-Wno-unknown-pragmas"

open_solution -reset "solution1" -flow_target vivado
set_part {xc7a100t-csg324-1}
create_clock -period 10 -name default
config_export -format ip_catalog -rtl verilog

csim_design
csynth_design
export_design -rtl verilog -format ip_catalog

exit
