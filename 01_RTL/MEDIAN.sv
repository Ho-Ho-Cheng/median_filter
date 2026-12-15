//=====================================================================
//   Circuit SORT : shift-register window + Batcher odd-even mergesort, all CAS levels in one cycle
//   CAS levels : W15 1 layer1, 2-3 layer2, 4-6 layer3, 7-10 layer4; W63 adds 11-15 layer5, 16-21 layer6
//=====================================================================
module MEDIAN_SORT(
	// Input
	rst_n,
	clk,
	in_valid,
	in_data,
	// Output
	out_valid,
	out_data
);

//---------------------------------------------------------------------
//   PORT
//---------------------------------------------------------------------
input				rst_n;
input				clk;
input				in_valid;
input signed		[11:0]	in_data;

output reg			out_valid;
output reg signed	[11:0]	out_data;

//---------------------------------------------------------------------
//   PARAMETER
//---------------------------------------------------------------------
`ifdef W63
localparam W = 63;
`else
localparam W = 15;
`endif

integer i, j;
integer a, b, c, d, e, f, g, h, k, l;
`ifdef W63
integer m, n, o, q, r, s, t, u, v, x, y;
`endif

//---------------------------------------------------------------------
//   DECLARATION
//---------------------------------------------------------------------
// input
reg signed [11:0] in_data_reg;
reg in_valid_reg, in_valid_reg_reg;

// window
reg signed [11:0] window [0:W-1];
reg signed [11:0] window_comb [0:W-1];
reg [$clog2(W+1)-1:0] counter, counter_comb;
wire vld_in;

// sorting network
reg signed [11:0] layer1 [0:W-1];
reg signed [11:0] layer2_d2 [0:W-1], layer2 [0:W-1];
reg signed [11:0] layer3_d4 [0:W-1], layer3_d2 [0:W-1], layer3 [0:W-1];
reg signed [11:0] layer4_d8 [0:W-1], layer4_d4 [0:W-1], layer4_d2 [0:W-1], layer4 [0:W-1];
`ifdef W63
reg signed [11:0] layer5_d16 [0:W-1], layer5_d8 [0:W-1], layer5_d4 [0:W-1], layer5_d2 [0:W-1], layer5 [0:W-1];
reg signed [11:0] layer6_d32 [0:W-1], layer6_d16 [0:W-1], layer6_d8 [0:W-1], layer6_d4 [0:W-1], layer6_d2 [0:W-1], layer6 [0:W-1];
`endif
wire signed [11:0] median;

// output
wire out_valid_comb;
wire signed [11:0] out_data_comb;

//---------------------------------------------------------------------
//   DESIGN
//---------------------------------------------------------------------
// in_data_reg
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		in_data_reg <= 0;
	else
		in_data_reg <= in_data;
end

// in_valid_reg
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		in_valid_reg <= 0;
	else
		in_valid_reg <= in_valid;
end

// in_valid_reg_reg
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		in_valid_reg_reg <= 0;
	else
		in_valid_reg_reg <= in_valid_reg;
end

// window_FIFO
always @(posedge clk, negedge rst_n) begin
	if(~rst_n) begin
		for(i = 0; i < W; i = i + 1)
			window[i] <= 0;
	end else begin
		for(i = 0; i < W; i = i + 1)
			window[i] <= window_comb[i];
	end
end
always @(*) begin
	for(j = 0; j < W; j = j + 1) begin
		if(!in_valid_reg) begin
			window_comb[j] = window[j];
		end else begin
			if(j == 0)
				window_comb[j] = in_data_reg;
			else
				window_comb[j] = window[j-1];
		end
	end
end

// counter
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		counter <= 0;
	else
		counter <= counter_comb;
end
always @(*) begin
	if(in_valid_reg && counter != W)
		counter_comb = counter + 1;
	else
		counter_comb = counter;
end

// vld_in
assign vld_in = in_valid_reg_reg && (counter == W);

//--------------- layer 1 : sorted blocks of 1 -> sorted blocks of 2 ---------------

// layer1 (level 1)
always @(*) begin
	for(a = 0; a < W; a = a + 1)
		layer1[a] = window[a];
	for(a = 0; a + 1 < W; a = a + 1) begin
		if(a % 2 == 0) begin		// (0,1)
			if(window[a] > window[a+1]) begin
				layer1[a]   = window[a+1];
				layer1[a+1] = window[a];
			end
		end
	end
end

//--------------- layer 2 : sorted blocks of 2 -> sorted blocks of 4 ---------------

// layer2_d2 (level 2)
always @(*) begin
	for(b = 0; b < W; b = b + 1)
		layer2_d2[b] = layer1[b];
	for(b = 0; b + 2 < W; b = b + 1) begin
		if(b % 4 < 2) begin		// (0,2) (1,3)
			if(layer1[b] > layer1[b+2]) begin
				layer2_d2[b]   = layer1[b+2];
				layer2_d2[b+2] = layer1[b];
			end
		end
	end
end

// layer2 (level 3)
always @(*) begin
	for(c = 0; c < W; c = c + 1)
		layer2[c] = layer2_d2[c];
	for(c = 0; c + 1 < W; c = c + 1) begin
		if(c % 2 == 1 && c % 4 < 3) begin		// (1,2)
			if(layer2_d2[c] > layer2_d2[c+1]) begin
				layer2[c]   = layer2_d2[c+1];
				layer2[c+1] = layer2_d2[c];
			end
		end
	end
end

//--------------- layer 3 : sorted blocks of 4 -> sorted blocks of 8 ---------------

// layer3_d4 (level 4)
always @(*) begin
	for(d = 0; d < W; d = d + 1)
		layer3_d4[d] = layer2[d];
	for(d = 0; d + 4 < W; d = d + 1) begin
		if(d % 8 < 4) begin		// (0,4) (1,5) (2,6) (3,7)
			if(layer2[d] > layer2[d+4]) begin
				layer3_d4[d]   = layer2[d+4];
				layer3_d4[d+4] = layer2[d];
			end
		end
	end
end

// layer3_d2 (level 5)
always @(*) begin
	for(e = 0; e < W; e = e + 1)
		layer3_d2[e] = layer3_d4[e];
	for(e = 0; e + 2 < W; e = e + 1) begin
		if(e % 4 >= 2 && e % 8 < 6) begin		// (2,4) (3,5)
			if(layer3_d4[e] > layer3_d4[e+2]) begin
				layer3_d2[e]   = layer3_d4[e+2];
				layer3_d2[e+2] = layer3_d4[e];
			end
		end
	end
end

// layer3 (level 6)
always @(*) begin
	for(f = 0; f < W; f = f + 1)
		layer3[f] = layer3_d2[f];
	for(f = 0; f + 1 < W; f = f + 1) begin
		if(f % 2 == 1 && f % 8 < 7) begin		// (1,2) (3,4) (5,6)
			if(layer3_d2[f] > layer3_d2[f+1]) begin
				layer3[f]   = layer3_d2[f+1];
				layer3[f+1] = layer3_d2[f];
			end
		end
	end
end

//--------------- layer 4 : sorted blocks of 8 -> sorted blocks of 16 ---------------

// layer4_d8 (level 7)
always @(*) begin
	for(g = 0; g < W; g = g + 1)
		layer4_d8[g] = layer3[g];
	for(g = 0; g + 8 < W; g = g + 1) begin
		if(g % 16 < 8) begin		// (0,8) (1,9) (2,10) (3,11) (4,12) (5,13) (6,14) (7,15)
			if(layer3[g] > layer3[g+8]) begin
				layer4_d8[g]   = layer3[g+8];
				layer4_d8[g+8] = layer3[g];
			end
		end
	end
end

// layer4_d4 (level 8)
always @(*) begin
	for(h = 0; h < W; h = h + 1)
		layer4_d4[h] = layer4_d8[h];
	for(h = 0; h + 4 < W; h = h + 1) begin
		if(h % 8 >= 4 && h % 16 < 12) begin		// (4,8) (5,9) (6,10) (7,11)
			if(layer4_d8[h] > layer4_d8[h+4]) begin
				layer4_d4[h]   = layer4_d8[h+4];
				layer4_d4[h+4] = layer4_d8[h];
			end
		end
	end
end

// layer4_d2 (level 9)
always @(*) begin
	for(k = 0; k < W; k = k + 1)
		layer4_d2[k] = layer4_d4[k];
	for(k = 0; k + 2 < W; k = k + 1) begin
		if(k % 4 >= 2 && k % 16 < 14) begin		// (2,4) (3,5) (6,8) (7,9) (10,12) (11,13)
			if(layer4_d4[k] > layer4_d4[k+2]) begin
				layer4_d2[k]   = layer4_d4[k+2];
				layer4_d2[k+2] = layer4_d4[k];
			end
		end
	end
end

// layer4 (level 10)
always @(*) begin
	for(l = 0; l < W; l = l + 1)
		layer4[l] = layer4_d2[l];
	for(l = 0; l + 1 < W; l = l + 1) begin
		if(l % 2 == 1 && l % 16 < 15) begin		// (1,2) (3,4) (5,6) (7,8) (9,10) (11,12) (13,14)
			if(layer4_d2[l] > layer4_d2[l+1]) begin
				layer4[l]   = layer4_d2[l+1];
				layer4[l+1] = layer4_d2[l];
			end
		end
	end
end

`ifdef W63
//--------------- layer 5 : sorted blocks of 16 -> sorted blocks of 32 ---------------

// layer5_d16 (level 11)
always @(*) begin
	for(m = 0; m < W; m = m + 1)
		layer5_d16[m] = layer4[m];
	for(m = 0; m + 16 < W; m = m + 1) begin
		if(m % 32 < 16) begin		// (0,16) (1,17) (2,18) ... (15,31)
			if(layer4[m] > layer4[m+16]) begin
				layer5_d16[m]    = layer4[m+16];
				layer5_d16[m+16] = layer4[m];
			end
		end
	end
end

// layer5_d8 (level 12)
always @(*) begin
	for(n = 0; n < W; n = n + 1)
		layer5_d8[n] = layer5_d16[n];
	for(n = 0; n + 8 < W; n = n + 1) begin
		if(n % 16 >= 8 && n % 32 < 24) begin		// (8,16) (9,17) (10,18) (11,19) (12,20) (13,21) (14,22) (15,23)
			if(layer5_d16[n] > layer5_d16[n+8]) begin
				layer5_d8[n]   = layer5_d16[n+8];
				layer5_d8[n+8] = layer5_d16[n];
			end
		end
	end
end

// layer5_d4 (level 13)
always @(*) begin
	for(o = 0; o < W; o = o + 1)
		layer5_d4[o] = layer5_d8[o];
	for(o = 0; o + 4 < W; o = o + 1) begin
		if(o % 8 >= 4 && o % 32 < 28) begin		// (4,8) (5,9) (6,10) ... (23,27)
			if(layer5_d8[o] > layer5_d8[o+4]) begin
				layer5_d4[o]   = layer5_d8[o+4];
				layer5_d4[o+4] = layer5_d8[o];
			end
		end
	end
end

// layer5_d2 (level 14)
always @(*) begin
	for(q = 0; q < W; q = q + 1)
		layer5_d2[q] = layer5_d4[q];
	for(q = 0; q + 2 < W; q = q + 1) begin
		if(q % 4 >= 2 && q % 32 < 30) begin		// (2,4) (3,5) (6,8) ... (27,29)
			if(layer5_d4[q] > layer5_d4[q+2]) begin
				layer5_d2[q]   = layer5_d4[q+2];
				layer5_d2[q+2] = layer5_d4[q];
			end
		end
	end
end

// layer5 (level 15)
always @(*) begin
	for(r = 0; r < W; r = r + 1)
		layer5[r] = layer5_d2[r];
	for(r = 0; r + 1 < W; r = r + 1) begin
		if(r % 2 == 1 && r % 32 < 31) begin		// (1,2) (3,4) (5,6) ... (29,30)
			if(layer5_d2[r] > layer5_d2[r+1]) begin
				layer5[r]   = layer5_d2[r+1];
				layer5[r+1] = layer5_d2[r];
			end
		end
	end
end

//--------------- layer 6 : sorted blocks of 32 -> sorted blocks of 64 ---------------

// layer6_d32 (level 16)
always @(*) begin
	for(s = 0; s < W; s = s + 1)
		layer6_d32[s] = layer5[s];
	for(s = 0; s + 32 < W; s = s + 1) begin
		if(s % 64 < 32) begin		// (0,32) (1,33) (2,34) ... (31,63)
			if(layer5[s] > layer5[s+32]) begin
				layer6_d32[s]    = layer5[s+32];
				layer6_d32[s+32] = layer5[s];
			end
		end
	end
end

// layer6_d16 (level 17)
always @(*) begin
	for(t = 0; t < W; t = t + 1)
		layer6_d16[t] = layer6_d32[t];
	for(t = 0; t + 16 < W; t = t + 1) begin
		if(t % 32 >= 16 && t % 64 < 48) begin		// (16,32) (17,33) (18,34) ... (31,47)
			if(layer6_d32[t] > layer6_d32[t+16]) begin
				layer6_d16[t]    = layer6_d32[t+16];
				layer6_d16[t+16] = layer6_d32[t];
			end
		end
	end
end

// layer6_d8 (level 18)
always @(*) begin
	for(u = 0; u < W; u = u + 1)
		layer6_d8[u] = layer6_d16[u];
	for(u = 0; u + 8 < W; u = u + 1) begin
		if(u % 16 >= 8 && u % 64 < 56) begin		// (8,16) (9,17) (10,18) ... (47,55)
			if(layer6_d16[u] > layer6_d16[u+8]) begin
				layer6_d8[u]   = layer6_d16[u+8];
				layer6_d8[u+8] = layer6_d16[u];
			end
		end
	end
end

// layer6_d4 (level 19)
always @(*) begin
	for(v = 0; v < W; v = v + 1)
		layer6_d4[v] = layer6_d8[v];
	for(v = 0; v + 4 < W; v = v + 1) begin
		if(v % 8 >= 4 && v % 64 < 60) begin		// (4,8) (5,9) (6,10) ... (55,59)
			if(layer6_d8[v] > layer6_d8[v+4]) begin
				layer6_d4[v]   = layer6_d8[v+4];
				layer6_d4[v+4] = layer6_d8[v];
			end
		end
	end
end

// layer6_d2 (level 20)
always @(*) begin
	for(x = 0; x < W; x = x + 1)
		layer6_d2[x] = layer6_d4[x];
	for(x = 0; x + 2 < W; x = x + 1) begin
		if(x % 4 >= 2 && x % 64 < 62) begin		// (2,4) (3,5) (6,8) ... (59,61)
			if(layer6_d4[x] > layer6_d4[x+2]) begin
				layer6_d2[x]   = layer6_d4[x+2];
				layer6_d2[x+2] = layer6_d4[x];
			end
		end
	end
end

// layer6 (level 21)
always @(*) begin
	for(y = 0; y < W; y = y + 1)
		layer6[y] = layer6_d2[y];
	for(y = 0; y + 1 < W; y = y + 1) begin
		if(y % 2 == 1 && y % 64 < 63) begin		// (1,2) (3,4) (5,6) ... (61,62)
			if(layer6_d2[y] > layer6_d2[y+1]) begin
				layer6[y]   = layer6_d2[y+1];
				layer6[y+1] = layer6_d2[y];
			end
		end
	end
end

`endif
// median
`ifdef W63
assign median = layer6[(W-1)/2];
`else
assign median = layer4[(W-1)/2];
`endif

// out_valid
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		out_valid <= 0;
	else
		out_valid <= out_valid_comb;
end
assign out_valid_comb = vld_in;

// out_data
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		out_data <= 0;
	else
		out_data <= out_data_comb;
end
assign out_data_comb = out_valid_comb ? median : 0;

endmodule


//=====================================================================
//   Circuit SORT_PIPE : Batcher odd-even mergesort with pipeline registers, at most 4 CAS levels per cycle
//   W15 registers after level 4, 7             -> 4|3|3
//   W63 registers after level 4, 8, 12, 15, 18 -> 4|4|4|3|3|3
//=====================================================================
module MEDIAN_SORT_PIPE(
	// Input
	rst_n,
	clk,
	in_valid,
	in_data,
	// Output
	out_valid,
	out_data
);

//---------------------------------------------------------------------
//   PORT
//---------------------------------------------------------------------
input				rst_n;
input				clk;
input				in_valid;
input signed		[11:0]	in_data;

output reg			out_valid;
output reg signed	[11:0]	out_data;

//---------------------------------------------------------------------
//   PARAMETER
//---------------------------------------------------------------------
`ifdef W63
localparam W = 63;
localparam NPIPE = 5;	// pipeline registers
`else
localparam W = 15;
localparam NPIPE = 2;
`endif

integer i, j;
integer a, b, c, d, e, f, g, h, k, l;
`ifdef W63
integer m, n, o, q, r, s, t, u, v, x, y;
`endif

//---------------------------------------------------------------------
//   DECLARATION
//---------------------------------------------------------------------
// input
reg signed [11:0] in_data_reg;
reg in_valid_reg, in_valid_reg_reg;

// window
reg signed [11:0] window [0:W-1];
reg signed [11:0] window_comb [0:W-1];
reg [$clog2(W+1)-1:0] counter, counter_comb;
wire vld_in;

// sorting network
reg signed [11:0] layer1 [0:W-1];
reg signed [11:0] layer2_d2 [0:W-1], layer2 [0:W-1];
reg signed [11:0] layer3_d4 [0:W-1], layer3_d2 [0:W-1], layer3 [0:W-1];
reg signed [11:0] layer4_d8 [0:W-1], layer4_d4 [0:W-1], layer4_d2 [0:W-1], layer4 [0:W-1];
`ifdef W63
reg signed [11:0] layer5_d16 [0:W-1], layer5_d8 [0:W-1], layer5_d4 [0:W-1], layer5_d2 [0:W-1], layer5 [0:W-1];
reg signed [11:0] layer6_d32 [0:W-1], layer6_d16 [0:W-1], layer6_d8 [0:W-1], layer6_d4 [0:W-1], layer6_d2 [0:W-1], layer6 [0:W-1];
`endif
wire signed [11:0] median;

// pipeline registers
reg signed [11:0] layer3_d4_reg [0:W-1];
`ifdef W63
reg signed [11:0] layer4_d4_reg [0:W-1];
reg signed [11:0] layer5_d8_reg [0:W-1], layer5_reg [0:W-1], layer6_d8_reg [0:W-1];
`else
reg signed [11:0] layer4_d8_reg [0:W-1];
`endif

// valid pipeline
reg [NPIPE-1:0] vld_pipe;
wire [NPIPE-1:0] vld_pipe_comb;

// output
wire out_valid_comb;
wire signed [11:0] out_data_comb;

//---------------------------------------------------------------------
//   DESIGN
//---------------------------------------------------------------------
// in_data_reg
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		in_data_reg <= 0;
	else
		in_data_reg <= in_data;
end

// in_valid_reg
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		in_valid_reg <= 0;
	else
		in_valid_reg <= in_valid;
end

// in_valid_reg_reg
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		in_valid_reg_reg <= 0;
	else
		in_valid_reg_reg <= in_valid_reg;
end

// window_FIFO
always @(posedge clk, negedge rst_n) begin
	if(~rst_n) begin
		for(i = 0; i < W; i = i + 1)
			window[i] <= 0;
	end else begin
		for(i = 0; i < W; i = i + 1)
			window[i] <= window_comb[i];
	end
end
always @(*) begin
	for(j = 0; j < W; j = j + 1) begin
		if(!in_valid_reg) begin
			window_comb[j] = window[j];
		end else begin
			if(j == 0)
				window_comb[j] = in_data_reg;
			else
				window_comb[j] = window[j-1];
		end
	end
end

// counter
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		counter <= 0;
	else
		counter <= counter_comb;
end
always @(*) begin
	if(in_valid_reg && counter != W)
		counter_comb = counter + 1;
	else
		counter_comb = counter;
end

// vld_in
assign vld_in = in_valid_reg_reg && (counter == W);

//--------------- layer 1 : sorted blocks of 1 -> sorted blocks of 2 ---------------

// layer1 (level 1)
always @(*) begin
	for(a = 0; a < W; a = a + 1)
		layer1[a] = window[a];
	for(a = 0; a + 1 < W; a = a + 1) begin
		if(a % 2 == 0) begin		// (0,1)
			if(window[a] > window[a+1]) begin
				layer1[a]   = window[a+1];
				layer1[a+1] = window[a];
			end
		end
	end
end

//--------------- layer 2 : sorted blocks of 2 -> sorted blocks of 4 ---------------

// layer2_d2 (level 2)
always @(*) begin
	for(b = 0; b < W; b = b + 1)
		layer2_d2[b] = layer1[b];
	for(b = 0; b + 2 < W; b = b + 1) begin
		if(b % 4 < 2) begin		// (0,2) (1,3)
			if(layer1[b] > layer1[b+2]) begin
				layer2_d2[b]   = layer1[b+2];
				layer2_d2[b+2] = layer1[b];
			end
		end
	end
end

// layer2 (level 3)
always @(*) begin
	for(c = 0; c < W; c = c + 1)
		layer2[c] = layer2_d2[c];
	for(c = 0; c + 1 < W; c = c + 1) begin
		if(c % 2 == 1 && c % 4 < 3) begin		// (1,2)
			if(layer2_d2[c] > layer2_d2[c+1]) begin
				layer2[c]   = layer2_d2[c+1];
				layer2[c+1] = layer2_d2[c];
			end
		end
	end
end

//--------------- layer 3 : sorted blocks of 4 -> sorted blocks of 8 ---------------

// layer3_d4 (level 4)
always @(*) begin
	for(d = 0; d < W; d = d + 1)
		layer3_d4[d] = layer2[d];
	for(d = 0; d + 4 < W; d = d + 1) begin
		if(d % 8 < 4) begin		// (0,4) (1,5) (2,6) (3,7)
			if(layer2[d] > layer2[d+4]) begin
				layer3_d4[d]   = layer2[d+4];
				layer3_d4[d+4] = layer2[d];
			end
		end
	end
end

// layer3_d4_reg (pipeline register after level 4)
always @(posedge clk, negedge rst_n) begin
	if(~rst_n) begin
		for(i = 0; i < W; i = i + 1)
			layer3_d4_reg[i] <= 0;
	end else begin
		for(i = 0; i < W; i = i + 1)
			layer3_d4_reg[i] <= layer3_d4[i];
	end
end

// layer3_d2 (level 5)
always @(*) begin
	for(e = 0; e < W; e = e + 1)
		layer3_d2[e] = layer3_d4_reg[e];
	for(e = 0; e + 2 < W; e = e + 1) begin
		if(e % 4 >= 2 && e % 8 < 6) begin		// (2,4) (3,5)
			if(layer3_d4_reg[e] > layer3_d4_reg[e+2]) begin
				layer3_d2[e]   = layer3_d4_reg[e+2];
				layer3_d2[e+2] = layer3_d4_reg[e];
			end
		end
	end
end

// layer3 (level 6)
always @(*) begin
	for(f = 0; f < W; f = f + 1)
		layer3[f] = layer3_d2[f];
	for(f = 0; f + 1 < W; f = f + 1) begin
		if(f % 2 == 1 && f % 8 < 7) begin		// (1,2) (3,4) (5,6)
			if(layer3_d2[f] > layer3_d2[f+1]) begin
				layer3[f]   = layer3_d2[f+1];
				layer3[f+1] = layer3_d2[f];
			end
		end
	end
end

//--------------- layer 4 : sorted blocks of 8 -> sorted blocks of 16 ---------------

// layer4_d8 (level 7)
always @(*) begin
	for(g = 0; g < W; g = g + 1)
		layer4_d8[g] = layer3[g];
	for(g = 0; g + 8 < W; g = g + 1) begin
		if(g % 16 < 8) begin		// (0,8) (1,9) (2,10) (3,11) (4,12) (5,13) (6,14) (7,15)
			if(layer3[g] > layer3[g+8]) begin
				layer4_d8[g]   = layer3[g+8];
				layer4_d8[g+8] = layer3[g];
			end
		end
	end
end

`ifdef W63
// layer4_d4 (level 8)
always @(*) begin
	for(h = 0; h < W; h = h + 1)
		layer4_d4[h] = layer4_d8[h];
	for(h = 0; h + 4 < W; h = h + 1) begin
		if(h % 8 >= 4 && h % 16 < 12) begin		// (4,8) (5,9) (6,10) (7,11)
			if(layer4_d8[h] > layer4_d8[h+4]) begin
				layer4_d4[h]   = layer4_d8[h+4];
				layer4_d4[h+4] = layer4_d8[h];
			end
		end
	end
end

// layer4_d4_reg (pipeline register after level 8)
always @(posedge clk, negedge rst_n) begin
	if(~rst_n) begin
		for(i = 0; i < W; i = i + 1)
			layer4_d4_reg[i] <= 0;
	end else begin
		for(i = 0; i < W; i = i + 1)
			layer4_d4_reg[i] <= layer4_d4[i];
	end
end

// layer4_d2 (level 9)
always @(*) begin
	for(k = 0; k < W; k = k + 1)
		layer4_d2[k] = layer4_d4_reg[k];
	for(k = 0; k + 2 < W; k = k + 1) begin
		if(k % 4 >= 2 && k % 16 < 14) begin		// (2,4) (3,5) (6,8) (7,9) (10,12) (11,13)
			if(layer4_d4_reg[k] > layer4_d4_reg[k+2]) begin
				layer4_d2[k]   = layer4_d4_reg[k+2];
				layer4_d2[k+2] = layer4_d4_reg[k];
			end
		end
	end
end
`else
// layer4_d8_reg (pipeline register after level 7)
always @(posedge clk, negedge rst_n) begin
	if(~rst_n) begin
		for(i = 0; i < W; i = i + 1)
			layer4_d8_reg[i] <= 0;
	end else begin
		for(i = 0; i < W; i = i + 1)
			layer4_d8_reg[i] <= layer4_d8[i];
	end
end

// layer4_d4 (level 8)
always @(*) begin
	for(h = 0; h < W; h = h + 1)
		layer4_d4[h] = layer4_d8_reg[h];
	for(h = 0; h + 4 < W; h = h + 1) begin
		if(h % 8 >= 4 && h % 16 < 12) begin		// (4,8) (5,9) (6,10) (7,11)
			if(layer4_d8_reg[h] > layer4_d8_reg[h+4]) begin
				layer4_d4[h]   = layer4_d8_reg[h+4];
				layer4_d4[h+4] = layer4_d8_reg[h];
			end
		end
	end
end

// layer4_d2 (level 9)
always @(*) begin
	for(k = 0; k < W; k = k + 1)
		layer4_d2[k] = layer4_d4[k];
	for(k = 0; k + 2 < W; k = k + 1) begin
		if(k % 4 >= 2 && k % 16 < 14) begin		// (2,4) (3,5) (6,8) (7,9) (10,12) (11,13)
			if(layer4_d4[k] > layer4_d4[k+2]) begin
				layer4_d2[k]   = layer4_d4[k+2];
				layer4_d2[k+2] = layer4_d4[k];
			end
		end
	end
end
`endif

// layer4 (level 10)
always @(*) begin
	for(l = 0; l < W; l = l + 1)
		layer4[l] = layer4_d2[l];
	for(l = 0; l + 1 < W; l = l + 1) begin
		if(l % 2 == 1 && l % 16 < 15) begin		// (1,2) (3,4) (5,6) (7,8) (9,10) (11,12) (13,14)
			if(layer4_d2[l] > layer4_d2[l+1]) begin
				layer4[l]   = layer4_d2[l+1];
				layer4[l+1] = layer4_d2[l];
			end
		end
	end
end

`ifdef W63
//--------------- layer 5 : sorted blocks of 16 -> sorted blocks of 32 ---------------

// layer5_d16 (level 11)
always @(*) begin
	for(m = 0; m < W; m = m + 1)
		layer5_d16[m] = layer4[m];
	for(m = 0; m + 16 < W; m = m + 1) begin
		if(m % 32 < 16) begin		// (0,16) (1,17) (2,18) ... (15,31)
			if(layer4[m] > layer4[m+16]) begin
				layer5_d16[m]    = layer4[m+16];
				layer5_d16[m+16] = layer4[m];
			end
		end
	end
end

// layer5_d8 (level 12)
always @(*) begin
	for(n = 0; n < W; n = n + 1)
		layer5_d8[n] = layer5_d16[n];
	for(n = 0; n + 8 < W; n = n + 1) begin
		if(n % 16 >= 8 && n % 32 < 24) begin		// (8,16) (9,17) (10,18) (11,19) (12,20) (13,21) (14,22) (15,23)
			if(layer5_d16[n] > layer5_d16[n+8]) begin
				layer5_d8[n]   = layer5_d16[n+8];
				layer5_d8[n+8] = layer5_d16[n];
			end
		end
	end
end

// layer5_d8_reg (pipeline register after level 12)
always @(posedge clk, negedge rst_n) begin
	if(~rst_n) begin
		for(i = 0; i < W; i = i + 1)
			layer5_d8_reg[i] <= 0;
	end else begin
		for(i = 0; i < W; i = i + 1)
			layer5_d8_reg[i] <= layer5_d8[i];
	end
end

// layer5_d4 (level 13)
always @(*) begin
	for(o = 0; o < W; o = o + 1)
		layer5_d4[o] = layer5_d8_reg[o];
	for(o = 0; o + 4 < W; o = o + 1) begin
		if(o % 8 >= 4 && o % 32 < 28) begin		// (4,8) (5,9) (6,10) ... (23,27)
			if(layer5_d8_reg[o] > layer5_d8_reg[o+4]) begin
				layer5_d4[o]   = layer5_d8_reg[o+4];
				layer5_d4[o+4] = layer5_d8_reg[o];
			end
		end
	end
end

// layer5_d2 (level 14)
always @(*) begin
	for(q = 0; q < W; q = q + 1)
		layer5_d2[q] = layer5_d4[q];
	for(q = 0; q + 2 < W; q = q + 1) begin
		if(q % 4 >= 2 && q % 32 < 30) begin		// (2,4) (3,5) (6,8) ... (27,29)
			if(layer5_d4[q] > layer5_d4[q+2]) begin
				layer5_d2[q]   = layer5_d4[q+2];
				layer5_d2[q+2] = layer5_d4[q];
			end
		end
	end
end

// layer5 (level 15)
always @(*) begin
	for(r = 0; r < W; r = r + 1)
		layer5[r] = layer5_d2[r];
	for(r = 0; r + 1 < W; r = r + 1) begin
		if(r % 2 == 1 && r % 32 < 31) begin		// (1,2) (3,4) (5,6) ... (29,30)
			if(layer5_d2[r] > layer5_d2[r+1]) begin
				layer5[r]   = layer5_d2[r+1];
				layer5[r+1] = layer5_d2[r];
			end
		end
	end
end

// layer5_reg (pipeline register after level 15)
always @(posedge clk, negedge rst_n) begin
	if(~rst_n) begin
		for(i = 0; i < W; i = i + 1)
			layer5_reg[i] <= 0;
	end else begin
		for(i = 0; i < W; i = i + 1)
			layer5_reg[i] <= layer5[i];
	end
end

//--------------- layer 6 : sorted blocks of 32 -> sorted blocks of 64 ---------------

// layer6_d32 (level 16)
always @(*) begin
	for(s = 0; s < W; s = s + 1)
		layer6_d32[s] = layer5_reg[s];
	for(s = 0; s + 32 < W; s = s + 1) begin
		if(s % 64 < 32) begin		// (0,32) (1,33) (2,34) ... (31,63)
			if(layer5_reg[s] > layer5_reg[s+32]) begin
				layer6_d32[s]    = layer5_reg[s+32];
				layer6_d32[s+32] = layer5_reg[s];
			end
		end
	end
end

// layer6_d16 (level 17)
always @(*) begin
	for(t = 0; t < W; t = t + 1)
		layer6_d16[t] = layer6_d32[t];
	for(t = 0; t + 16 < W; t = t + 1) begin
		if(t % 32 >= 16 && t % 64 < 48) begin		// (16,32) (17,33) (18,34) ... (31,47)
			if(layer6_d32[t] > layer6_d32[t+16]) begin
				layer6_d16[t]    = layer6_d32[t+16];
				layer6_d16[t+16] = layer6_d32[t];
			end
		end
	end
end

// layer6_d8 (level 18)
always @(*) begin
	for(u = 0; u < W; u = u + 1)
		layer6_d8[u] = layer6_d16[u];
	for(u = 0; u + 8 < W; u = u + 1) begin
		if(u % 16 >= 8 && u % 64 < 56) begin		// (8,16) (9,17) (10,18) ... (47,55)
			if(layer6_d16[u] > layer6_d16[u+8]) begin
				layer6_d8[u]   = layer6_d16[u+8];
				layer6_d8[u+8] = layer6_d16[u];
			end
		end
	end
end

// layer6_d8_reg (pipeline register after level 18)
always @(posedge clk, negedge rst_n) begin
	if(~rst_n) begin
		for(i = 0; i < W; i = i + 1)
			layer6_d8_reg[i] <= 0;
	end else begin
		for(i = 0; i < W; i = i + 1)
			layer6_d8_reg[i] <= layer6_d8[i];
	end
end

// layer6_d4 (level 19)
always @(*) begin
	for(v = 0; v < W; v = v + 1)
		layer6_d4[v] = layer6_d8_reg[v];
	for(v = 0; v + 4 < W; v = v + 1) begin
		if(v % 8 >= 4 && v % 64 < 60) begin		// (4,8) (5,9) (6,10) ... (55,59)
			if(layer6_d8_reg[v] > layer6_d8_reg[v+4]) begin
				layer6_d4[v]   = layer6_d8_reg[v+4];
				layer6_d4[v+4] = layer6_d8_reg[v];
			end
		end
	end
end

// layer6_d2 (level 20)
always @(*) begin
	for(x = 0; x < W; x = x + 1)
		layer6_d2[x] = layer6_d4[x];
	for(x = 0; x + 2 < W; x = x + 1) begin
		if(x % 4 >= 2 && x % 64 < 62) begin		// (2,4) (3,5) (6,8) ... (59,61)
			if(layer6_d4[x] > layer6_d4[x+2]) begin
				layer6_d2[x]   = layer6_d4[x+2];
				layer6_d2[x+2] = layer6_d4[x];
			end
		end
	end
end

// layer6 (level 21)
always @(*) begin
	for(y = 0; y < W; y = y + 1)
		layer6[y] = layer6_d2[y];
	for(y = 0; y + 1 < W; y = y + 1) begin
		if(y % 2 == 1 && y % 64 < 63) begin		// (1,2) (3,4) (5,6) ... (61,62)
			if(layer6_d2[y] > layer6_d2[y+1]) begin
				layer6[y]   = layer6_d2[y+1];
				layer6[y+1] = layer6_d2[y];
			end
		end
	end
end

`endif
// median
`ifdef W63
assign median = layer6[(W-1)/2];
`else
assign median = layer4[(W-1)/2];
`endif

// vld_pipe (vld_pipe[k] follows pipeline register k+1)
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		vld_pipe <= 0;
	else
		vld_pipe <= vld_pipe_comb;
end
assign vld_pipe_comb = {vld_pipe[NPIPE-2:0], vld_in};

// out_valid
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		out_valid <= 0;
	else
		out_valid <= out_valid_comb;
end
assign out_valid_comb = vld_pipe[NPIPE-1];

// out_data
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		out_data <= 0;
	else
		out_data <= out_data_comb;
end
assign out_data_comb = out_valid_comb ? median : 0;

endmodule


//=====================================================================
//   Circuit OET : shift-register window + systolic odd/even transposition sorter
//=====================================================================
module MEDIAN_OET(
	// Input
	rst_n,
	clk,
	in_valid,
	in_data,
	// Output
	out_valid,
	out_data
);

//---------------------------------------------------------------------
//   PORT
//---------------------------------------------------------------------
input				rst_n;
input				clk;
input				in_valid;
input signed		[11:0]	in_data;

output reg			out_valid;
output reg signed	[11:0]	out_data;

//---------------------------------------------------------------------
//   PARAMETER
//---------------------------------------------------------------------
`ifdef W63
localparam W = 63;
`else
localparam W = 15;
`endif

integer i, j, a, b, c, d;

//---------------------------------------------------------------------
//   DECLARATION
//---------------------------------------------------------------------
// input
reg signed [11:0] in_data_reg;
reg in_valid_reg, in_valid_reg_reg;

// window
reg signed [11:0] window [0:W-1];
reg signed [11:0] window_comb [0:W-1];
reg [$clog2(W+1)-1:0] counter, counter_comb;
wire vld_in;

// systolic array
reg signed [11:0] stage_in   [0:W-1][0:W-1];
reg signed [11:0] stage_comb [0:W-1][0:W-1];
reg signed [11:0] stage      [0:W-2][0:W-1];
wire signed [11:0] median;

// valid pipeline
reg [W-2:0] vld_pipe;
wire [W-2:0] vld_pipe_comb;

// output
wire out_valid_comb;
wire signed [11:0] out_data_comb;

//---------------------------------------------------------------------
//   DESIGN
//---------------------------------------------------------------------
// in_data_reg
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		in_data_reg <= 0;
	else
		in_data_reg <= in_data;
end

// in_valid_reg
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		in_valid_reg <= 0;
	else
		in_valid_reg <= in_valid;
end

// in_valid_reg_reg
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		in_valid_reg_reg <= 0;
	else
		in_valid_reg_reg <= in_valid_reg;
end

// window_FIFO
always @(posedge clk, negedge rst_n) begin
	if(~rst_n) begin
		for(i = 0; i < W; i = i + 1)
			window[i] <= 0;
	end else begin
		for(i = 0; i < W; i = i + 1)
			window[i] <= window_comb[i];
	end
end
always @(*) begin
	for(j = 0; j < W; j = j + 1) begin
		if(!in_valid_reg) begin
			window_comb[j] = window[j];
		end else begin
			if(j == 0)
				window_comb[j] = in_data_reg;
			else
				window_comb[j] = window[j-1];
		end
	end
end

// counter
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		counter <= 0;
	else
		counter <= counter_comb;
end
always @(*) begin
	if(in_valid_reg && counter != W)
		counter_comb = counter + 1;
	else
		counter_comb = counter;
end

// vld_in
assign vld_in = in_valid_reg_reg && (counter == W);

// stage_in
always @(*) begin
	for(a = 0; a < W; a = a + 1) begin
		for(b = 0; b < W; b = b + 1) begin
			if(a == 0)
				stage_in[a][b] = window[b];
			else
				stage_in[a][b] = stage[a-1][b];
		end
	end
end

// stage
always @(posedge clk, negedge rst_n) begin
	if(~rst_n) begin
		for(i = 0; i < W-1; i = i + 1)
			for(j = 0; j < W; j = j + 1)
				stage[i][j] <= 0;
	end else begin
		for(i = 0; i < W-1; i = i + 1)
			for(j = 0; j < W; j = j + 1)
				stage[i][j] <= stage_comb[i][j];
	end
end
always @(*) begin
	for(c = 0; c < W; c = c + 1) begin
		for(d = 0; d < W; d = d + 1)
			stage_comb[c][d] = stage_in[c][d];
		if(c % 2 == 0) begin			// even stage: compare (0,1) (2,3) ... (W-3,W-2)
			for(d = 0; d < W-1; d = d + 2) begin
				if(stage_in[c][d] > stage_in[c][d+1]) begin
					stage_comb[c][d]   = stage_in[c][d+1];
					stage_comb[c][d+1] = stage_in[c][d];
				end
			end
		end else begin				// odd stage: compare (1,2) (3,4) ... (W-2,W-1)
			for(d = 1; d < W-1; d = d + 2) begin
				if(stage_in[c][d] > stage_in[c][d+1]) begin
					stage_comb[c][d]   = stage_in[c][d+1];
					stage_comb[c][d+1] = stage_in[c][d];
				end
			end
		end
	end
end

assign median = stage_comb[W-1][(W-1)/2];

// vld_pipe
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		vld_pipe <= 0;
	else
		vld_pipe <= vld_pipe_comb;
end
assign vld_pipe_comb = {vld_pipe[W-3:0], vld_in};

// out_valid
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		out_valid <= 0;
	else
		out_valid <= out_valid_comb;
end
assign out_valid_comb = vld_pipe[W-2];

// out_data
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		out_data <= 0;
	else
		out_data <= out_data_comb;
end
assign out_data_comb = out_valid_comb ? median : 0;

endmodule


//=====================================================================
//   Circuit INSERT : insert and evict (sorted cell chain, cell 0 holds the largest value)
//   age per cell, the evicted cell is found by a serial OR chain ([3] Fig. 1)
//=====================================================================
module MEDIAN_INSERT(
	// Input
	rst_n,
	clk,
	in_valid,
	in_data,
	// Output
	out_valid,
	out_data
);

//---------------------------------------------------------------------
//   PORT
//---------------------------------------------------------------------
input				rst_n;
input				clk;
input				in_valid;
input signed		[11:0]	in_data;

output reg			out_valid;
output reg signed	[11:0]	out_data;

//---------------------------------------------------------------------
//   PARAMETER
//---------------------------------------------------------------------
`ifdef W63
localparam W = 63;
`else
localparam W = 15;
`endif

integer i, a, b, c, d;

//---------------------------------------------------------------------
//   DECLARATION
//---------------------------------------------------------------------
// input
reg signed [11:0] in_data_reg;
reg in_valid_reg, in_valid_reg_reg;

// window
reg [$clog2(W+1)-1:0] counter, counter_comb;
wire vld_in;

// cell chain
reg signed [11:0] cell_val [0:W-1];
reg signed [11:0] cell_val_comb [0:W-1];
reg [$clog2(W)-1:0] cell_age [0:W-1];
reg [$clog2(W)-1:0] cell_age_comb [0:W-1];

reg less [0:W-1];	// in_data_reg < cell_val[j]
reg hole [0:W-1];	// evicted cell is at or before cell j
wire signed [11:0] median;

// output
wire out_valid_comb;
wire signed [11:0] out_data_comb;

//---------------------------------------------------------------------
//   DESIGN
//---------------------------------------------------------------------
// in_data_reg
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		in_data_reg <= 0;
	else
		in_data_reg <= in_data;
end

// in_valid_reg
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		in_valid_reg <= 0;
	else
		in_valid_reg <= in_valid;
end

// in_valid_reg_reg
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		in_valid_reg_reg <= 0;
	else
		in_valid_reg_reg <= in_valid_reg;
end

// counter
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		counter <= 0;
	else
		counter <= counter_comb;
end
always @(*) begin
	if(in_valid_reg && counter != W)
		counter_comb = counter + 1;
	else
		counter_comb = counter;
end

// vld_in
assign vld_in = in_valid_reg_reg && (counter == W);

// less
always @(*) begin
	for(a = 0; a < W; a = a + 1)
		less[a] = (in_data_reg < cell_val[a]);
end

// hole
always @(*) begin
	for(b = 0; b < W; b = b + 1) begin
		if(b == 0)
			hole[b] = (cell_age[b] == W-1);
		else
			hole[b] = hole[b-1] | (cell_age[b] == W-1);	// serial OR chain
	end
end

// cell_val
always @(posedge clk, negedge rst_n) begin
	if(~rst_n) begin
		for(i = 0; i < W; i = i + 1)
			cell_val[i] <= 0;
	end else begin
		for(i = 0; i < W; i = i + 1)
			cell_val[i] <= cell_val_comb[i];
	end
end
always @(*) begin
	for(c = 0; c < W; c = c + 1) begin
		if(!in_valid_reg) begin
			cell_val_comb[c] = cell_val[c];
		end else begin
			if(c < W-1 && hole[c] && less[c+1])				// NEXT
				cell_val_comb[c] = cell_val[c+1];
			else if(c > 0 && !hole[c-1] && !less[c-1])			// PREV
				cell_val_comb[c] = cell_val[c-1];
			else if(cell_age[c] != W-1 && hole[c] != less[c])		// KEEP
				cell_val_comb[c] = cell_val[c];
			else								// NEW
				cell_val_comb[c] = in_data_reg;
		end
	end
end

// cell_age
always @(posedge clk, negedge rst_n) begin
	if(~rst_n) begin
		for(i = 0; i < W; i = i + 1)
			cell_age[i] <= i;
	end else begin
		for(i = 0; i < W; i = i + 1)
			cell_age[i] <= cell_age_comb[i];
	end
end
always @(*) begin
	for(d = 0; d < W; d = d + 1) begin
		if(!in_valid_reg) begin
			cell_age_comb[d] = cell_age[d];
		end else begin
			if(d < W-1 && hole[d] && less[d+1])			// NEXT
				cell_age_comb[d] = cell_age[d+1] + 1;
			else if(d > 0 && !hole[d-1] && !less[d-1])		// PREV
				cell_age_comb[d] = cell_age[d-1] + 1;
			else if(cell_age[d] != W-1 && hole[d] != less[d])	// KEEP
				cell_age_comb[d] = cell_age[d] + 1;
			else							// NEW
				cell_age_comb[d] = 0;
		end
	end
end

// median
assign median = cell_val[(W-1)/2];

// out_valid
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		out_valid <= 0;
	else
		out_valid <= out_valid_comb;
end
assign out_valid_comb = vld_in;

// out_data
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		out_data <= 0;
	else
		out_data <= out_data_comb;
end
assign out_data_comb = out_valid_comb ? median : 0;

endmodule
//=====================================================================
//   Circuit INSERT_OPT : insert and evict (sorted cell chain, cell 0 holds the largest value)
//   arrival-order FIFO, every cell compares with the oldest sample in parallel ([3] Fig. 2)
//=====================================================================
module MEDIAN_INSERT_OPT(
	// Input
	rst_n,
	clk,
	in_valid,
	in_data,
	// Output
	out_valid,
	out_data
);

//---------------------------------------------------------------------
//   PORT
//---------------------------------------------------------------------
input				rst_n;
input				clk;
input				in_valid;
input signed		[11:0]	in_data;

output reg			out_valid;
output reg signed	[11:0]	out_data;

//---------------------------------------------------------------------
//   PARAMETER
//---------------------------------------------------------------------
`ifdef W63
localparam W = 63;
`else
localparam W = 15;
`endif

integer i, j, a, b, c;

//---------------------------------------------------------------------
//   DECLARATION
//---------------------------------------------------------------------
// input
reg signed [11:0] in_data_reg;
reg in_valid_reg, in_valid_reg_reg;

// window
reg signed [11:0] window [0:W-1];
reg signed [11:0] window_comb [0:W-1];
reg [$clog2(W+1)-1:0] counter, counter_comb;
wire vld_in;

// cell chain
reg signed [11:0] cell_val [0:W-1];
reg signed [11:0] cell_val_comb [0:W-1];

reg less [0:W-1];	// in_data_reg < cell_val[j]
reg hole [0:W-1];	// evicted cell is at or before cell j
wire signed [11:0] median;

// output
wire out_valid_comb;
wire signed [11:0] out_data_comb;

//---------------------------------------------------------------------
//   DESIGN
//---------------------------------------------------------------------
// in_data_reg
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		in_data_reg <= 0;
	else
		in_data_reg <= in_data;
end

// in_valid_reg
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		in_valid_reg <= 0;
	else
		in_valid_reg <= in_valid;
end

// in_valid_reg_reg
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		in_valid_reg_reg <= 0;
	else
		in_valid_reg_reg <= in_valid_reg;
end

// window_FIFO
always @(posedge clk, negedge rst_n) begin
	if(~rst_n) begin
		for(i = 0; i < W; i = i + 1)
			window[i] <= 0;
	end else begin
		for(i = 0; i < W; i = i + 1)
			window[i] <= window_comb[i];
	end
end
always @(*) begin
	for(j = 0; j < W; j = j + 1) begin
		if(!in_valid_reg) begin
			window_comb[j] = window[j];
		end else begin
			if(j == 0)
				window_comb[j] = in_data_reg;
			else
				window_comb[j] = window[j-1];
		end
	end
end

// counter
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		counter <= 0;
	else
		counter <= counter_comb;
end
always @(*) begin
	if(in_valid_reg && counter != W)
		counter_comb = counter + 1;
	else
		counter_comb = counter;
end

// vld_in
assign vld_in = in_valid_reg_reg && (counter == W);

// less
always @(*) begin
	for(a = 0; a < W; a = a + 1)
		less[a] = (in_data_reg < cell_val[a]);
end

// hole
always @(*) begin
	for(b = 0; b < W; b = b + 1)
		hole[b] = !(window[W-1] < cell_val[b]);		// cell_val[b] <= oldest sample, all cells in parallel
end

// cell_val
always @(posedge clk, negedge rst_n) begin
	if(~rst_n) begin
		for(i = 0; i < W; i = i + 1)
			cell_val[i] <= 0;
	end else begin
		for(i = 0; i < W; i = i + 1)
			cell_val[i] <= cell_val_comb[i];
	end
end
always @(*) begin
	for(c = 0; c < W; c = c + 1) begin
		if(!in_valid_reg) begin
			cell_val_comb[c] = cell_val[c];
		end else begin
			if(c < W-1 && hole[c] && less[c+1])				// NEXT
				cell_val_comb[c] = cell_val[c+1];
			else if(c > 0 && !hole[c-1] && !less[c-1])			// PREV
				cell_val_comb[c] = cell_val[c-1];
			else if(!(hole[c] && (c == 0 || !hole[c-1])) && hole[c] != less[c])	// KEEP (cell c is not evicted)
				cell_val_comb[c] = cell_val[c];
			else								// NEW
				cell_val_comb[c] = in_data_reg;
		end
	end
end

// median
assign median = cell_val[(W-1)/2];

// out_valid
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		out_valid <= 0;
	else
		out_valid <= out_valid_comb;
end
assign out_valid_comb = vld_in;

// out_data
always @(posedge clk, negedge rst_n) begin
	if(~rst_n)
		out_data <= 0;
	else
		out_data <= out_data_comb;
end
assign out_data_comb = out_valid_comb ? median : 0;

endmodule
