`timescale 1ns/10ps

`include "PATTERN.sv"
`ifdef GATE
	`include "MEDIAN_SYN.v"
`else
	`include "MEDIAN.sv"
`endif


module TESTBED;

`ifdef W63
localparam W = 63;
`else
localparam W = 15;
`endif

wire				rst_n;
wire				clk;
wire				in_valid;
wire signed	[11:0]	in_data;
wire				out_valid;
wire signed	[11:0]	out_data;

initial begin
	`ifdef GATE
		$sdf_annotate("MEDIAN_SYN.sdf", u_MEDIAN);
	`endif
	`ifdef DUMP
		`ifdef __ICARUS__
			$dumpfile("MEDIAN.vcd");
			$dumpvars(0, TESTBED);
		`else
			`ifdef GATE
				$fsdbDumpfile("MEDIAN_SYN.fsdb");
			`else
				$fsdbDumpfile("MEDIAN.fsdb");
			`endif
			$fsdbDumpvars(0, "+mda");
		`endif
	`endif
end

`ifdef SORT
MEDIAN_SORT u_MEDIAN (
	.rst_n(rst_n),
	.clk(clk),
	.in_valid(in_valid),
	.in_data(in_data),
	.out_valid(out_valid),
	.out_data(out_data)
);
`endif

`ifdef SORT_PIPE
MEDIAN_SORT_PIPE u_MEDIAN (
	.rst_n(rst_n),
	.clk(clk),
	.in_valid(in_valid),
	.in_data(in_data),
	.out_valid(out_valid),
	.out_data(out_data)
);
`endif

`ifdef OET
MEDIAN_OET u_MEDIAN (
	.rst_n(rst_n),
	.clk(clk),
	.in_valid(in_valid),
	.in_data(in_data),
	.out_valid(out_valid),
	.out_data(out_data)
);
`endif

`ifdef INSERT
MEDIAN_INSERT u_MEDIAN (
	.rst_n(rst_n),
	.clk(clk),
	.in_valid(in_valid),
	.in_data(in_data),
	.out_valid(out_valid),
	.out_data(out_data)
);
`endif

`ifdef INSERT_OPT
MEDIAN_INSERT_OPT u_MEDIAN (
	.rst_n(rst_n),
	.clk(clk),
	.in_valid(in_valid),
	.in_data(in_data),
	.out_valid(out_valid),
	.out_data(out_data)
);
`endif

PATTERN #(.W(W)) u_PATTERN (
	.rst_n(rst_n),
	.clk(clk),
	.in_valid(in_valid),
	.in_data(in_data),
	.out_valid(out_valid),
	.out_data(out_data)
);

endmodule
