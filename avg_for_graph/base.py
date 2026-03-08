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

# CONTENTS GO HERE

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
