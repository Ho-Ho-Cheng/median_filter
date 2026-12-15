# 1-D Streaming Median Filter

比較三種中位數濾波器架構，視窗 W = 15、63，資料為 12-bit 有號數

## Hardware (5 variants)

5 個 module 都寫在 `./01_RTL/MEDIAN.sv`，同一個 module 用 `` `ifdef W63 `` 切換 W = 15 / 63。

| module | 架構 | 說明 | 用到的上課技巧 |
|---|---|---|---|
| `MEDIAN_SORT` | A1 Batcher 排序網路 | 所有 CAS 層在同一個 cycle 內完成 | 對照組 |
| `MEDIAN_SORT_PIPE` | A1 Batcher 排序網路 | 每級最多 4 層 CAS：W15 切成 4\|3\|3，W63 切成 4\|4\|4\|3\|3\|3 | pipelining / retiming |
| `MEDIAN_OET` | A2 systolic 奇偶交換排序 | 每個 odd/even stage 後面都有暫存器 | systolic array |
| `MEDIAN_INSERT` | A3 插入／淘汰 | 每個 cell 記 age，用串聯 OR 鏈找出要淘汰的 cell | iteration bound |
| `MEDIAN_INSERT_OPT` | A3 插入／淘汰 OPT | 用 FIFO 記進入順序，每個 cell 直接和最舊的樣本比較 | 縮短 critical path |

每個 module 都會先把 `in_data` 存進暫存器，`out_data` 也是暫存器輸出。

## Folder Structure

```
median_filter/
├── README.md               本檔案
├── 00_TESTBED/             測試平台與測資
│   ├── 00_run_python       產生測資：./00_run_python [W]
│   ├── gen_pattern.py      測資產生器（1000 筆 pattern）
│   ├── input_W*.txt        輸入
│   ├── output_W*.txt       正確答案
│   ├── PATTERN.sv          送資料、比對答案、量 latency
│   └── TESTBED.sv          依 define 接上 5 種 module 之一
├── 01_RTL/                 RTL 設計與 RTL 模擬
│   ├── MEDIAN.sv           ★ 5 種硬體都在這裡
│   ├── 01_run_vcs          ./01_run_vcs [SORT|SORT_PIPE|OET|INSERT|INSERT_OPT] [W]（加 DUMP 存波形）
│   ├── 04_verdi            用 Verdi 開波形
│   └── 05_nWave            用 nWave 開波形
├── 02_SYN/                 Design Compiler 合成
│   ├── syn.tcl             合成 script（TSMC 0.13 µm slow corner，compile_ultra）
│   ├── 01_run_dc_shell     合成一個點：./01_run_dc_shell [CIRCUIT] [W] [CYCLE]
│   ├── 08_check            查看一個點的 timing / area 報告
│   ├── Report/             DC 的 timing、area、qor 報告（只附 10 個最佳點）
│   └── Netlist/            合成後的 netlist（.v）與 SDF（檔案太大不上傳，跑 01_run_dc_shell 產生）
├── 03_GATE/                Gate-level 模擬（netlist + SDF）
│   ├── 01_run_vcs          ./01_run_vcs [CIRCUIT] [W] [CYCLE]（要先合成出該點的 netlist）
│   ├── vcs_*.log           10 個最佳點的 gate-level 模擬紀錄
│   ├── 04_verdi            用 Verdi 開波形
│   └── 05_nWave            用 nWave 開波形
└── 04_REPORT/              ★ 實驗結果，先看這裡
    ├── result.md           各架構的設計、優化、結果表格，以及簡報要回答的問題
    └── result.csv          每一次合成一列：timing、面積、AT、latency、gate sim，best = * 是最佳點
```

每個資料夾裡的 `09_clean_up` 會清掉模擬或合成產生的暫存檔。

## Evaluation

- **AT = clock period × 面積**，越小越好。同一個架構合成在不同 clock 會得到很多組時序和面積的組合，所以用 AT 當基準，選出這個架構中時序和面積最好的一組。每種硬體從寬鬆的 clock 往下合成，取 AT 最小的點。
- clock period 只取到小數點後一位（0.1 ns 格點），合成和 gate-level 模擬用同一個 clock。DC 另外留 10 ps 的 setup 餘量（`set_clock_uncertainty -setup 0.01`），因為 SDF 的延遲會比 DC 的 STA 多幾個 ps；10 個最佳點的 gate-level 模擬全部通過，0 個 timing violation。
- Latency：從第 W 筆資料送入，到第一個 `out_valid` 之間的 cycle 數。

## Flow

從專案根目錄執行，以 `INSERT`、W = 15、clock 2.2 ns 為例（其他硬體換掉第一個參數，W = 63 換第二個參數）：

```
./00_TESTBED/00_run_python 15                 產生測資（已附在 00_TESTBED，可略過）
./01_RTL/01_run_vcs INSERT 15                 RTL 模擬，印出 PASS 與 latency
./02_SYN/01_run_dc_shell INSERT 15 2.2        合成，印出 timing、面積、AT
./02_SYN/08_check INSERT 15 2.2               檢查 latch、width mismatch、error、timing
./03_GATE/01_run_vcs INSERT 15 2.2            gate-level 模擬（用上一步的 netlist 和 SDF）
```

10 個硬體的最佳 clock 列在 `02_SYN/01_run_dc_shell`、`03_GATE/01_run_vcs` 的開頭，也可以看 `04_REPORT/result.md` 的總表。要看波形時，`01_run_vcs` 最後加 `DUMP`，再用同一個資料夾的 `04_verdi` 或 `05_nWave` 開。
