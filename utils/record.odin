package utils

import rt "base:runtime"

import fmt "core:fmt"
import os "core:os"

// 64B
File_Record :: struct {
    error_bound:        f64,
    minimum:            f64,
    maximum:            f64,
    compression_ratio:  f64,
    max_absolute_error: f64,
    mean_square_error:  f64,
    avg_absolute_error: f64,
    length:             i64,
}

write_to_file :: proc(x: $T, file: os.Handle) -> (ok := true) {
    x := x
    slice := rt.Raw_Slice {
        data = &x,
        len  = size_of(T),
    }
    n, err := os.write(file, transmute([]u8)slice)
    if err != nil || n != size_of(T) {
        ok = false
    }
    return
}

read_from_file :: proc($T: typeid, file: os.Handle) -> (v: T, ok := true) {
    vlocal: T
    buf := rt.Raw_Slice {
        data = &vlocal,
        len  = size_of(T),
    }
    count, err := os.read(file, transmute([]u8)buf)
    if err != nil || count != size_of(T) {
        ok = false
    } else {
        v = vlocal
    }
    return
}

read_record :: proc(
    infile: os.Handle,
) -> (
    record: File_Record,
    ok: bool = true,
) {
    return read_from_file(File_Record, infile)
}

write_f64 :: proc(handle: os.Handle, v: f64) -> bool {
    return write_to_file(v, handle)
}

read_f64 :: proc(handle: os.Handle) -> (v: f64, ok: bool) {
    v, ok = read_from_file(f64, handle)
    return
}

write_string :: proc(file: os.Handle, str: string) -> (ok := true) {
    n, err := os.write(file, transmute([]u8)str)
    if err != nil || n != len(str) {
        fmt.eprintfln("failed to write to file: get error %v", err)
        ok = false
    }
    return
}

