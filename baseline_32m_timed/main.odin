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
import time "core:time"

import "core:path/filepath"

import tersets "../tersets"
import utils "../utils"

compress :: tersets.compress
decompress :: tersets.decompress
TerseTS_Method :: tersets.Method
File_Record :: utils.File_Record

tprintf :: fmt.tprintf

input_data_dir :: "/home/sio/uni/bt/experiment_data"
data_path :: "/home/sio/uni/scratch/bt/baseline_32m_timed"

results_mutex: sync.Mutex

results: [dynamic]File_Record

by_error_bound: map[f64][dynamic]File_Record
by_compression_ratio: map[f64][dynamic]File_Record
by_file: map[string][dynamic]File_Record

by_method_and_file: [TerseTS_Method]map[string][dynamic]File_Record
success_by_method_error_bound_and_file: [TerseTS_Method]map[string]map[f64]tersets.Error

@(thread_local)
thread_idx: i64
thread_count :: 24

thread_barrier: sync.Barrier

timings_output_file: os.Handle
timings_output_file_mtx: sync.Mutex

timings_file_open :: proc() {
    timings_output_file = open_file(
        "timings.csv",
        os.O_CREATE | os.O_APPEND | os.O_WRONLY,
    )
    rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
    line := fmt.tprintf(
        "method, input path, error bound, compress/decompress, time (seconds)\r\n",
    )
    write(timings_output_file, transmute([]u8)line)
}

timings_file_close :: proc() {
    os.close(timings_output_file)
}

write_timing :: proc(
    method: TerseTS_Method,
    input_path: string,
    error_bound: f64,
    compression: bool, // true => compress, false => decompress
    time: f64, // in seconds
) {
    if sync.guard(&timings_output_file_mtx) {
        rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
        line := fmt.tprintf(
            "%v, %v, %v, %v, %v\r\n",
            method,
            input_path,
            error_bound,
            compression ? "compress" : "decompress",
            time,
        )
        write(timings_output_file, transmute([]u8)line)
    }
}

results_path :: proc(
    method: TerseTS_Method,
    input_path: string,
    error_bound: f64,
) -> (
    compressed: string,
) {
    suffix := "sqt"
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
    case .Serf_Xor:
        suffix = "sxor"
    case:
        assert(false)
    }
    input_name := filepath.base(input_path)
    compressed = tprintf(
        "%s/%s.%v.%v",
        data_path,
        input_name,
        error_bound,
        suffix,
    )
    return
}

per_file_and_err_bound :: proc(
    method: TerseTS_Method,
    inputs: []f64,
    input_path: string,
    error_bound: f64,
) -> (
    compressed: []u8,
    decompressed: []f64,
    err: tersets.Error,
) {
    rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

    compressed_path := results_path(method, input_path, error_bound)
    if os.exists(compressed_path) {
        errno: os.Error
        compressed, errno = os.read_entire_file_from_filename_or_err(
            compressed_path,
        )
        if errno != 0 {
            fmt.eprintln(
                "failed to read file:",
                compressed_path,
                "got error:",
                os.error_string(errno),
            )
            err = .Unknown_Method
            return
        }
        err = .No_Error
    } else {
        start := time.now()
        compressed, err = compress(inputs, method, error_bound) // compress(inputs, .Serf_Qt, error_bound)
        end := time.now()
        if (err != .No_Error) {
            fmt.eprintfln(
                "compression error %v [%v on %v tidx %v]",
                err,
                method,
                input_path,
                thread_idx,
            )
            return
        } else if len(compressed) <= 0 {
            fmt.printfln(
                "compression error: compressed <= 0 [%v on %v tidx %v]",
                method,
                input_path,
                thread_idx,
            )
            err = .Empty_Convex_Hull
            return
        }

        c_file := open_file(compressed_path)
        defer os.close(c_file)
        write(c_file, compressed)

        duration := time.duration_seconds(time.diff(start, end))
        write_timing(method, input_path, error_bound, true, duration)
    }

    {
        start := time.now()
        decompressed, err = decompress(compressed)
        if (err != .No_Error) {
            fmt.eprintln("decompression error:", err)
            return
        }
        end := time.now()
        duration := time.duration_seconds(time.diff(start, end))
        write_timing(method, input_path, error_bound, false, duration)
    }

    assert(len(inputs) == len(decompressed))
    err = .No_Error
    return
}

per_file_and_err_bound_analysis :: proc(
    method: TerseTS_Method,
    inputs: []f64,
    input_path: string,
    error_bound: f64,
    compressed: []u8,
    decompressed: []f64,
) {
    minimum: f64 = inputs[0]
    maximum: f64 = inputs[0]
    for i in inputs {
        minimum = min(minimum, i)
        maximum = max(maximum, i)
    }

    compression_ratio := f64(0)
    switch filepath.ext(input_path) {
    case ".f64":
        compression_ratio =
            f64(len(compressed)) / f64(len(inputs) * size_of(f64))
    case ".f32":
        compression_ratio =
            f64(len(compressed)) / f64(len(inputs) * size_of(f32))
    case:
        assert(
            false,
            "per_file_and_err_bound_analysis: don't know how to calculate compression ratio for non-FP data",
        )
    }

    max_absolute_error: f64 = -1 // NOTE (sio): yep, my data was junk because there was 1e8 here. Whodathunkit. Fixed.
    // TODO: how do calculate mean sq error properly?
    mean_square_error: f64 = 0.0
    avg_absolute_error: f64 = 0.0
    for i := 0; i < len(decompressed) && i < len(inputs); i += 1 {
        expected := inputs[i]
        actual := decompressed[i]

        abs_err := abs(max(expected, actual) - min(expected, actual))
        max_absolute_error = max(max_absolute_error, abs_err)
        avg_absolute_error += (abs_err / f64(len(inputs)))

        err := abs_err
        if actual < expected {
            err = -err
        }
        mean_square_error += ((err * err) / f64(len(inputs)))
    }

    record := File_Record {
        error_bound        = error_bound,
        minimum            = minimum,
        maximum            = maximum,
        compression_ratio  = compression_ratio,
        max_absolute_error = max_absolute_error,
        mean_square_error  = mean_square_error,
        avg_absolute_error = avg_absolute_error,
        length             = i64(len(inputs)),
    }

    if sync.guard(&results_mutex) {
        append(&results, record)

        append_to_record_array :: proc(
            $E: typeid,
            m: $T/^map[E][dynamic]File_Record,
            key: E,
            record: File_Record,
            loc := #caller_location,
        ) {
            rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
            _, v, just_inserted, err := map_entry(m, key)
            assert(
                err == nil,
                message = tprintf(
                    "error getting record from map: %v, caller location %v",
                    err,
                    loc,
                ),
            )
            if just_inserted {
                v^ = make([dynamic]File_Record)
            }
            append(v, record)
        }
        append_to_record_array(f64, &by_error_bound, error_bound, record)
        append_to_record_array(
            f64,
            &by_compression_ratio,
            compression_ratio,
            record,
        )
        append_to_record_array(
            string,
            &by_file,
            filepath.stem(input_path),
            record,
        )

        append_to_record_array(
            string,
            &(by_method_and_file[method]),
            filepath.stem(input_path),
            record,
        )
    }
}

read_file :: proc(file_name: string) -> (inputs: []f64) {
    inputs_raw, inputs_ok := os.read_entire_file_from_filename(file_name)
    assert(inputs_ok)

    if filepath.ext(file_name) == ".f64" {
        inputs_raw_s := rt.Raw_Slice {
            raw_data(inputs_raw),
            len(inputs_raw) / size_of(f64),
        }
        // HACK: first 32M
        inputs_raw_s.len = min(inputs_raw_s.len, 4 * rt.Megabyte)
        inputs = transmute([]f64)inputs_raw_s
        return
    }

    defer delete(inputs_raw)

    inputs_elem_count := len(inputs_raw) / size_of(f64)
    if filepath.ext(file_name) == ".f32" {
        inputs_elem_count = len(inputs_raw) / size_of(f32)
        // HACK: first 32M
        inputs_elem_count = min(inputs_elem_count, 8 * rt.Megabyte)
    } else {
        assert(
            false,
            message = "read_file: don't know what to do with non-FP input data",
        )
    }

    inputs = make([]f64, inputs_elem_count)

    if filepath.ext(file_name) == ".f32" {
        inputs_raw_s := rt.Raw_Slice{raw_data(inputs_raw), inputs_elem_count}
        inputs_raw_f32 := transmute([]f32)inputs_raw_s
        for &o, i in inputs {
            o = f64(inputs_raw_f32[i])
        }
    } else {
        assert(
            false,
            message = "read_file: don't know what to do with non-FP input data",
        )
    }
    return
}
inputs: []f64
per_file :: proc(file_name: string) {
    if thread_idx == 0 {
        inputs = read_file(file_name)
    }
    defer if thread_idx == 0 {sync.barrier_wait(&thread_barrier)
        delete(inputs)} else { sync.barrier_wait(&thread_barrier) }

    sync.barrier_wait(&thread_barrier)

    tidx_counter: i64 = -1
    // test between 1 and 0.0001 (TODO: for now, smaller honestly gets so much worse it's not worth it to wait that long)
    for err_b := 1; err_b < 6; err_b += 1 {
        error_bound := f64(10) / math.pow10(f64(err_b))
        for method in TerseTS_Method {
            #partial switch method {
            case .Swing_Filter:
                fallthrough // overflow // TODO: upgrade to newest tersets version, fixes the overflow
            case .Swing_Filter_Disconnected:
                fallthrough // overflow
            case .Slide_Filter:
                fallthrough // overflow
            case .Visvalingam_Whyatt:
                fallthrough // does not terminate
            case .Piecewise_Constant_Histogram:
                fallthrough // error bound not supported
            case .Piecewise_Linear_Histogram:
                fallthrough // error bound not supported
            case .Serf_Xor:
                // borked
                fallthrough
            case .Sliding_Window:
                fallthrough // does not terminate in a timely manner
            case .Bottom_Up:
                // does not terminate in a timely manner on certain inputs
                /*
                fallthrough
            case .Non_Linear_Approximation:
                fallthrough // does not terminate in a timely manner on certain inputs
            case .ABC_Linear_Approximation:
                // does not terminate in a timely manner on certain inputs
                fallthrough
            case .Run_Length_Encoding:
                // performs _extremely_ badly, so not testing for now (TODO: reinclude this)
                fallthrough
            case .Mix_Piece:
                fallthrough
            case .Bit_Packed_Quantization: */
                // TODO reinclude (performs okay, it's just slow and I need results sooner rather than later)
                {
                    // FIXME (sio): broken - issue see above
                    continue
                }
            }
            tidx_counter += 1
            tidx_counter %= thread_count
            if tidx_counter != thread_idx {
                continue
            }

            fmt.printfln(
                "[tidx %v method %v on %v]",
                thread_idx,
                method,
                file_name,
            )

            compressed, decompressed, error := per_file_and_err_bound(
                method,
                inputs,
                file_name,
                error_bound,
            )
            defer delete(compressed)
            defer delete(decompressed)
            if nil ==
               &success_by_method_error_bound_and_file[method][file_name] {
                success_by_method_error_bound_and_file[method][file_name] =
                    make(map[f64]tersets.Error)
            }
            map_insert(
                &success_by_method_error_bound_and_file[method][file_name],
                error_bound,
                error,
            )
            if error != .No_Error {
                continue
            }
            per_file_and_err_bound_analysis(
                method,
                inputs,
                file_name,
                error_bound,
                compressed,
                decompressed,
            )
        }
    }
    fmt.printfln("tidx %v done", thread_idx)
    sync.barrier_wait(&thread_barrier)
    if thread_idx == 0 {
        fmt.printf("done: file %v\n", file_name)
    }
}

open_file :: proc(
    name: string,
    flags := os.O_WRONLY | os.O_CREATE,
) -> os.Handle {
    rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

    path := fmt.tprintf("%s/%s.bin", data_path, name)
    if name[0] == '/' {
        // already fully qualified path
        path = name
    }
    handle, err := os.open(path, flags, 0o777)
    assert(err == nil)
    return handle
}

write_f64 :: proc(f: os.Handle, data: []f64) {
    raws := rt.Raw_Slice {
            data = raw_data(data),
            len  = len(data) * size_of(f64),
        }
    raw := transmute([]u8)raws
    write_u8(f, raw)
}

write_u8 :: proc(f: os.Handle, raw: []u8) {
    start, err := os.write(f, raw)
    assert(err == nil)
    for start < len(raw) {
        n, werr := os.write(f, raw[start:])
        assert(werr == nil)
        start += n
    }
}

write :: proc {
    write_f64,
    write_u8,
}

sort_parallel :: proc(ks: []f64, vs: []f64) {
    assert(len(ks) == len(vs))
    if len(ks) <= 1 {
        return
    }

    // find smallest
    i_min := 0
    for k, i in ks {
        if k < ks[i_min] {
            i_min = i
        }
    }

    // swap smallest to start of array
    k_tmp := ks[i_min]
    v_tmp := vs[i_min]
    ks[i_min] = ks[0]
    vs[i_min] = vs[0]
    ks[0] = k_tmp
    vs[0] = v_tmp

    sort_parallel(ks[1:], vs[1:])
}

main :: proc() {
    results, err := make([dynamic]File_Record)
    assert(err == nil)
    defer delete(results)

    by_error_bound = make(map[f64][dynamic]File_Record)
    by_compression_ratio = make(map[f64][dynamic]File_Record)
    by_file = make(map[string][dynamic]File_Record)
    for method in TerseTS_Method {
        by_method_and_file[method] = make(map[string][dynamic]File_Record)
        success_by_method_error_bound_and_file[method] = make(
            map[string]map[f64]tersets.Error,
        )
    }

    timings_file_open()

    thread_idx = 0
    Thread_Args :: struct {
        dir_contents: []os.File_Info,
        idx:          i64,
    }

    thread_proc :: proc(arg: rawptr) {
        targs := transmute(^Thread_Args)arg
        thread_idx = targs.idx

        // go and try to find all the input files, and process them
        for file in targs.dir_contents {
            switch filepath.ext(file.fullpath) {
            case ".f64":
                fallthrough
            case ".f32":
                if filepath.stem(file.fullpath) == "miranda3d" {
                    // HACK: this causes me to run out of RAM
                    continue
                }

                per_file(file.fullpath)
            case:
                continue
            }
        }
    }

    {
        rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
        targs := Thread_Args {
            dir_contents = utils.ls(
                input_data_dir,
                allocator = context.temp_allocator,
            ),
            idx          = 0,
        }

        for file in targs.dir_contents {
            for method in TerseTS_Method {
                success_by_method_error_bound_and_file[method][filepath.stem(file.fullpath)] =
                    make(map[f64]tersets.Error)
            }
        }

        sync.barrier_init(&thread_barrier, thread_count)
        threads: [thread_count]^thread.Thread
        thread_args: [thread_count]Thread_Args
        for i := 1; i < thread_count; i += 1 {
            thread_args[i] = targs
            thread_args[i].idx = transmute(i64)i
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

    timings_file_close()

    do_measurements()
}

do_measurements :: proc() {
    rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
    measurements := make(
        map[string][2][]f64,
        allocator = context.temp_allocator,
    )


    // - averaged avg absolute error by error bound
    {
        i := 0
        count := 0
        for _, _ in by_error_bound {
            count += 1
        }
        err_bs := make([]f64, count, allocator = context.temp_allocator)
        vs := make([]f64, count, allocator = context.temp_allocator)
        for err_b, records in by_error_bound {
            err_bs[i] = err_b
            for r in records {
                vs[i] += r.avg_absolute_error
            }
            vs[i] /= f64(len(records))
            i += 1
        }

        sort_parallel(err_bs, vs)

        measurements["avg_avg_abs_err_vs_err_bound"] = [2][]f64{err_bs, vs}
    }

    // - averaged compression ratio by error bound
    {
        i := 0
        count := 0
        for _, _ in by_error_bound {
            count += 1
        }
        err_bs := make([]f64, count, allocator = context.temp_allocator)
        vs := make([]f64, count, allocator = context.temp_allocator)
        for err_b, records in by_error_bound {
            err_bs[i] = err_b
            for r in records {
                vs[i] += r.compression_ratio
            }
            vs[i] /= f64(len(records))
            i += 1
        }

        sort_parallel(err_bs, vs)

        measurements["avg_compression_ratio_vs_err_bound"] = [2][]f64 {
            err_bs,
            vs,
        }
    }

    // - max absolute error by error bound
    {
        i := 0
        count := 0
        for _, _ in by_error_bound {
            count += 1
        }
        err_bs := make([]f64, count, allocator = context.temp_allocator)
        vs := make([]f64, count, allocator = context.temp_allocator)
        for err_b, records in by_error_bound {
            err_bs[i] = err_b
            vs[i] = records[0].max_absolute_error
            for r in records {
                vs[i] = max(vs[i], r.max_absolute_error)
            }
            i += 1
        }

        sort_parallel(err_bs, vs)
        measurements["max_abs_err_vs_err_bound"] = [2][]f64{err_bs, vs}
    }

    // - averaged avg absolute error by compression ratio
    {
        i := 0
        count := 0
        for _, _ in by_compression_ratio {
            count += 1
        }
        crs := make([]f64, count, allocator = context.temp_allocator)
        vs := make([]f64, count, allocator = context.temp_allocator)
        for cr, records in by_compression_ratio {
            crs[i] = cr
            for r in records {
                vs[i] += r.avg_absolute_error
            }
            vs[i] /= f64(len(records))
            i += 1
        }
        sort_parallel(crs, vs)
        measurements["avg_absolute_error_vs_compression_ratio"] = [2][]f64 {
            crs,
            vs,
        }
    }

    // - max absolute error by compression ratio
    {
        i := 0
        count := 0
        for _, _ in by_compression_ratio { count += 1 }
        crs := make([]f64, count, allocator = context.temp_allocator)
        vs := make([]f64, count, allocator = context.temp_allocator)
        for cr, records in by_compression_ratio {
            crs[i] = cr
            vs[i] = records[0].max_absolute_error
            for r in records {
                vs[i] = max(vs[i], r.max_absolute_error)
            }
            i += 1
        }
        sort_parallel(crs, vs)
        measurements["max_absolute_error_vs_compression_ratio"] = [2][]f64 {
            crs,
            vs,
        }
    }

    // - averaged mean square error by compression ratio
    // FIXME I'm pretty sure this is very very wrong to do to my data
    {
        i := 0
        count := 0
        for _, _ in by_compression_ratio { count += 1 }
        crs := make([]f64, count, allocator = context.temp_allocator)
        vs := make([]f64, count, allocator = context.temp_allocator)
        for cr, records in by_compression_ratio {
            crs[i] = cr
            for r in records {
                vs[i] += r.mean_square_error
            }
            vs[i] /= f64(len(records))
            i += 1
        }
        sort_parallel(crs, vs)
        measurements["avg_mse_vs_compression_ratio"] = [2][]f64{crs, vs}
    }

    // actual error (once avg, once max) vs. compression ratio, per-file
    {     // create folder for the results
        rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
        out_path := tprintf("%v/%v", data_path, "per_dataset")
        utils.mkdir(out_path)

        for dataset_name, dataset_records in by_file {
            rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
            avg_by_cr := make(map[f64]f64, allocator = context.temp_allocator)
            max_by_cr := make(map[f64]f64, allocator = context.temp_allocator)
            count_by_cr := make(
                map[f64]int,
                allocator = context.temp_allocator,
            )
            for record in dataset_records {
                // generate actual error (once avg, once max) vs. compression ratio
                count_by_cr[record.compression_ratio] += 1
                maximum := max(
                    max_by_cr[record.compression_ratio],
                    record.max_absolute_error,
                )
                max_by_cr[record.compression_ratio] = maximum

                avg_by_cr[record.compression_ratio] +=
                    record.avg_absolute_error
            }

            for k, v in count_by_cr {
                avg_by_cr[k] /= f64(v)
            }

            out_stem := tprintf("%v/%v", out_path, dataset_name)

            {
                avg_file := open_file(
                    tprintf("%v_avg_err_by_cr_avg.bin", out_stem),
                )
                defer os.close(avg_file)
                cr_file := open_file(
                    tprintf("%v_avg_err_by_cr_cr_.bin", out_stem),
                )
                defer os.close(cr_file)

                // sort averages/crs into two parallel arrays
                avgs := make(
                    []f64,
                    len(avg_by_cr),
                    allocator = context.temp_allocator,
                )
                crs := make(
                    []f64,
                    len(avg_by_cr),
                    allocator = context.temp_allocator,
                )
                {
                    i := 0
                    for k, v in avg_by_cr {
                        avgs[i] = v
                        crs[i] = k
                        i += 1
                    }
                }
                sort_parallel(crs, avgs)

                write_f64(cr_file, crs)
                write_f64(avg_file, avgs)
            }

            {
                max_file := open_file(
                    tprintf("%v_max_err_by_cr_me.bin", out_stem),
                )
                defer os.close(max_file)
                cr_file := open_file(
                    tprintf("%v_max_err_by_cr_cr.bin", out_stem),
                )
                defer os.close(cr_file)

                // sort maxs/crs into two parallel arrays
                maxs := make(
                    []f64,
                    len(max_by_cr),
                    allocator = context.temp_allocator,
                )
                crs := make(
                    []f64,
                    len(max_by_cr),
                    allocator = context.temp_allocator,
                )
                {
                    i := 0
                    for k, v in max_by_cr {
                        maxs[i] = v
                        crs[i] = k
                        i += 1
                    }
                }
                sort_parallel(crs, maxs)

                write_f64(cr_file, crs)
                write_f64(max_file, maxs)
            }
        }
    }

    // TODO: process success_by_method_error_bound_and_file into plottable format
    // TODO: process by_method_and_file into scatterplottable format on a per-method basis
    // actual error (once avg, once max) vs. compression ratio, per-method/one-point-per-file
    {     // create folder for the results
        rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
        out_path := tprintf("%v/%v", data_path, "per_method")
        utils.mkdir(out_path)

        for m in TerseTS_Method {
            out_stem := tprintf("%v/%v", out_path, m)
            avg_file := open_file(
                tprintf("%v_avg_err_by_cr_avg.bin", out_stem),
            )
            defer os.close(avg_file)
            avg_cr_file := open_file(
                tprintf("%v_avg_err_by_cr_cr.bin", out_stem),
            )
            defer os.close(avg_cr_file)
            max_file := open_file(
                tprintf("%v_max_err_by_cr_max.bin", out_stem),
            )
            defer os.close(max_file)
            max_cr_file := open_file(
                tprintf("%v_max_err_by_cr_cr.bin", out_stem),
            )
            defer os.close(max_cr_file)
            for dataset_name, dataset_records in by_method_and_file[m] {
                rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
                avg_by_cr := make(
                    map[f64]f64,
                    allocator = context.temp_allocator,
                )
                max_by_cr := make(
                    map[f64]f64,
                    allocator = context.temp_allocator,
                )
                count_by_cr := make(
                    map[f64]int,
                    allocator = context.temp_allocator,
                )
                for record in dataset_records {
                    // generate actual error (once avg, once max) vs. compression ratio
                    count_by_cr[record.compression_ratio] += 1
                    maximum := max(
                        max_by_cr[record.compression_ratio],
                        record.max_absolute_error,
                    )
                    max_by_cr[record.compression_ratio] = maximum

                    avg_by_cr[record.compression_ratio] +=
                        record.avg_absolute_error
                }

                for k, v in count_by_cr {
                    avg_by_cr[k] /= f64(v)
                }

                {
                    // sort averages/crs into two parallel arrays
                    avgs := make(
                        []f64,
                        len(avg_by_cr),
                        allocator = context.temp_allocator,
                    )
                    crs := make(
                        []f64,
                        len(avg_by_cr),
                        allocator = context.temp_allocator,
                    )
                    {
                        i := 0
                        for k, v in avg_by_cr {
                            avgs[i] = v
                            crs[i] = k
                            i += 1
                        }
                    }
                    sort_parallel(crs, avgs)

                    write_f64(avg_cr_file, crs)
                    write_f64(avg_file, avgs)
                }

                {
                    // sort maxs/crs into two parallel arrays
                    maxs := make(
                        []f64,
                        len(max_by_cr),
                        allocator = context.temp_allocator,
                    )
                    crs := make(
                        []f64,
                        len(max_by_cr),
                        allocator = context.temp_allocator,
                    )
                    {
                        i := 0
                        for k, v in max_by_cr {
                            maxs[i] = v
                            crs[i] = k
                            i += 1
                        }
                    }
                    sort_parallel(crs, maxs)

                    write_f64(max_cr_file, crs)
                    write_f64(max_file, maxs)
                }
            }
        }
    }

    for data_name, data in measurements {
        rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
        fy := open_file(tprintf("%s.y", data_name))
        defer os.close(fy)
        fx := open_file(tprintf("%s.x", data_name))
        defer os.close(fx)

        write(fx, data.x)
        write(fy, data.y)
    }
}

