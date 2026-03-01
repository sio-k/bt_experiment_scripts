package main

import rt "base:runtime"

import "core:fmt"
import "core:os"
import "core:path/filepath"

import "../utils"

// read at most count elements of type T from file at path
read_file :: proc($T: typeid, count: int, path: string) -> (output: []T) {
    output = make([]T, count)
    infile := open_file(path, os.O_RDONLY)
    defer os.close(infile)
    successful_elem_count := 0
    for i := 0; i < len(output); i += 1 {
        v, v_ok := utils.read_from_file(T, infile)
        if !v_ok {
            break
        }
        output[i] = v
        successful_elem_count += 1
    }

    output_raw := rt.Raw_Slice {
        data = raw_data(output),
        len  = successful_elem_count,
    }

    output = transmute([]T)output_raw

    return
}

open_file :: proc(
    path: string,
    flags := os.O_WRONLY | os.O_CREATE,
) -> (
    f: os.Handle,
) {
    rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
    handle, err := os.open(path, flags, 0o777)
    assert(err == nil)
    return handle
}


main :: proc() {
    for input in os.args[1:] {
        format := filepath.ext(input)
        switch format[1:] {
        case "f32":
            // read first 16M of input file
            infile := read_file(f32, 16 * rt.Megabyte / size_of(f32), input)
            mi := infile[0]
            ma := infile[0]
            for x in infile {
                mi = min(mi, x)
                ma = max(ma, x)
            }
            fmt.printfln("file %v value range %v", input, f64(ma) - f64(mi))

        case "f64":
            infile := read_file(f64, 16 * rt.Megabyte / size_of(f64), input)
            mi := infile[0]
            ma := infile[0]
            for x in infile {
                mi = min(mi, x)
                ma = max(ma, x)
            }
            fmt.printfln("file %v value range %v", input, ma - mi)

        case:
            assert(format == "f64" || format == "f32")
        }
    }
}

