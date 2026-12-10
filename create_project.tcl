# Creeaza proiectul Vivado pentru calculatorul HLS pe Nexys A7-100T.
#
# In Vivado: Tools -> Run Tcl Script... -> alegi acest fisier.
#
# RTL-ul modulului simple_calculator (generat de HLS) este ales astfel:
#   1. daca ai setat hls_rtl_dir in Tcl Console inainte, se foloseste acel folder:
#          set hls_rtl_dir C:/drum/catre/folderul/cu/simple_calculator.v
#          source C:/drum/catre/create_project.tcl
#   2. altfel, cel mai nou RTL generat de HLS gasit in acest folder, in .../syn/verilog,
#      .../impl/verilog sau .../ip/hdl/verilog (Vitis 2025.2 cu hls_config.cfg, sau
#      Vitis HLS 2023.1 cu run_hls.tcl);
#   3. altfel, RTL-ul deja generat si verificat din hls_rtl/vitis_hls_2023_1.
#
# Dupa o noua sinteza HLS, ruleaza din nou acest script.

set origin [file dirname [file normalize [info script]]]
set bundled_rtl [file join $origin hls_rtl vitis_hls_2023_1]

# Cauta recursiv fisierele simple_calculator.v generate de HLS, doar in folderele
# .../syn/verilog, .../impl/verilog sau .../ip/hdl/verilog (NU in .../sim/verilog,
# unde co-simularea pune si testbench-ul ei automat).
proc find_hls_rtl {dir skip} {
    set found {}
    foreach sub [glob -nocomplain -types d -directory $dir *] {
        if {[file tail $sub] in $skip} { continue }
        set candidate [file join $sub simple_calculator.v]
        set parent [file tail [file dirname $sub]]
        if {[file tail $sub] eq "verilog" && $parent in {syn impl hdl} && [file isfile $candidate]} {
            lappend found $candidate
        }
        set found [concat $found [find_hls_rtl $sub $skip]]
    }
    return $found
}

if {[info exists ::hls_rtl_dir]} {
    set rtl_dir [file normalize $::hls_rtl_dir]
    if {![file isfile [file join $rtl_dir simple_calculator.v]]} {
        error "Nu exista simple_calculator.v in $rtl_dir"
    }
} else {
    set rtl_dir ""
    set newest -1
    foreach f [find_hls_rtl $origin {vivado_project .git .Xil fpga hls_rtl sim csim}] {
        if {[file mtime $f] > $newest} {
            set newest [file mtime $f]
            set rtl_dir [file dirname $f]
        }
    }
    if {$rtl_dir eq ""} {
        if {![file isfile [file join $bundled_rtl simple_calculator.v]]} {
            error "Nu gasesc Verilog-ul generat de HLS (simple_calculator.v) sub $origin."
        }
        set rtl_dir $bundled_rtl
        puts "Nu am gasit RTL generat de tine: folosesc RTL-ul inclus (Vitis HLS 2023.1)."
    }
}

set hls_rtl [lsort [glob -directory $rtl_dir *.v]]
puts "RTL generat de HLS folosit din: $rtl_dir"
foreach f $hls_rtl { puts "    [file tail $f]" }

# Varianta secventiala (ex. Vitis HLS 2023.1, clock 10ns) are port ap_clk; cea combinationala nu.
set fh [open [file join $rtl_dir simple_calculator.v] r]
set rtl_text [read $fh]
close $fh
set has_clk [regexp {\minput\s+ap_clk\s*;} $rtl_text]
if {$has_clk} {
    puts "Modulul HLS are ap_clk (varianta secventiala): il leg la CLK100MHZ (define HLS_HAS_CLK)."
} else {
    puts "Modulul HLS nu are ap_clk (varianta combinationala)."
}

create_project simple_calculator_fpga [file join $origin vivado_project] -part xc7a100tcsg324-1 -force

# sursele de design: RTL-ul generat de HLS + top-ul pentru placa
add_files -fileset sources_1 $hls_rtl
add_files -fileset sources_1 [file join $origin fpga calculator_top.v]

# testbench-ul pentru top
add_files -fileset sim_1 [file join $origin fpga calculator_top_tb.v]

# pinii placii Nexys A7-100T
add_files -fileset constrs_1 [file join $origin fpga nexys_a7.xdc]

if {$has_clk} {
    set_property verilog_define {HLS_HAS_CLK} [get_filesets sources_1]
    set_property verilog_define {HLS_HAS_CLK} [get_filesets sim_1]
}

set_property top CALCULATOR_TOP [get_filesets sources_1]
set_property top CALCULATOR_TOP_TB [get_filesets sim_1]
# testbench-ul are nevoie de ~84 ms simulati si se opreste singur cu $finish
set_property -name {xsim.simulate.runtime} -value {100ms} -objects [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "Proiect creat in [file join $origin vivado_project]"
