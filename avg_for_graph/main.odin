package main

import rt "base:runtime"

import fmt "core:fmt"
import "core:math"
import rand "core:math/rand"
import os "core:os"
import slice "core:slice"
import "core:sort"
import strconv "core:strconv"
import "core:strings"
import sync "core:sync"
import thread "core:thread"

import "core:encoding/csv"
import "core:path/filepath"

import utils "../utils"

tprintf :: fmt.tprintf
sbprintf :: fmt.sbprintf

input_data_dir :: "/kekswolke/bt/experiment_data/16M"
data_path_base :: "/hdda/scratch/16M/results"
data_path: string

input_path: string
output_path: string

output_file: os.Handle
open_output_file :: proc() {
    // TODO
}

close_output_file :: proc() {
    os.close(output_file)
}

write_line_out :: proc(str: string) {
    // TODO
    fmt.println(str)
}

// TODO: collect all data about a file into a big array of file_data, then sort those data into a pile of sorted hashmaps...?
// TODO: will need to parse all the csv contents using core:encoding/csv

// filename WITHOUT .f32/.f64
file_data_set: [dynamic]File_Data

get_lz4_fdata :: proc(filename: string) -> ^File_Data {
    for &f in file_data_set {
        if f.name == filename {
            return &f
        }
    }
    assert(false)
    return nil
}

filenames :: [?]string {
    "msg_bt",
    "num_brain",
    "num_control",
    "rsim",
    "astro_mhd",
    "astro_pt",
    "miranda3d",
    "turbulence",
    "wave",
    "citytemp",
    "ts_gas",
    "phone_gyro",
    "wesad_chest",
    "jane_street",
    "nyc_taxi2015",
    "spain_gas_price",
    "solar_wind",
    "acs_wht",
    "hdr_night",
    "hdr_palermo",
    "hst_wfc3_uvis",
    "hst_wfc3_ir",
    "g24_78_usb2",
    "jw_mirimage",
}

method_sort_weight :: proc(m: string) -> int {
    switch m {
    case "lz4":
        return 0
    case "xz":
        return 1
    case "Bit_Packed_Quantization":
        return 2
    case "Mix_Piece":
        return 3
    case "Non_Linear_Approximation":
        return 4
    case "Poor_Mans_Compression_Mean":
        return 5
    case "Poor_Mans_Compression_Midrange":
        return 6
    case "Run_Length_Encoding":
        return 7
    case "Serf_Qt":
        return 8
    case "Sim_Piece":
        return 9
    case "Slide_Filter":
        return 10
    case "Swing_Filter":
        return 11
    case "Swing_Filter_Disconnected":
        return 12
    }

    return 99999
}

sort_by_method: bool = false
qsort_cmp_file_data :: proc(x, y: File_Data) -> int {
    if sort_by_method {
        if x.method != y.method {
            return sort.compare_ints(
                method_sort_weight(x.method),
                method_sort_weight(y.method),
            )
        }
        if x.error_bound != y.error_bound {
            return sort.compare_f64s(x.error_bound, y.error_bound)
        }
        return sort.compare_strings(x.name, y.name)
    } else {
        if x.name != y.name {
            return sort.compare_strings(x.name, y.name)
        }
        if x.error_bound != y.error_bound {
            return sort.compare_f64s(x.error_bound, y.error_bound)
        }
        return sort.compare_ints(
            method_sort_weight(x.method),
            method_sort_weight(y.method),
        )
    }
}

File_Data :: struct {
    complete_name:                      string,
    name:                               string,
    type:                               string, // f64 or f32
    multiplier:                         f64,
    error_bound:                        f64,
    method:                             string,
    error_compress:                     int,
    error_decompress:                   int,
    time_compress_sec:                  f64,
    time_decompress_sec:                f64,
    max_mem_compress:                   int, // in kbytes
    max_mem_decompress:                 int, // in kbytes
    input_size:                         int, // _original_ size, in kbytes
    compressed_size:                    int, // in kbytes
    compression_ratio:                  f64,
    max_absolute_error:                 f64,
    avg_absolute_error:                 f64,
    mean_square_error:                  string,

    // TODO: both of the following are same as max_mem_* for LZ4 and XZ
    // max_mem_compress - input_size - compressed_size
    mem_overhead_compress:              int,

    // max_mem_decompress - max_mem_compress - input_size - compressed_size
    mem_overhead_decompress:            int, // -1 if we can't determine it because max_mem_decompress <= max_mem_compress
    normalized_time_compress:           f64, // in units of lz4 compression time
    normalized_time_decompress:         f64, // in units of lz4 decompression time
    normalized_mem_overhead_compress:   f64, // in units of lz4 compression mem
    normalized_mem_overhead_decompress: f64, // in units of lz4 decompression mem
}

has_error :: proc(fd: File_Data) -> bool {
    return fd.error_compress != 0 || fd.error_decompress != 0
}

has_timeout :: proc(fd: File_Data) -> bool {
    return fd.error_compress < 0 || fd.error_decompress < 0
}

base_results_path :: proc(fdata: File_Data) -> string {
    return tprintf(
        "%v/%v.mul_%v.err_b_%v",
        data_path,
        fdata.complete_name,
        fdata.multiplier,
        fdata.error_bound,
    )
}

compressed_path :: proc(fdata: File_Data) -> string {
    if fdata.method == "xz" || fdata.method == "lz4" {
        return tprintf(
            "%s/%s.orig.0.0.%s",
            data_path,
            fdata.complete_name,
            fdata.method,
        )
    }
    return tprintf(
        "%s.%s",
        base_results_path(fdata),
        method_suffix(fdata.method),
    )
}

input_file_path :: proc(fdata: File_Data) -> string {
    return tprintf("%s/%s", input_data_dir, fdata.complete_name)
}

// split src at delim, gobbling up delim
until_string :: proc(
    src: string,
    delim: string,
) -> (
    result: string,
    rest: string,
) {
    for i := 0; i < len(src) - len(delim); i += 1 {
        if src[i:i + len(delim)] == delim {
            result = src[:i]
            if i + len(delim) < len(src) {
                rest = src[i + len(delim):]
            }
            return
        }
    }
    result = src
    return
}

method_suffix :: proc(method: string) -> (suffix: string) {
    switch method {
    case "Poor_Mans_Compression_Midrange":
        suffix = "pmcmid"
    case "Poor_Mans_Compression_Mean":
        suffix = "pmcmean"
    case "Swing_Filter":
        suffix = "swf"
    case "Swing_Filter_Disconnected":
        suffix = "sfd"
    case "Slide_Filter":
        suffix = "slf"
    case "Sim_Piece":
        suffix = "sp"
    case "Piecewise_Constant_Histogram":
        suffix = "pch"
    case "Piecewise_Linear_Histogram":
        suffix = "plh"
    case "ABC_Linear_Approximation":
        suffix = "ala"
    case "Visvalingam_Whyatt":
        suffix = "vw"
    case "Sliding_Window":
        suffix = "sw"
    case "Bottom_Up":
        suffix = "bu"
    case "Mix_Piece":
        suffix = "mp"
    case "Bit_Packed_Quantization":
        suffix = "bpq"
    case "Run_Length_Encoding":
        suffix = "rle"
    case "Non_Linear_Approximation":
        suffix = "nla"
    case "Serf_Qt":
        suffix = "sqt"
    case:
        suffix = method
    }
    return
}

load_merged_csv :: proc() {
    input_contents, contents_ok := os.read_entire_file_from_filename(
        input_path,
    )
    assert(contents_ok)
    reader: csv.Reader
    reader.trim_leading_space = true
    //reader.reuse_record = true
    //reader.reuse_record_buffer = true
    defer csv.reader_destroy(&reader)

    csv.reader_init_with_string(&reader, string(input_contents))

    for r, index, err in csv.iterator_next(&reader) {
        if err != nil {
            fmt.eprintfln("error reading csv: %v", err)
            assert(false)
        }
        if index == 0 {
            continue
        }

        fdata: File_Data
        fdata.complete_name = r[0]
        fdata.name = fdata.complete_name[:len(fdata.complete_name) - 4]
        fdata.type = r[0][len(fdata.name) + 1:]

        fdata.method = r[1]

        conv_ok: bool
        fdata.multiplier, conv_ok = strconv.parse_f64(r[2])
        assert(conv_ok)

        fdata.error_bound, conv_ok = strconv.parse_f64(r[3])
        assert(conv_ok)

        fdata.error_compress, conv_ok = strconv.parse_int(r[4])
        assert(conv_ok)
        fdata.error_decompress, conv_ok = strconv.parse_int(r[5])
        assert(conv_ok)

        fdata.time_compress_sec, conv_ok = strconv.parse_f64(r[6])
        fdata.time_decompress_sec, conv_ok = strconv.parse_f64(r[7])
        fdata.max_mem_compress, conv_ok = strconv.parse_int(r[8])
        fdata.max_mem_decompress, conv_ok = strconv.parse_int(r[9])

        fdata.compression_ratio, conv_ok = strconv.parse_f64(r[10])
        if !conv_ok { fdata.compression_ratio = -1 }
        fdata.max_absolute_error, conv_ok = strconv.parse_f64(r[11])
        if !conv_ok { fdata.max_absolute_error = -1 }
        fdata.avg_absolute_error, conv_ok = strconv.parse_f64(r[12])
        if !conv_ok { fdata.avg_absolute_error = -1 }
        fdata.mean_square_error = r[13]

        append(&file_data_set, fdata)
    }
}

fill_in_fdata :: proc() {
    for &fd in file_data_set {
        rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
        fd.input_size = utils.file_size(input_file_path(fd)) / rt.Kilobyte
        if fd.type == "f32" {
            fd.input_size /= 2
        }
        fd.compressed_size = utils.file_size(compressed_path(fd)) / rt.Kilobyte

        if fd.method == "lz4" ||
           fd.method == "xz" ||
           fd.max_mem_compress < 0 ||
           fd.max_mem_decompress < 0 {
            fd.mem_overhead_compress = fd.max_mem_compress
            fd.mem_overhead_decompress = fd.max_mem_decompress
        } else {
            actual_input_size :=
                fd.type == "f32" ? fd.input_size * 2 : fd.input_size
            fd.mem_overhead_compress =
                fd.max_mem_compress - actual_input_size - fd.compressed_size
            fd.mem_overhead_decompress = -1
            if fd.max_mem_decompress > fd.max_mem_compress {
                fd.mem_overhead_decompress =
                    fd.max_mem_decompress -
                    actual_input_size -
                    fd.compressed_size -
                    actual_input_size
            }
        }
    }

    for fname in filenames {
        lz4 := get_lz4_fdata(fname)
        lz4.normalized_mem_overhead_compress = 1
        lz4.normalized_mem_overhead_decompress = 1
        lz4.normalized_time_compress = 1
        lz4.normalized_time_decompress = 1

        for &fd in file_data_set {
            if fd.name != fname || fd.method == "lz4" {
                continue
            }

            fd.normalized_time_compress =
                f64(fd.time_compress_sec) / f64(lz4.time_compress_sec)
            fd.normalized_time_decompress =
                f64(fd.time_decompress_sec) / f64(lz4.time_decompress_sec)
            fd.normalized_mem_overhead_compress =
                f64(fd.mem_overhead_compress) / f64(lz4.mem_overhead_compress)
            if fd.mem_overhead_decompress > 0 {
                fd.normalized_mem_overhead_decompress =
                    f64(fd.mem_overhead_decompress) /
                    f64(lz4.mem_overhead_decompress)
            } else {
                fd.normalized_mem_overhead_decompress = -1
            }
        }
    }
}

main :: proc() {
    if len(os.args) != 3 {
        fmt.printfln("USAGE: %s machine-name /path/to/merged.csv", os.args[0])
        return
    }

    machine_name := os.args[1]
    data_path = fmt.aprintf("%v/%v", data_path_base, machine_name)

    input_path = os.args[2]

    load_merged_csv()
    sort.quick_sort_proc(file_data_set[:], qsort_cmp_file_data)
    fill_in_fdata()
    sort_by_method = true
    sort.quick_sort_proc(file_data_set[:], qsort_cmp_file_data)

    methods := []string {
        "lz4",
        "xz",
        "Bit_Packed_Quantization",
        "Mix_Piece",
        "Non_Linear_Approximation",
        "Poor_Mans_Compression_Mean",
        "Poor_Mans_Compression_Midrange",
        "Run_Length_Encoding",
        "Serf_Qt",
        "Sim_Piece",
        "Slide_Filter",
        "Swing_Filter",
        "Swing_Filter_Disconnected",
    }
    methods_display := []string {
        "lz4",
        "xz",
        "Bit-Packed Quantization",
        "Mix-Piece",
        "Nonlinear Approximation",
        "Poor Man's Compression (Mean)",
        "Poor Man's Compression (Midrange)",
        "Run-Length Encoding",
        "Serf-Qt",
        "Sim-Piece",
        "Slide-Filter",
        "Swing-Filter",
        "Swing-Filter (Disconnected)",
    }
    Result :: struct {
        method_display: string,
        mult_display:   string,
        avg_cr:         f64,
        avg_time_c:     f64,
        avg_time_d:     f64,
        avg_mem_c:      f64,
        avg_mem_d:      f64,
    }
    results := make([dynamic]Result)
    for method, method_idx in methods {
        for mult in ([]f64{1, 0.01, 0.001, 0.0001, 1e-5}) {
            r: Result
            switch mult {
            case 1:
                r.mult_display = "Lossless"
            case 0.01:
                r.mult_display = "1%"
            case 0.001:
                r.mult_display = "0.1%"
            case 0.0001:
                r.mult_display = "0.01%"
            case 1e-5:
                r.mult_display = "0.001%"
            }
            r.method_display = methods_display[method_idx]
            count: int = 0
            for f in file_data_set {
                if f.method != method || f.multiplier != mult {
                    continue
                }
                if f.error_compress != 0 ||
                   f.error_decompress != 0 ||
                   f.mem_overhead_decompress < 0 {
                    continue
                }
                r.avg_cr += f.compression_ratio
                r.avg_time_c += f.time_compress_sec
                r.avg_time_d += f.time_decompress_sec
                r.avg_mem_c += f64(f.mem_overhead_compress)
                r.avg_mem_d += f64(f.mem_overhead_decompress)
                count += 1
            }
            if count > 0 {
                r.avg_cr /= f64(count)
                r.avg_time_c /= f64(count)
                r.avg_time_d /= f64(count)
                r.avg_mem_c /= f64(count)
                r.avg_mem_d /= f64(count)
                append(&results, r)
            }
        }
    }

    fmt.println("# Average Compression Ratio")
    fmt.printfln("filename = \"avg_cr_%v.pdf\"", machine_name)
    fmt.printfln("xlabel = \"Average Compression Ratio\"")
    fmt.println("xs = {")
    for m in methods_display {
        fmt.printfln("    \"%s\": dict(),", m)
    }
    fmt.println("}")
    for r in results {
        fmt.printfln(
            "xs[\"%s\"][\"%s\"] = %v",
            r.method_display,
            r.mult_display,
            r.avg_cr,
        )
    }
    fmt.println("")

    fmt.println("# Average Time Compress")
    fmt.printfln("filename = \"avg_time_c_%v.pdf\"", machine_name)
    fmt.printfln("xlabel = \"Average Time Compress (seconds)\"")
    fmt.println("xs = {")
    for m in methods_display {
        fmt.printfln("    \"%s\": dict(),", m)
    }
    fmt.println("}")
    for r in results {
        fmt.printfln(
            "xs[\"%s\"][\"%s\"] = %v",
            r.method_display,
            r.mult_display,
            r.avg_time_c,
        )
    }
    fmt.println("")

    fmt.println("# Average Time Decompress")
    fmt.printfln("filename = \"avg_time_d_%v.pdf\"", machine_name)
    fmt.printfln("xlabel = \"Average Time Decompress (seconds)\"")
    fmt.println("xs = {")
    for m in methods_display {
        fmt.printfln("    \"%s\": dict(),", m)
    }
    fmt.println("}")
    for r in results {
        fmt.printfln(
            "xs[\"%s\"][\"%s\"] = %v",
            r.method_display,
            r.mult_display,
            r.avg_time_d,
        )
    }
    fmt.println("")

    fmt.println("# Average Mem Compress")
    fmt.printfln("filename = \"avg_mem_c_%v.pdf\"", machine_name)
    fmt.printfln("xlabel = \"Average Memory Overhead Compress (KiB)\"")
    fmt.println("xs = {")
    for m in methods_display {
        fmt.printfln("    \"%s\": dict(),", m)
    }
    fmt.println("}")
    for r in results {
        fmt.printfln(
            "xs[\"%s\"][\"%s\"] = %v",
            r.method_display,
            r.mult_display,
            r.avg_mem_c,
        )
    }
    fmt.println("")

    fmt.println("# Average Mem Decompress")
    fmt.printfln("filename = \"avg_mem_d_%v.pdf\"", machine_name)
    fmt.printfln("xlabel = \"Average Memory Overhead Decompress (KiB)\"")
    fmt.println("xs = {")
    for m in methods_display {
        fmt.printfln("    \"%s\": dict(),", m)
    }
    fmt.println("}")
    for r in results {
        fmt.printfln(
            "xs[\"%s\"][\"%s\"] = %v",
            r.method_display,
            r.mult_display,
            r.avg_mem_d,
        )
    }
    fmt.println("")
}

