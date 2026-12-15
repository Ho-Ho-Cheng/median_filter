#======================================================
#  Synthesis script (DESIGN, TAG, DEFINES and CYCLE come from 01_run_dc_shell)
#  Libraries are set in .synopsys_dc.setup
#======================================================
echo "DESIGN: $DESIGN"
echo "TAG: $TAG"
echo "DEFINES: $DEFINES"
echo "CYCLE: $CYCLE"
echo "NAND2 area: [get_attribute [get_lib_cells $NAND2_CELL] area]"

#======================================================
#  Read RTL
#======================================================
# own design library per run, so several runs can share this folder
file mkdir WORK_${TAG}
define_design_lib WORK -path WORK_${TAG}
set_svf -off
analyze -format sverilog -define $DEFINES MEDIAN.sv
elaborate $DESIGN
current_design $DESIGN
link

#======================================================
#  Constraints
#======================================================
set IN_DLY  [expr 0.5*$CYCLE]
set OUT_DLY [expr 0.5*$CYCLE]

create_clock -name clk -period $CYCLE clk
# 10 ps setup margin: SDF delays in gate sim can exceed the DC STA by a few ps
set_clock_uncertainty -setup 0.01 [get_clocks clk]
set_ideal_network -no_propagate clk
set_input_delay  $IN_DLY  -clock clk [all_inputs]
set_output_delay $OUT_DLY -clock clk [all_outputs]
set_input_delay 0 -clock clk clk
set_input_delay 0 -clock clk rst_n
set_load 0.05 [all_outputs]

#======================================================
#  Compile
#======================================================
uniquify
set_wire_load_mode top
set_fix_multiple_port_nets -all -buffer_constants
compile_ultra

#======================================================
#  Reports
#======================================================
report_timing    > Report/${TAG}.timing
report_area      > Report/${TAG}.area
report_power     > Report/${TAG}.power
report_qor       > Report/${TAG}.qor
report_reference > Report/${TAG}.reference
report_resource  > Report/${TAG}.resource
check_design     > Report/${TAG}.check

#======================================================
#  Netlist
#======================================================
set bus_inference_style "%s\[%d\]"
set bus_naming_style "%s\[%d\]"
set hdlout_internal_busses true
change_names -hierarchy -rule verilog
define_name_rules name_rule -allowed "a-z A-Z 0-9 _" -max_length 255 -type cell
define_name_rules name_rule -allowed "a-z A-Z 0-9 _[]" -max_length 255 -type net
define_name_rules name_rule -map {{"\\*cell\\*" "cell"}}
change_names -hierarchy -rules name_rule

set verilogout_higher_designs_first true
write -format verilog -hierarchy -output Netlist/${TAG}_SYN.v
write_sdf -version 3.0 -context verilog -load_delay cell -significant_digits 6 Netlist/${TAG}_SYN.sdf
write_sdc Netlist/${TAG}_SYN.sdc

exit
