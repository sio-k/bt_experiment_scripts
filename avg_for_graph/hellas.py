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

# Average Compression Ratio
filename = "avg_cr_hellas.pdf"
xlabel = "Average Compression Ratio"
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
xs["lz4"]["Lossless"] = 2.8059524158726474
xs["xz"]["Lossless"] = 6.4397634541867737
xs["Bit-Packed Quantization"]["1%"] = 4.5333097775747779
xs["Bit-Packed Quantization"]["0.1%"] = 4.1336456492634559
xs["Bit-Packed Quantization"]["0.01%"] = 3.354034700095505
xs["Bit-Packed Quantization"]["0.001%"] = 3.076405499508747
xs["Mix-Piece"]["1%"] = 14461.195394694461
xs["Mix-Piece"]["0.1%"] = 10753.596266988365
xs["Mix-Piece"]["0.01%"] = 3265.6071178301922
xs["Mix-Piece"]["0.001%"] = 222.1328258189429
xs["Poor Man's Compression (Mean)"]["1%"] = 14530.166392799583
xs["Poor Man's Compression (Mean)"]["0.1%"] = 198.2618693877088
xs["Poor Man's Compression (Mean)"]["0.01%"] = 42.50694697655472
xs["Poor Man's Compression (Mean)"]["0.001%"] = 2.8279080754421595
xs["Poor Man's Compression (Midrange)"]["1%"] = 14681.847612768337
xs["Poor Man's Compression (Midrange)"]["0.1%"] = 261.33013323614153
xs["Poor Man's Compression (Midrange)"]["0.01%"] = 148.55321707642372
xs["Poor Man's Compression (Midrange)"]["0.001%"] = 3.3566322433537565
xs["Run-Length Encoding"]["1%"] = 0.6720450691470989
xs["Run-Length Encoding"]["0.1%"] = 0.6720450691470989
xs["Run-Length Encoding"]["0.01%"] = 0.6720450691470989
xs["Run-Length Encoding"]["0.001%"] = 0.80774867450982768
xs["Serf-Qt"]["1%"] = 32.340000310835087
xs["Serf-Qt"]["0.1%"] = 21.26073375443119
xs["Serf-Qt"]["0.01%"] = 12.54216589298627
xs["Serf-Qt"]["0.001%"] = 8.488426464606972
xs["Sim-Piece"]["1%"] = 15702.2431948059329
xs["Sim-Piece"]["0.1%"] = 12073.010570068816
xs["Sim-Piece"]["0.01%"] = 2365.261424578388
xs["Sim-Piece"]["0.001%"] = 134.42099990215888
xs["Slide-Filter"]["1%"] = 11911.336350960404
xs["Slide-Filter"]["0.1%"] = 2248.7509248334886
xs["Slide-Filter"]["0.01%"] = 719.3612049052308
xs["Slide-Filter"]["0.001%"] = 27.009595224314793
xs["Swing-Filter"]["1%"] = 11348.427321366195
xs["Swing-Filter"]["0.1%"] = 1694.5409089646773
xs["Swing-Filter"]["0.01%"] = 229.81673218715306
xs["Swing-Filter"]["0.001%"] = 15.939034730558253
xs["Swing-Filter (Disconnected)"]["1%"] = 11849.657531060215
xs["Swing-Filter (Disconnected)"]["0.1%"] = 2180.3361216497738
xs["Swing-Filter (Disconnected)"]["0.01%"] = 530.65911231591099
xs["Swing-Filter (Disconnected)"]["0.001%"] = 21.751078698244793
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
# Average Time Compress
filename = "avg_time_c_hellas.pdf"
xlabel = "Average Time Compress (seconds)"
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
xs["lz4"]["Lossless"] = 0.21458333333333335
xs["xz"]["Lossless"] = 36.214999999999996
xs["Bit-Packed Quantization"]["1%"] = 1.1434613333333334
xs["Bit-Packed Quantization"]["0.1%"] = 1.2111172916666666
xs["Bit-Packed Quantization"]["0.01%"] = 1.3332597499999999
xs["Bit-Packed Quantization"]["0.001%"] = 1.393716875
xs["Mix-Piece"]["1%"] = 0.70846533333333339
xs["Mix-Piece"]["0.1%"] = 0.57328733333333348
xs["Mix-Piece"]["0.01%"] = 0.6774734
xs["Mix-Piece"]["0.001%"] = 0.508943
xs["Poor Man's Compression (Mean)"]["1%"] = 3.3569726250000005
xs["Poor Man's Compression (Mean)"]["0.1%"] = 3.4196047916666665
xs["Poor Man's Compression (Mean)"]["0.01%"] = 3.4478545833333336
xs["Poor Man's Compression (Mean)"]["0.001%"] = 3.4413863750000004
xs["Poor Man's Compression (Midrange)"]["1%"] = 2.1350977083333333
xs["Poor Man's Compression (Midrange)"]["0.1%"] = 2.7147197083333334
xs["Poor Man's Compression (Midrange)"]["0.01%"] = 3.2458216666666666
xs["Poor Man's Compression (Midrange)"]["0.001%"] = 3.539411166666667
xs["Run-Length Encoding"]["1%"] = 0.7300597083333332
xs["Run-Length Encoding"]["0.1%"] = 0.7316943333333333
xs["Run-Length Encoding"]["0.01%"] = 0.7310423749999999
xs["Run-Length Encoding"]["0.001%"] = 0.66431905882352948
xs["Serf-Qt"]["1%"] = 0.5807044166666665
xs["Serf-Qt"]["0.1%"] = 0.72496749999999999
xs["Serf-Qt"]["0.01%"] = 0.992370958333333
xs["Serf-Qt"]["0.001%"] = 1.3296999583333333
xs["Sim-Piece"]["1%"] = 0.6469553333333332
xs["Sim-Piece"]["0.1%"] = 0.5237463333333334
xs["Sim-Piece"]["0.01%"] = 0.5748606
xs["Sim-Piece"]["0.001%"] = 0.39859233333333338
xs["Slide-Filter"]["1%"] = 6.2424753750000006
xs["Slide-Filter"]["0.1%"] = 4.5280284583333339
xs["Slide-Filter"]["0.01%"] = 3.3449036666666667
xs["Slide-Filter"]["0.001%"] = 2.5332542916666667
xs["Swing-Filter"]["1%"] = 0.7386455
xs["Swing-Filter"]["0.1%"] = 0.8864284166666665
xs["Swing-Filter"]["0.01%"] = 1.0319306249999998
xs["Swing-Filter"]["0.001%"] = 1.1252250833333337
xs["Swing-Filter (Disconnected)"]["1%"] = 0.6800349166666666
xs["Swing-Filter (Disconnected)"]["0.1%"] = 0.74734049999999996
xs["Swing-Filter (Disconnected)"]["0.01%"] = 0.7933675416666669
xs["Swing-Filter (Disconnected)"]["0.001%"] = 0.8305205833333332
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
# Average Time Decompress
filename = "avg_time_d_hellas.pdf"
xlabel = "Average Time Decompress (seconds)"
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
xs["lz4"]["Lossless"] = 0.11916666666666666
xs["xz"]["Lossless"] = 2.1612499999999999
xs["Bit-Packed Quantization"]["1%"] = 1.1383188750000002
xs["Bit-Packed Quantization"]["0.1%"] = 1.1547633750000001
xs["Bit-Packed Quantization"]["0.01%"] = 1.1828507499999998
xs["Bit-Packed Quantization"]["0.001%"] = 1.197525125
xs["Mix-Piece"]["1%"] = 0.36861966666666673
xs["Mix-Piece"]["0.1%"] = 0.27632033333333333
xs["Mix-Piece"]["0.01%"] = 0.3665852
xs["Mix-Piece"]["0.001%"] = 0.24304333333333336
xs["Poor Man's Compression (Mean)"]["1%"] = 0.230515875
xs["Poor Man's Compression (Mean)"]["0.1%"] = 0.24713804166666667
xs["Poor Man's Compression (Mean)"]["0.01%"] = 0.2603040416666667
xs["Poor Man's Compression (Mean)"]["0.001%"] = 0.26748912500000005
xs["Poor Man's Compression (Midrange)"]["1%"] = 0.23029758333333336
xs["Poor Man's Compression (Midrange)"]["0.1%"] = 0.24617633333333333
xs["Poor Man's Compression (Midrange)"]["0.01%"] = 0.26010974999999997
xs["Poor Man's Compression (Midrange)"]["0.001%"] = 0.2675648333333333
xs["Run-Length Encoding"]["1%"] = 0.2564169166666667
xs["Run-Length Encoding"]["0.1%"] = 0.26183254166666664
xs["Run-Length Encoding"]["0.01%"] = 0.25652729166666666
xs["Run-Length Encoding"]["0.001%"] = 0.24898264705882353
xs["Serf-Qt"]["1%"] = 0.5665092916666666
xs["Serf-Qt"]["0.1%"] = 0.6866382500000001
xs["Serf-Qt"]["0.01%"] = 0.87066137499999996
xs["Serf-Qt"]["0.001%"] = 1.099590666666667
xs["Sim-Piece"]["1%"] = 0.3865573888888889
xs["Sim-Piece"]["0.1%"] = 0.28462233333333337
xs["Sim-Piece"]["0.01%"] = 0.37510340000000003
xs["Sim-Piece"]["0.001%"] = 0.24290166666666665
xs["Slide-Filter"]["1%"] = 0.22894337499999998
xs["Slide-Filter"]["0.1%"] = 0.25054966666666667
xs["Slide-Filter"]["0.01%"] = 0.27264104166666664
xs["Slide-Filter"]["0.001%"] = 0.28710920833333337
xs["Swing-Filter"]["1%"] = 0.24524916666666663
xs["Swing-Filter"]["0.1%"] = 0.28921641666666664
xs["Swing-Filter"]["0.01%"] = 0.33292645833333334
xs["Swing-Filter"]["0.001%"] = 0.3632009583333333
xs["Swing-Filter (Disconnected)"]["1%"] = 0.23087199999999999
xs["Swing-Filter (Disconnected)"]["0.1%"] = 0.25422237500000006
xs["Swing-Filter (Disconnected)"]["0.01%"] = 0.27406099999999989
xs["Swing-Filter (Disconnected)"]["0.001%"] = 0.28817541666666668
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
# Average Mem Compress
filename = "avg_mem_c_hellas.pdf"
xlabel = "Average Memory Overhead Compress (KiB)"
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
xs["lz4"]["Lossless"] = 8710
xs["xz"]["Lossless"] = 96169.333333333328
xs["Bit-Packed Quantization"]["1%"] = 26821.041666666668
xs["Bit-Packed Quantization"]["0.1%"] = 26803.375
xs["Bit-Packed Quantization"]["0.01%"] = 26799.291666666668
xs["Bit-Packed Quantization"]["0.001%"] = 26820.166666666668
xs["Mix-Piece"]["1%"] = 10158
xs["Mix-Piece"]["0.1%"] = 6360.777777777777
xs["Mix-Piece"]["0.01%"] = 8268.4
xs["Mix-Piece"]["0.001%"] = 3335.6666666666665
xs["Poor Man's Compression (Mean)"]["1%"] = 1272.0833333333333
xs["Poor Man's Compression (Mean)"]["0.1%"] = 1259.2083333333333
xs["Poor Man's Compression (Mean)"]["0.01%"] = 1280.4166666666667
xs["Poor Man's Compression (Mean)"]["0.001%"] = 1267.375
xs["Poor Man's Compression (Midrange)"]["1%"] = 1281.75
xs["Poor Man's Compression (Midrange)"]["0.1%"] = 1275.625
xs["Poor Man's Compression (Midrange)"]["0.01%"] = 1254.4583333333333
xs["Poor Man's Compression (Midrange)"]["0.001%"] = 1265.7083333333333
xs["Run-Length Encoding"]["1%"] = 1272.2916666666667
xs["Run-Length Encoding"]["0.1%"] = 1250.9583333333333
xs["Run-Length Encoding"]["0.01%"] = 1289.125
xs["Run-Length Encoding"]["0.001%"] = 1270.0588235294117
xs["Serf-Qt"]["1%"] = 26799.416666666668
xs["Serf-Qt"]["0.1%"] = 26782.25
xs["Serf-Qt"]["0.01%"] = 26773.041666666668
xs["Serf-Qt"]["0.001%"] = 26765.25
xs["Sim-Piece"]["1%"] = 11190.611111111111
xs["Sim-Piece"]["0.1%"] = 7706.8888888888887
xs["Sim-Piece"]["0.01%"] = 9681.6
xs["Sim-Piece"]["0.001%"] = 4476
xs["Slide-Filter"]["1%"] = 1290.0416666666667
xs["Slide-Filter"]["0.1%"] = 1280
xs["Slide-Filter"]["0.01%"] = 1284.4583333333333
xs["Slide-Filter"]["0.001%"] = 1274.9583333333333
xs["Swing-Filter"]["1%"] = 1294.7083333333333
xs["Swing-Filter"]["0.1%"] = 1280.0416666666667
xs["Swing-Filter"]["0.01%"] = 1267.2916666666667
xs["Swing-Filter"]["0.001%"] = 1274.375
xs["Swing-Filter (Disconnected)"]["1%"] = 1277.2916666666667
xs["Swing-Filter (Disconnected)"]["0.1%"] = 1280.7083333333333
xs["Swing-Filter (Disconnected)"]["0.01%"] = 1267.625
xs["Swing-Filter (Disconnected)"]["0.001%"] = 1270.7083333333333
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
# Average Mem Decompress
filename = "avg_mem_d_hellas.pdf"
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
xs["lz4"]["Lossless"] = 6726.333333333333
xs["xz"]["Lossless"] = 9802.8333333333339
xs["Bit-Packed Quantization"]["1%"] = 1493.5416666666667
xs["Bit-Packed Quantization"]["0.1%"] = 1500.375
xs["Bit-Packed Quantization"]["0.01%"] = 1479.9583333333333
xs["Bit-Packed Quantization"]["0.001%"] = 1494.3333333333333
xs["Mix-Piece"]["1%"] = 4385.111111111111
xs["Mix-Piece"]["0.1%"] = 2716.3333333333335
xs["Mix-Piece"]["0.01%"] = 3668.4
xs["Mix-Piece"]["0.001%"] = 1914.3333333333333
xs["Poor Man's Compression (Mean)"]["1%"] = 1471.25
xs["Poor Man's Compression (Mean)"]["0.1%"] = 1453.0416666666667
xs["Poor Man's Compression (Mean)"]["0.01%"] = 1468.5833333333333
xs["Poor Man's Compression (Mean)"]["0.001%"] = 1430.375
xs["Poor Man's Compression (Midrange)"]["1%"] = 1465.9166666666667
xs["Poor Man's Compression (Midrange)"]["0.1%"] = 1452.625
xs["Poor Man's Compression (Midrange)"]["0.01%"] = 1450.4583333333333
xs["Poor Man's Compression (Midrange)"]["0.001%"] = 1445.2083333333333
xs["Run-Length Encoding"]["1%"] = 1470.7916666666667
xs["Run-Length Encoding"]["0.1%"] = 1410.625
xs["Run-Length Encoding"]["0.01%"] = 1419.125
xs["Run-Length Encoding"]["0.001%"] = 1428.4117647058824
xs["Serf-Qt"]["1%"] = 27011.416666666668
xs["Serf-Qt"]["0.1%"] = 27034.416666666668
xs["Serf-Qt"]["0.01%"] = 27010.541666666668
xs["Serf-Qt"]["0.001%"] = 26987.916666666668
xs["Sim-Piece"]["1%"] = 4761.0555555555557
xs["Sim-Piece"]["0.1%"] = 2942
xs["Sim-Piece"]["0.01%"] = 3979.1999999999998
xs["Sim-Piece"]["0.001%"] = 1994.6666666666667
xs["Slide-Filter"]["1%"] = 1456.875
xs["Slide-Filter"]["0.1%"] = 1452.1666666666667
xs["Slide-Filter"]["0.01%"] = 1458.9583333333333
xs["Slide-Filter"]["0.001%"] = 1459.625
xs["Swing-Filter"]["1%"] = 1479.875
xs["Swing-Filter"]["0.1%"] = 1457.875
xs["Swing-Filter"]["0.01%"] = 1452.7916666666667
xs["Swing-Filter"]["0.001%"] = 1459.5416666666667
xs["Swing-Filter (Disconnected)"]["1%"] = 1461.625
xs["Swing-Filter (Disconnected)"]["0.1%"] = 1466.0416666666667
xs["Swing-Filter (Disconnected)"]["0.01%"] = 1446.125
xs["Swing-Filter (Disconnected)"]["0.001%"] = 1464.875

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
