package main

import rt "base:runtime"

import fmt "core:fmt"
import "core:math"
import rand "core:math/rand"
import os "core:os"
import slice "core:slice"
import strconv "core:strconv"
import sync "core:sync"
import thread "core:thread"

import "core:path/filepath"

import tersets "../tersets"
import utils "../utils"

TerseTS_Method :: tersets.Method
tprintf :: fmt.tprintf

input_data_dir :: "/kekswolke/bt/experiment_data/16M"
data_path_base :: "/hdda/scratch/16M/results"
data_path: string

@(thread_local)
thread_idx: int
thread_count :: 24

thread_barrier: sync.Barrier

File_Data :: struct {
    name:        string,
    type:        string, // f64 or f32
    multiplier:  f64,
    error_bound: f64,
    method:      tersets.Method,
}

base_results_path :: proc(fdata: File_Data) -> string {
    return tprintf(
        "%v/%v.mul_%v.err_b_%v",
        data_path,
        fdata.name,
        fdata.multiplier,
        fdata.error_bound,
    )
}

compressed_path :: proc(fdata: File_Data) -> string {
    return tprintf(
        "%s.%s",
        base_results_path(fdata),
        method_suffix(fdata.method),
    )
}

decompressed_path :: proc(fdata: File_Data) -> string {
    return tprintf(
        "%s.de%s",
        base_results_path(fdata),
        method_suffix(fdata.method),
    )
}

times_csv_path :: proc(fdata: File_Data) -> string {
    return tprintf(
        "%s.%s.csv",
        base_results_path(fdata),
        method_suffix(fdata.method),
    )
}

analyzed_csv_path :: proc(fdata: File_Data) -> string {
    return tprintf(
        "%s.%s.analyzed.csv",
        base_results_path(fdata),
        method_suffix(fdata.method),
    )
}

input_path :: proc(fdata: File_Data) -> string {
    return tprintf("%s/%s", input_data_dir, fdata.name)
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

parse_file_name :: proc(fname: string) -> File_Data {
    // fname fmt: name.format.mul_multiplier.err_b_errorbound.method
    methodstr := fext(fname)
    name, nrest := until_string(fname, ".")
    fmt, fmtrest := until_string(nrest, ".mul_")
    mulstr, mulrest := until_string(fmtrest, ".err_b_")
    errbstr, _ := until_string(mulrest, methodstr)
    methodstr = methodstr[1:]

    mul, mul_ok := strconv.parse_f64(mulstr)
    //assert(mul_ok)
    errb, errb_ok := strconv.parse_f64(errbstr)
    //assert(errb_ok)
    method := parse_method(methodstr)

    return File_Data {
        name = tprintf("%v.%v", name, fmt),
        type = fmt,
        multiplier = mul,
        error_bound = errb,
        method = method,
    }
}

parse_method :: proc(str: string) -> tersets.Method {
    switch str {
    case "pmcmid":
        return .Poor_Mans_Compression_Midrange
    case "pmcmean":
        return .Poor_Mans_Compression_Mean
    case "swf":
        return .Swing_Filter
    case "sfd":
        return .Swing_Filter_Disconnected
    case "slf":
        return .Slide_Filter
    case "sp":
        return .Sim_Piece
    case "pch":
        return .Piecewise_Constant_Histogram
    case "plh":
        return .Piecewise_Linear_Histogram
    case "ala":
        return .ABC_Linear_Approximation
    case "vw":
        return .Visvalingam_Whyatt
    case "sw":
        return .Sliding_Window
    case "bu":
        return .Bottom_Up
    case "mp":
        return .Mix_Piece
    case "bpq":
        return .Bit_Packed_Quantization
    case "rle":
        return .Run_Length_Encoding
    case "nla":
        return .Non_Linear_Approximation
    case "sqt":
        return .Serf_Qt
    }
    assert(false)
    return .Visvalingam_Whyatt
}

method_suffix :: proc(method: TerseTS_Method) -> (suffix: string) {
    suffix = "sqt"
    switch method {
    case .Poor_Mans_Compression_Midrange:
        suffix = "pmcmid"
    case .Poor_Mans_Compression_Mean:
        suffix = "pmcmean"
    case .Swing_Filter:
        suffix = "swf"
    case .Swing_Filter_Disconnected:
        suffix = "sfd"
    case .Slide_Filter:
        suffix = "slf"
    case .Sim_Piece:
        suffix = "sp"
    case .Piecewise_Constant_Histogram:
        suffix = "pch"
    case .Piecewise_Linear_Histogram:
        suffix = "plh"
    case .ABC_Linear_Approximation:
        suffix = "ala"
    case .Visvalingam_Whyatt:
        suffix = "vw"
    case .Sliding_Window:
        suffix = "sw"
    case .Bottom_Up:
        suffix = "bu"
    case .Mix_Piece:
        suffix = "mp"
    case .Bit_Packed_Quantization:
        suffix = "bpq"
    case .Run_Length_Encoding:
        suffix = "rle"
    case .Non_Linear_Approximation:
        suffix = "nla"
    case .Serf_Qt:
        suffix = "sqt"
    case:
        assert(false)
    }
    return
}

read_file_f64 :: proc(file_name: string) -> (inputs: []f64) {
    inputs_raw, inputs_ok := os.read_entire_file_from_filename(
        file_name,
        allocator = context.temp_allocator,
    )
    assert(inputs_ok)

    inputs_raw_s := rt.Raw_Slice {
        raw_data(inputs_raw),
        len(inputs_raw) / size_of(f64),
    }
    inputs = transmute([]f64)inputs_raw_s
    return
}

Perf_CSV_Component :: struct {
    error_code:   int,
    time_sec:     f64,
    mem_used_kib: int,
}

Perf_CSV :: struct {
    compress:   Perf_CSV_Component,
    decompress: Perf_CSV_Component,
}

perf_csv_has_error :: proc(pcsv: Perf_CSV) -> bool {
    c_err :: proc(c: Perf_CSV_Component) -> bool {
        return (c.error_code != 0) || (c.time_sec < 0) || (c.mem_used_kib < 0)
    }
    return c_err(pcsv.compress) || c_err(pcsv.decompress)
}

load_perf_csv :: proc(path: string) -> (result: Perf_CSV) {
    contents, contents_ok := os.read_entire_file_from_filename(
        path,
        allocator = context.temp_allocator,
    )
    assert(contents_ok)

    stats := ""
    {
        for i := 0; i < len(contents); i += 1 {
            if contents[i] == '\n' {
                stats = string(contents[i + 1:])
                break
            }
        }
        assert(stats != "")
    }

    eat_whitespace :: proc(str: string) -> string {
        str := str
        for len(str) > 0 && str[0] == ' ' {
            str = str[1:]
        }
        return str
    }

    err_compress_str, ecrest := until_string(stats, ",")
    err_decompress_str, edrest := until_string(eat_whitespace(ecrest), ",")
    time_compress_str, tcrest := until_string(eat_whitespace(edrest), ",")
    time_decompress_str, tdrest := until_string(eat_whitespace(tcrest), ",")
    mem_used_compress_str, mem_used_decompress_str := until_string(
        eat_whitespace(tdrest),
        ",",
    )
    mem_used_decompress_str = eat_whitespace(mem_used_decompress_str)
    if mem_used_decompress_str[len(mem_used_decompress_str) - 1] == '\n' {
        mem_used_decompress_str = mem_used_decompress_str[:(len(
                mem_used_decompress_str,
            ) -
            1)]
    }

    read_perf_csv_component(
        &result.compress,
        err_compress_str,
        time_compress_str,
        mem_used_compress_str,
    )
    read_perf_csv_component(
        &result.decompress,
        err_decompress_str,
        time_decompress_str,
        mem_used_decompress_str,
    )

    read_perf_csv_component :: proc(
        comp: ^Perf_CSV_Component,
        err_str: string,
        time_str: string,
        mem_used_str: string,
    ) {
        ok: bool
        comp.error_code, ok = strconv.parse_int(err_str)
        if !ok { comp.error_code = -1 }
        comp.time_sec, ok = strconv.parse_f64(time_str)
        if !ok { comp.time_sec = -1 }
        comp.mem_used_kib, ok = strconv.parse_int(mem_used_str)
        if !ok { comp.mem_used_kib = -1 }
    }
    return
}

compression_ratio :: proc(inputs_size: int, compressed_size: int) -> f64 {
    return f64(inputs_size) / f64(compressed_size)
}

per_file_xzlz4 :: proc($T: typeid, input_name: string, method: string) {
    in_path := tprintf("%v/%v", data_path, input_name)
    c_path := tprintf("%v/%v.0.0.%v", data_path, input_name, method)
    perf_csv_path := tprintf("%v/%v.0.0.%v.csv", data_path, input_name, method)
    analyzed_path := tprintf(
        "%v/%v.0.0.%v.analyzed.csv",
        data_path,
        input_name,
        method,
    )
    inputs_size := utils.file_size(in_path)
    compressed_size := utils.file_size(c_path)
    cratio := compression_ratio(inputs_size, compressed_size)

    perf_csv_contents := load_perf_csv(perf_csv_path)
    if perf_csv_has_error(perf_csv_contents) {
        assert(false)
        return
    }
    header := "filename,compression method,multiplier,error bound,error compress,error decompress,time compress,time decompress,max mem used (kbytes) compress,max mem used (kbytes) decompress,compression ratio,max absolute error,avg absolute error,mean square error"
    analyze_csv_contents := tprintf(
        "%v\n%v,%v,%v,%v,%v,%v,%v,%v,%v,%v,%v,%v,%v,%v\n",
        header,
        input_name[:len(input_name) - 5],
        method,
        1,
        0,
        perf_csv_contents.compress.error_code,
        perf_csv_contents.decompress.error_code,
        perf_csv_contents.compress.time_sec,
        perf_csv_contents.decompress.time_sec,
        perf_csv_contents.compress.mem_used_kib,
        perf_csv_contents.decompress.mem_used_kib,
        cratio,
        0,
        0,
        0,
    )
    write_entire_file(analyzed_path, transmute([]u8)analyze_csv_contents)
}

write_entire_file :: proc(path: string, data: []u8) {
    err := os.write_entire_file_or_err(path, data)
    assert(
        err == os.ERROR_NONE,
        message = tprintf(
            "failed to write entire file at path %v, error %v, with contents:\n%v\n",
            path,
            err,
            transmute(string)data,
        ),
    )
}

per_file_tts_f64 :: proc(fdata: File_Data) {
    rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

    in_path := input_path(fdata)
    c_path := compressed_path(fdata)
    d_path := decompressed_path(fdata)
    csv_path := times_csv_path(fdata)
    analyzed_path := analyzed_csv_path(fdata)

    // check if analyzed csv exists, and if yes, skip
    if os.exists(analyzed_path) {
        return
    }

    perf_csv_contents := load_perf_csv(csv_path)
    if perf_csv_has_error(perf_csv_contents) {
        header := "filename,compression method,multiplier,error bound,error compress,error decompress,time compress,time decompress,max mem used (kbytes) compress,max mem used (kbytes) decompress,compression ratio,max absolute error,avg absolute error,mean square error"
        analyze_csv_contents := tprintf(
            "%v\n%v,%v,%v,%v,%v,%v,%v,%v,%v,%v,%v,%v,%v,%v\n",
            header,
            fdata.name,
            fdata.method,
            fdata.multiplier,
            fdata.error_bound,
            perf_csv_contents.compress.error_code,
            perf_csv_contents.decompress.error_code,
            perf_csv_contents.compress.time_sec,
            perf_csv_contents.decompress.time_sec,
            perf_csv_contents.compress.mem_used_kib,
            perf_csv_contents.decompress.mem_used_kib,
            0,
            0,
            0,
            0,
        )

        write_entire_file(analyzed_path, transmute([]u8)analyze_csv_contents)
        return
    }

    inputs_size := utils.file_size(in_path)
    if fdata.type == "f32" {
        inputs_size /= 2
    }
    compressed_size := utils.file_size(c_path)
    decompressed := read_file_f64(d_path)

    c_ratio := compression_ratio(inputs_size, compressed_size)

    inputs := read_file_f64(in_path)
    if len(inputs) != len(decompressed) {
        header := "filename,compression method,multiplier,error bound,error compress,error decompress,time compress,time decompress,max mem used (kbytes) compress,max mem used (kbytes) decompress,compression ratio,max absolute error,avg absolute error,mean square error"
        analyze_csv_contents := tprintf(
            "%v\n%v,%v,%v,%v,%v,%v,%v,%v,%v,%v,%v,%v,%v,%v\n",
            header,
            fdata.name,
            fdata.method,
            fdata.multiplier,
            fdata.error_bound,
            perf_csv_contents.compress.error_code,
            perf_csv_contents.decompress.error_code,
            perf_csv_contents.compress.time_sec,
            perf_csv_contents.decompress.time_sec,
            perf_csv_contents.compress.mem_used_kib,
            perf_csv_contents.decompress.mem_used_kib,
            c_ratio,
            "failed to compress/decompress due to method implementation bug (len(input) != len(decompress(compress(input))))",
            0,
            0,
        )
        os.write_entire_file(
            analyzed_path,
            transmute([]u8)analyze_csv_contents,
        )
        return
    }

    // analyze decompressed data and input file for differences
    max_absolute_error: f64 = -1
    avg_absolute_error: f64 = 0
    mean_square_error: f64 = 0
    for i := 0; i < len(inputs); i += 1 {
        expected := inputs[i]
        actual := decompressed[i]

        abs_err := abs(max(expected, actual) - min(expected, actual))
        max_absolute_error = max(max_absolute_error, abs_err)
        avg_absolute_error += abs_err

        err := abs_err
        if actual < expected {
            err = -err
        }
        mean_square_error += (err * err)
    }
    avg_absolute_error /= f64(len(inputs))
    mean_square_error /= f64(len(inputs))

    header := "filename,compression method,multiplier,error bound,error compress,error decompress,time compress,time decompress,max mem used (kbytes) compress,max mem used (kbytes) decompress,compression ratio,max absolute error,avg absolute error,mean square error"
    analyze_csv_contents := tprintf(
        "%v\n%v,%v,%v,%v,%v,%v,%v,%v,%v,%v,%v,%v,%v,%v\n",
        header,
        fdata.name,
        fdata.method,
        fdata.multiplier,
        fdata.error_bound,
        perf_csv_contents.compress.error_code,
        perf_csv_contents.decompress.error_code,
        perf_csv_contents.compress.time_sec,
        perf_csv_contents.decompress.time_sec,
        perf_csv_contents.compress.mem_used_kib,
        perf_csv_contents.decompress.mem_used_kib,
        c_ratio,
        max_absolute_error,
        avg_absolute_error,
        mean_square_error,
    )
    os.write_entire_file(analyzed_path, transmute([]u8)analyze_csv_contents)
}

fext :: proc(path: string) -> string {
    return filepath.ext(path)
}

main :: proc() {
    if len(os.args) != 2 {
        fmt.printfln("USAGE: %s machine-name", os.args[0])
        return
    }

    machine_name := os.args[1]
    data_path = fmt.aprintf("%v/%v", data_path_base, machine_name)

    thread_idx = 0
    Thread_Args :: struct {
        dir_contents: []^os.File_Info,
        idx:          int,
    }

    thread_proc :: proc(arg: rawptr) {
        targs := transmute(^Thread_Args)arg
        thread_idx = targs.idx

        for i := 0; i < len(targs.dir_contents); i += 1 {
            file := targs.dir_contents[i]
            if (i % thread_count) == thread_idx {
                rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
                ext := fext(file.fullpath)
                if ext == ".lz4" || ext == ".xz" {
                    rest := filepath.base(
                        file.fullpath[:len(file.fullpath) - len(ext)],
                    )
                    fname_short, frest := until_string(rest, ".orig")
                    fname := tprintf("%v.orig", fname_short)
                    type := fext(fname_short)[1:]
                    method: string = ext[1:]

                    if type == "f32" {
                        per_file_xzlz4(f32, fname, method)
                    } else if type == "f64" {
                        per_file_xzlz4(f64, fname, method)
                    } else {
                        fmt.eprintfln(
                            "can't parse file %s with method name %s and type %s: don't recognize type",
                            fname,
                            method,
                            type,
                        )
                    }

                } else {     // TerseTS method, potentially lossy
                    per_file_tts_f64(parse_file_name(file.name))
                }
                fmt.printfln("FILE %v DONE", file.name)
            }
        }
    }

    {
        rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
        original_dir_contents := utils.ls(
            data_path, //input_data_dir,
            allocator = context.temp_allocator,
        )
        filtered_dir_contents := make(
            [dynamic]^os.File_Info,
            allocator = context.temp_allocator,
        )

        // filter dir contents to get rid of everything ending in .csv and .de*
        for &f in original_dir_contents {
            ext := fext(f.fullpath)
            if ext[0] == '.' { ext = ext[1:] }
            switch {
            case ext == "csv":
                continue
            case ext[0] == 'd' && ext[1] == 'e':
                continue
            case ext == "orig":
                continue
            case ext == "f64" || ext == "f32":
                continue
            }
            append(&filtered_dir_contents, &f)
        }

        targs := Thread_Args {
            dir_contents = filtered_dir_contents[:],
            idx          = 0,
        }

        sync.barrier_init(&thread_barrier, thread_count)
        threads: [thread_count]^thread.Thread
        thread_args: [thread_count]Thread_Args
        for i := 1; i < thread_count; i += 1 {
            thread_args[i] = targs
            thread_args[i].idx = i
            threads[i] = thread.create_and_start_with_data(
                &thread_args[i],
                thread_proc,
            )
        }
        thread_proc(&targs)

        for i := 1; i < thread_count; i += 1 {
            thread.join(threads[i])
        }
    }

    // TODO: for further processing, I need to probably get rid of all duplicate rle entries
    // TODO: for further processing: load up all analyzed csvs
}

