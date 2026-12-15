#!/usr/bin/env python3
"""
Generate test patterns and golden outputs for the streaming median filter.

Usage:
    python3 gen_pattern.py [W]          e.g.  python3 gen_pattern.py 63

Output files (one integer per line, read by PATTERN.sv):
    input_W<W>.txt   NUM_PATTERN
                     then, for each pattern:  N,      x[0], x[1], ..., x[N-1]
    output_W<W>.txt  W
                     then, for each pattern:  N-W+1,  y[W-1], y[W], ..., y[N-1]

    x[n] : 12-bit signed input sample
    y[n] : median of the window { x[n-W+1], ..., x[n] }

Only the Python standard library is used.
"""

import math
import random
import sys

N = 4096                    # samples per signal pattern
NUM_RANDOM = 996            # short random patterns, 4 signal + 996 random = 1000 patterns
SEED = 6236                 # fixed seed: every run produces the same files
X_MIN, X_MAX = -2048, 2047  # 12-bit signed range
IMPULSE_RATE = 0.05         # fraction of samples replaced by impulses
NOISE_SIGMA = 300           # Gaussian noise standard deviation, in LSB


# ---------------------------------------------------------------------
#   Clean signals
# ---------------------------------------------------------------------
def multi_sine(n):
    """Three sine terms: (A, f, phase) = (900, 0.002, 0), (600, 0.005, 1), (400, 0.008, 2)."""
    return (900 * math.sin(2 * math.pi * 0.002 * n)
            + 600 * math.sin(2 * math.pi * 0.005 * n + 1)
            + 400 * math.sin(2 * math.pi * 0.008 * n + 2))


def chirp(n):
    """A = 1800, frequency swept linearly from 0.0005 to 0.02 cycles/sample over the record."""
    f0, f1 = 0.0005, 0.02
    phase = 2 * math.pi * (f0 * n + (f1 - f0) * n * n / (2 * (N - 1)))
    return 1800 * math.sin(phase)


# ---------------------------------------------------------------------
#   Helpers
# ---------------------------------------------------------------------
def quantize_12bit(values):
    """Round to the nearest integer (halves away from zero, like MATLAB round) and clip to 12 bits."""
    result = []
    for v in values:
        r = int(math.copysign(math.floor(abs(v) + 0.5), v))
        result.append(min(max(r, X_MIN), X_MAX))
    return result


def add_impulses(x, rate, rng):
    """Replace a random `rate` of the samples with a full-scale value, +2047 or -2048 with equal chance."""
    x = list(x)
    count = round(rate * len(x))
    for i in rng.sample(range(len(x)), count):
        x[i] = X_MAX if rng.random() < 0.5 else X_MIN
    return x


def random_pattern(kind, length, rng):
    """Short random input of one of seven kinds, for corner cases the signals do not reach."""
    if kind == 0:
        return [rng.randint(X_MIN, X_MAX) for _ in range(length)]
    if kind == 1:
        return [rng.randint(-4, 4) for _ in range(length)]
    if kind == 2:
        return [rng.choice((X_MIN, X_MAX)) for _ in range(length)]
    if kind == 3:
        return sorted(rng.randint(X_MIN, X_MAX) for _ in range(length))
    if kind == 4:
        return sorted((rng.randint(X_MIN, X_MAX) for _ in range(length)), reverse=True)
    if kind == 5:
        return [rng.randint(X_MIN, X_MAX)] * length
    walk, value = [], rng.randint(X_MIN, X_MAX)
    for _ in range(length):
        value = min(max(value + rng.randint(-64, 64), X_MIN), X_MAX)
        walk.append(value)
    return walk


RANDOM_KINDS = ["uniform", "narrow range [-4, 4]", "only -2048 / +2047",
                "ascending", "descending", "constant", "random walk"]


def golden_median(x, W):
    """Reference output: sort every full window and take the middle value."""
    mid = (W - 1) // 2
    return [sorted(x[k - W + 1:k + 1])[mid] for k in range(W - 1, len(x))]


def write_column(f, values):
    f.write("".join(f"{v}\n" for v in values))


# ---------------------------------------------------------------------
#   Main
# ---------------------------------------------------------------------
def main():
    W = int(sys.argv[1]) if len(sys.argv) > 1 else 15
    if W % 2 == 0 or W < 3 or W > N:
        sys.exit(f"W must be odd and between 3 and {N}, got {W}")

    rng = random.Random(SEED)
    multi = [multi_sine(n) for n in range(N)]
    swept = [chirp(n) for n in range(N)]

    patterns = [
        ("multi-sine + 5% impulses",
         add_impulses(quantize_12bit(multi), IMPULSE_RATE, rng)),
        ("multi-sine + Gaussian noise (sigma = 300 LSB)",
         quantize_12bit([m + rng.gauss(0, NOISE_SIGMA) for m in multi])),
        ("chirp + 5% impulses",
         add_impulses(quantize_12bit(swept), IMPULSE_RATE, rng)),
        ("multi-sine quantized to 8 levels (window full of duplicates)",
         quantize_12bit([512 * math.floor(m / 512) + 256 for m in multi])),
    ]
    for i in range(NUM_RANDOM):
        kind = i % len(RANDOM_KINDS)
        patterns.append((f"random {RANDOM_KINDS[kind]}",
                         random_pattern(kind, rng.randint(W, 8 * W), rng)))

    input_name, output_name = f"input_W{W}.txt", f"output_W{W}.txt"
    with open(input_name, "w") as fin, open(output_name, "w") as fout:
        write_column(fin, [len(patterns)])
        write_column(fout, [W])
        for name, x in patterns:
            y = golden_median(x, W)
            write_column(fin, [len(x)] + x)
            write_column(fout, [len(y)] + y)
            if not name.startswith("random"):
                print(f"  {name}: {len(x)} samples -> {len(y)} outputs")

    print(f"  {NUM_RANDOM} random patterns, {W} to {8 * W} samples each")
    print(f"W = {W}, {len(patterns)} patterns -> {input_name}, {output_name}")


if __name__ == "__main__":
    main()
