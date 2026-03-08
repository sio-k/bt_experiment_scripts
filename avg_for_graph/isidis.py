#!/usr/bin/env python3

import numpy as np
import matplotlib.pyplot as plt
import matplotlib.colors as mcolors
import sys

fig, ax = plt.subplots(figsize = [6.4, 4.8 * 2])

multipliers = ["1%", "0.1%", "0.01%", "0.001%"]
colors = {
    'lz4': mcolors.CSS4_COLORS['dimgray'],
    'xz': mcolors.CSS4_COLORS['lightcoral'],
    'Run-Length Encoding': mcolors.CSS4_COLORS['firebrick'],
    'Bit-Packed Quantization': mcolors.CSS4_COLORS['darkorange'],
    'Mix-Piece': mcolors.CSS4_COLORS['goldenrod'],
    'Nonlinear Approximation': mcolors.CSS4_COLORS['olive'],
    "Poor Man's Compression (Mean)": mcolors.CSS4_COLORS['limegreen'],
    "Poor Man's Compression (Midrange)": mcolors.CSS4_COLORS['turquoise'],
    'Serf-Qt': mcolors.CSS4_COLORS['deepskyblue'],
    'Sim-Piece': mcolors.CSS4_COLORS['slateblue'],
    'Slide-Filter': mcolors.CSS4_COLORS['darkorchid'],
    'Swing-Filter': mcolors.CSS4_COLORS['violet'],
    'Swing-Filter (Disconnected)': mcolors.CSS4_COLORS['hotpink'],
}

markers = {
    'lz4': "o",
    'xz': "s",
    'Run-Length Encoding': "^",
    'Bit-Packed Quantization': "v",
    'Mix-Piece': ">",
    'Nonlinear Approximation': "<",
    "Poor Man's Compression (Mean)": "P",
    "Poor Man's Compression (Midrange)": "*",
    'Serf-Qt': "X",
    'Sim-Piece': "H",
    'Slide-Filter': "D",
    'Swing-Filter': "d",
    'Swing-Filter (Disconnected)': "p",
}

methods = [ 'lz4', 'xz', 'Run-Length Encoding', 'Bit-Packed Quantization', 'Mix-Piece', 'Nonlinear Approximation', "Poor Man's Compression (Mean)", "Poor Man's Compression (Midrange)", 'Serf-Qt', 'Sim-Piece', 'Slide-Filter', 'Swing-Filter', 'Swing-Filter (Disconnected)' ]

# Average Mem Decompress
filename = "avg_mem_d_isidis.pdf"
xlabel = "Average Memory Overhead Decompress (KiB)"
xs = {
    "lz4": dict(),
    "xz": dict(),
    "Bit-Packed Quantization": dict(),
    "Mix-Piece": dict(),
    "Nonlinear Approximation": dict(),
    "Poor Man's Compression (Mean)": dict(),
    "Poor Man's Compression (Midrange)": dict(),
    "Run-Length Encoding": dict(),
    "Serf-Qt": dict(),
    "Sim-Piece": dict(),
    "Slide-Filter": dict(),
    "Swing-Filter": dict(),
    "Swing-Filter (Disconnected)": dict(),
}
xs["lz4"]["Lossless"] = 6810.833333333333
xs["xz"]["Lossless"] = 10049
xs["Bit-Packed Quantization"]["1%"] = 1609.2083333333333
xs["Bit-Packed Quantization"]["0.1%"] = 1608.5416666666667
xs["Bit-Packed Quantization"]["0.01%"] = 1608.2916666666667
xs["Bit-Packed Quantization"]["0.001%"] = 1607.3333333333333
xs["Poor Man's Compression (Mean)"]["1%"] = 1610.25
xs["Poor Man's Compression (Mean)"]["0.1%"] = 1609.2083333333333
xs["Poor Man's Compression (Mean)"]["0.01%"] = 1608.4166666666667
xs["Poor Man's Compression (Mean)"]["0.001%"] = 1606.0416666666667
xs["Poor Man's Compression (Midrange)"]["1%"] = 1608.75
xs["Poor Man's Compression (Midrange)"]["0.1%"] = 1608.4583333333333
xs["Poor Man's Compression (Midrange)"]["0.01%"] = 1607.9583333333333
xs["Poor Man's Compression (Midrange)"]["0.001%"] = 1606.375
xs["Run-Length Encoding"]["1%"] = 1604.125
xs["Run-Length Encoding"]["0.1%"] = 1585.2916666666667
xs["Run-Length Encoding"]["0.01%"] = 1573.4583333333333
xs["Serf-Qt"]["1%"] = 27126.75
xs["Serf-Qt"]["0.1%"] = 27127.416666666668
xs["Serf-Qt"]["0.01%"] = 27127.041666666668
xs["Serf-Qt"]["0.001%"] = 27127.583333333332
xs["Sim-Piece"]["1%"] = 4905.7222222222226
xs["Sim-Piece"]["0.1%"] = 3093.5555555555557
xs["Sim-Piece"]["0.01%"] = 4122.3999999999996
xs["Sim-Piece"]["0.001%"] = 2082.6666666666665
xs["Slide-Filter"]["1%"] = 1609.0416666666667
xs["Slide-Filter"]["0.1%"] = 1608.8333333333333
xs["Slide-Filter"]["0.01%"] = 1607.9583333333333
xs["Slide-Filter"]["0.001%"] = 1607.625
xs["Swing-Filter"]["1%"] = 1608.9583333333333
xs["Swing-Filter"]["0.1%"] = 1607.6666666666667
xs["Swing-Filter"]["0.01%"] = 1608.6666666666667
xs["Swing-Filter"]["0.001%"] = 1606.0416666666667
xs["Swing-Filter (Disconnected)"]["1%"] = 1609.125
xs["Swing-Filter (Disconnected)"]["0.1%"] = 1608.375
xs["Swing-Filter (Disconnected)"]["0.01%"] = 1607.9583333333333
xs["Swing-Filter (Disconnected)"]["0.001%"] = 1606.7083333333333


yspacing = 30
line_y = 0
yticks = []
yticks_count = []
for method, values in xs.items():
    for error_bound, v in values.items():
        yticks_count.append(line_y)
        if method == "Run-Length Encoding":
            yticks.append("Run-Length Encoding")
        else:
            yticks.append("{} {}".format(method, error_bound))
        ax.scatter(y = line_y, x = v, marker = markers[method], color = colors[method], s = 50, alpha = 1)
        line_y += yspacing
        if method == "Run-Length Encoding":
            break

ax.set_xlabel(xlabel)
ax.set_yticks(yticks_count, yticks)
#ax.legend(methods)
ax.grid(True)
plt.xscale("log")
plt.ylim(-yspacing, line_y)
plt.savefig(filename, bbox_inches = "tight")
exit()
