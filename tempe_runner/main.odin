package main

import "../tersets"
import "../utils"

import rt "base:runtime"

import "core:fmt"
import "core:os"
import "core:path/filepath"
import "core:strconv"

input_dir :: "/kekswolke/bt/experiment_data/16M"
//output_dir :: "/kekswolke/bt/experiment_data/16M/results/tempe"
output_dir :: "/hdda/scratch/16M/results/tempe"

results_path :: proc(
    method: tersets.Method,
    input_path: string,
    output_path: string,
    err_bound_pct: f64,
    error_bound: f64,
) -> (
    compressed: string,
    decompressed: string,
    measurements: string,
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
    case:
        assert(false)
    }
    input_name := filepath.base(input_path)
    compressed = tprintf(
        "%s/%s.mul_%v.err_b_%v.%v",
        output_path,
        input_name,
        err_bound_pct,
        error_bound,
        suffix,
    )
    decompressed = tprintf(
        "%s/%s.mul_%v.err_b_%v.de%v",
        output_path,
        input_name,
        err_bound_pct,
        error_bound,
        suffix,
    )

    measurements = tprintf(
        "%s/%s.mul_%v.err_b_%v.%v.csv",
        output_path,
        input_name,
        err_bound_pct,
        error_bound,
        suffix,
    )

    return
}

usage :: proc() {
    fmt.printfln("USAGE: this program accepts no arguments")
}

Params :: struct {
    json:        string,
    error_bound: f64,
}

//tersets_params :: []Params {
//    {"{\\\"abs_error_bound\\\":\\ 0.1}", 0.1},
//    {"{\\\"abs_error_bound\\\":\\ 0.01}", 0.01},
//    {"{\\\"abs_error_bound\\\":\\ 0.001}", 0.001},
//    {"{\\\"abs_error_bound\\\":\\ 0.0001}", 0.0001},
//}

get_file_value_range :: proc(path: string) -> (value_range: f64) {
    raw_file, ok := os.read_entire_file_from_filename(path)
    assert(ok, message = fmt.tprintf("failed to load file at %v", path))
    defer delete(raw_file)
    raw_file_r := rt.Raw_Slice {
        data = raw_data(raw_file),
        len  = len(raw_file) / size_of(f64),
    }
    file_contents := transmute([]f64)raw_file_r
    minimum := file_contents[0]
    maximum := file_contents[0]
    for x in file_contents {
        minimum = min(x, minimum)
        maximum = max(x, maximum)
    }

    value_range = maximum - minimum
    return
}

error_bounds_pct :: []f64 {
    0.01000, // 1%
    0.00100, // 0.1%
    0.00010, // 0.01%
    0.00001, // 0.001%
}

tprintf :: fmt.tprintf
spawn_and_wait :: utils.spawn_and_wait

main :: proc() {
    args := os.args
    if len(args) != 1 {
        usage()
        os.exit(-1)
    }

    // get the list of 32M input files
    input_files := utils.ls(input_dir)

    file_loop: for input_file in input_files {
        // skip all the files that aren't input data for this step
        fp_ext := filepath.ext(input_file.fullpath)
        if fp_ext != ".f32" && fp_ext != ".f64" {
            continue
        }

        fmt.printfln("FILE %v", input_file.name)

        rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()

        value_range := get_file_value_range(input_file.fullpath)

        method_loop: for method in tersets.Method {
            // skip a few methods that we know don't work right for what we're testing
            if method == .Piecewise_Constant_Histogram ||
               method == .Piecewise_Linear_Histogram ||
               method == .Visvalingam_Whyatt ||
               method == .Sliding_Window ||
               method == .ABC_Linear_Approximation ||
               method == .Bottom_Up {
                continue method_loop
            }

            fmt.printfln("\tMETHOD %v", method)

            method_name := fmt.tprintf("%v", method)

            //params_list := tersets_params

            //for params in tersets_params {
            err_bound_loop: for err_bound_pct in error_bounds_pct {
                rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
                error_bound := value_range * err_bound_pct
                json := fmt.tprintf("{{\"abs_error_bound\": %v}}", error_bound)

                if method == .Run_Length_Encoding {
                    error_bound = 0
                    json = "{}"
                }

                //json := params.json
                //error_bound := params.error_bound

                fmt.printf(
                    "\t\tmult %v, error bound %v ...",
                    err_bound_pct,
                    error_bound,
                )

                compressed_path, decompressed_path, measurements_path :=
                    results_path(
                        method,
                        input_file.fullpath,
                        output_dir,
                        err_bound_pct,
                        error_bound,
                    )
                if os.exists(compressed_path) &&
                   os.exists(decompressed_path) &&
                   os.exists(measurements_path) {
                    // check if we have all the output files for this run, and if yes, skip it
                    fmt.printf("[have files] DONE\n")
                    continue err_bound_loop
                }

                comp_name := compressed_path
                decomp_name := decompressed_path

                // run test main
                pid := utils.spawn(
                    "/kekswolke/bt/experiment_scripts/tempe_runner/test/test",
                    []string {
                        input_file.fullpath,
                        comp_name,
                        decomp_name,
                        method_name,
                        json,
                        measurements_path,
                    },
                )
                status := utils.wait(pid)
                if status != 0 {
                    fmt.printfln(
                        "failed to run test on file %v, comp_name %v, decomp_name %v, method_name %v, json %v, measurements_path %v: status %v",
                        input_file.name,
                        comp_name,
                        decomp_name,
                        method_name,
                        json,
                        measurements_path,
                        status,
                    )
                    file_contents := "ERROR,ERROR,ERROR,ERROR,ERROR,ERROR\n-1,-1,+inf,+inf,NaN,NaN\n"
                    os.write_entire_file(
                        measurements_path,
                        transmute([]u8)file_contents,
                    )
                    spawn_and_wait(
                        "rm",
                        []string{"-f", compressed_path, decompressed_path},
                    )
                    spawn_and_wait(
                        "touch",
                        []string{compressed_path, decompressed_path},
                    )
                }

                fmt.printf("DONE\n")

                if method == .Run_Length_Encoding {
                    break err_bound_loop
                }
            }
        }

        fmt.printfln("FILE %v DONE", input_file.name)
    }

    // compress original 32-bit and 64-bit float files using LZ4 and XZ
    for input_file in input_files {
        // skip non-original files
        if filepath.ext(input_file.fullpath) != ".orig" {
            continue
        }

        rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
        input_path := input_file.fullpath

        results_path_lz4xz :: proc(
            input_path: string,
            output_path: string,
            suffix: string,
        ) -> (
            compressed: string,
            measurements: string,
        ) {
            input_name := filepath.base(input_path)
            compressed = tprintf(
                "%s/%s.%v.%v",
                output_path,
                input_name,
                "0.0",
                suffix,
            )

            measurements = tprintf(
                "%s/%s.%v.%v.csv",
                output_path,
                input_name,
                "0.0",
                suffix,
            )
            return
        }

        methods := []string{"lz4", "xz"}

        bare_target_path := filepath.base(input_path)

        for method in methods {
            compressed, measurements := results_path_lz4xz(
                input_file.fullpath,
                output_dir,
                method,
            )
            // check if result xz and lz4 exist
            if os.exists(compressed) && os.exists(measurements) {
                continue
            }
            target_comp_path := tprintf("/tmp/%v.%v", bare_target_path, method)
            target_measurements_path := measurements

            timings_local_compress := "/tmp/timings_compress"
            timings_local_decompress := "/tmp/timings_decompress"
            timings_compress_path := timings_local_compress
            timings_decompress_path := timings_local_decompress

            if method == "lz4" {
                spawn_and_wait(
                    "sh",
                    []string {
                        "-c",
                        fmt.tprintf(
                            "%s %s %s %s %s",
                            "/nix/store/mzq8x6g0m1s3fha79k3nwk8dq908v2yn-time-1.9/bin/time -o",
                            timings_compress_path,
                            "-f '%x,%e,%M' -- /nix/store/s0syhfj85p6zr4gz44v8fh59qz9s3dmk-lz4-1.10.0/bin/lz4 -kf",
                            input_path,
                            target_comp_path,
                        ),
                    },
                )
                spawn_and_wait(
                    "sh",
                    []string {
                        "-c",
                        fmt.tprintf(
                            "%s %s %s %s %s",
                            "/nix/store/mzq8x6g0m1s3fha79k3nwk8dq908v2yn-time-1.9/bin/time -o",
                            timings_decompress_path,
                            "-f '%x,%e,%M' -- /nix/store/s0syhfj85p6zr4gz44v8fh59qz9s3dmk-lz4-1.10.0/bin/lz4 -dkf",
                            target_comp_path,
                            "/tmp/out",
                        ),
                    },
                )
            } else if method == "xz" {
                spawn_and_wait("cp", []string{input_file.fullpath, "/tmp/"})
                spawn_and_wait(
                    "sh",
                    []string {
                        "-c",
                        fmt.tprintf(
                            "%s %s %s %s",
                            "/nix/store/mzq8x6g0m1s3fha79k3nwk8dq908v2yn-time-1.9/bin/time -o",
                            timings_compress_path,
                            "-f '%x,%e,%M' -- /nix/store/zys6d102zp171wpwcs08g632886w2qxs-xz-5.8.2-bin/bin/xz -kf",
                            fmt.tprintf("/tmp/%v", bare_target_path),
                        ),
                    },
                )
                spawn_and_wait(
                    "sh",
                    []string {
                        "-c",
                        fmt.tprintf(
                            "%s %s %s %s",
                            "/nix/store/mzq8x6g0m1s3fha79k3nwk8dq908v2yn-time-1.9/bin/time -o",
                            timings_decompress_path,
                            "-f '%x,%e,%M' -- /nix/store/zys6d102zp171wpwcs08g632886w2qxs-xz-5.8.2-bin/bin/xz -dkf",
                            target_comp_path,
                        ),
                    },
                )
                spawn_and_wait("sh", []string{"-c", "rm -f *.f32 *.f64"})
            } else {
                assert(false)
            }

            spawn_and_wait("cp", []string{target_comp_path, compressed})
            spawn_and_wait(
                "sh",
                []string {
                    "-c",
                    fmt.tprintf("%s %s", "rm -f", target_comp_path),
                },
            )

            parse_timings :: proc(
                path: string,
            ) -> (
                error_code: int,
                time_seconds: f64,
                mem_used: int,
            ) {
                contents, ok := os.read_entire_file_from_filename(path)
                assert(ok)
                defer delete(contents)

                get_next_str :: proc(
                    inp: string,
                ) -> (
                    out: string,
                    rest: string,
                ) {
                    inp := inp
                    assert(len(inp) > 0)
                    comma_or_end := 0
                    for idx := 0; idx < len(inp); idx += 1 {
                        c := inp[idx]
                        if c == ',' {
                            comma_or_end = idx
                            break
                        }
                    }
                    assert(comma_or_end > 0 && len(inp) > comma_or_end)
                    out = inp[:comma_or_end]
                    if len(inp) > comma_or_end + 1 {
                        rest = inp[comma_or_end + 1:]
                    }
                    return
                }
                error_code_str, ec_rest := get_next_str(
                    transmute(string)contents,
                )
                time_sec_str, mem_used_str := get_next_str(ec_rest)

                ec, ec_ok := strconv.parse_int(error_code_str)
                //assert(ec_ok)
                error_code = ec

                ts, ts_ok := strconv.parse_f64(time_sec_str)
                //assert(ts_ok)
                time_seconds = ts

                mu, mu_ok := strconv.parse_int(mem_used_str)
                //assert(mu_ok)
                mem_used = mu

                return
            }

            error_code_compress, time_compress_seconds, mem_used_compress :=
                parse_timings(timings_local_compress)
            error_code_decompress, time_decompress_seconds, mem_used_decompress :=
                parse_timings(timings_local_decompress)

            header := "error compress,error decompress,time compress,time decompress,max mem used (kbytes) compress,max mem used (kbytes) decompress"
            file_contents := fmt.tprintf(
                "%v\n%v,%v,%v,%v,%v,%v",
                header,
                error_code_compress,
                error_code_decompress,
                time_compress_seconds,
                time_decompress_seconds,
                mem_used_compress,
                mem_used_decompress,
            )
            os.write_entire_file(measurements, transmute([]u8)file_contents)
        }
    }

    // TODO: need another program to process the results for display (same as baseline, except we just load uncompressed, load compressed, load decompressed, analyze)
}

