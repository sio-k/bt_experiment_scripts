package main

import rt "base:runtime"

import fmt "core:fmt"
import math "core:math"
import os "core:os"

import utils "../utils"

output_lines: [dynamic]string
output_csv_path: string
input_path: string
output_handle: os.Handle
write_to_out :: proc(str: string) {
    assert(
        utils.write_string(output_handle, str),
        message = fmt.tprintf(
            "failed to write to file at %v\n\tstr: %v\n",
            output_csv_path,
            str,
        ),
    )
}

main :: proc() {
    if len(os.args) != 3 {
        fmt.printfln(
            "USAGE: %s /path/to/folder /path/to/output.csv",
            os.args[0],
        )
        return
    }

    input_path = os.args[1]
    output_csv_path = os.args[2]

    output_lines = make([dynamic]string)

    original_dir_contents := utils.ls(
        input_path,
        allocator = context.temp_allocator,
    )
    filtered_dir_contents := make(
        [dynamic]^os.File_Info,
        allocator = context.temp_allocator,
    )

    // filter dir contents to get rid of everything ending in .csv and .de*
    for &f in original_dir_contents {
        ext := f.fullpath[len(f.fullpath) - len(".f64"):]
        if ext[0] == '.' { ext = ext[1:] }
        if ext != "f32" && ext != "f64" {
            continue
        }
        append(&filtered_dir_contents, &f)
    }

    header := "filename,index,value,hex value\n"

    for file in filtered_dir_contents {
        rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
        contentsu8, contents_ok := os.read_entire_file_from_filename(
            file.fullpath,
            allocator = context.temp_allocator,
        )
        contents_raw := rt.Raw_Slice {
            data = raw_data(contentsu8),
            len  = len(contentsu8) / size_of(f64),
        }
        contents := transmute([]f64)contents_raw
        for i := 0; i < len(contents); i += 1 {
            x := contents[i]
            if math.is_nan(x) {
                append(
                    &output_lines,
                    fmt.aprintf(
                        "%v,%v,%v,%x\n",
                        file.name,
                        i,
                        x,
                        transmute(u64)x,
                    ),
                )
            }
        }
        fmt.printfln("FILE %v DONE", file.name)
    }

    // write out collected csv lines

    {
        output_handle_open_err: os.Error
        output_handle, output_handle_open_err = os.open(
            output_csv_path,
            os.O_WRONLY | os.O_CREATE,
            0o777,
        )
        if output_handle_open_err != nil {
            fmt.eprintfln(
                "failed to open output csv file at path %v, got error %v",
                output_csv_path,
                output_handle_open_err,
            )
            assert(false)
        }
    }

    write_to_out(header)

    for line in output_lines {
        write_to_out(line)
    }
}

