package main

import rt "base:runtime"

import fmt "core:fmt"
import os "core:os"

import utils "../utils"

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
        ext := f.fullpath[len(f.fullpath) - len(".analyzed.csv"):]
        if ext[0] == '.' { ext = ext[1:] }
        if ext != "analyzed.csv" {
            continue
        }

        // exclude datasets that have NaNs in them
        if f.name[:len("h3d_temp")] == "h3d_temp" {
            continue
        }
        if f.name[:len("spitzer_irac")] == "spitzer_irac" {
            continue
        }
        append(&filtered_dir_contents, &f)
    }

    have_header: bool = false
    header: string

    for i := 0; i < len(filtered_dir_contents); i += 1 {
        rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
        file := filtered_dir_contents[i]
        contents, contents_ok := os.read_entire_file_from_filename(
            file.fullpath,
            allocator = context.temp_allocator,
        )
        assert(contents_ok)
        hdr, data := until_string(transmute(string)contents, "\n")

        // copy header
        if !have_header {
            header_arr := make([]u8, len(hdr) + 1)
            for r, i in transmute([]u8)hdr {
                header_arr[i] = r
            }
            header_arr[len(hdr)] = '\n'
            header = transmute(string)header_arr
            have_header = true
        }

        // copy data
        datastr: []u8
        if data[len(data) - 1] != '\n' {
            // copy and add newline
            datastr = make([]u8, len(data) + 1)
            for r, i in transmute([]u8)data {
                datastr[i] = r
            }
            datastr[len(data)] = '\n'
        } else {
            datastr = make([]u8, len(data))
            for r, i in transmute([]u8)data {
                datastr[i] = r
            }
        }
        append(&output_lines, transmute(string)datastr)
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

    // TODO: for further processing, I need to probably get rid of all duplicate rle entries
    // TODO: also need to sort by the following (separately, in order):
    // filename
    // method
    // multiplier/error bound
    //
    // while separately noting which had errors as well
    // and the entire thing needs to be output as formatted LaTeX
    //
    // TODO: I also need to create a Tikz flowchart that shows what order I ran the programs in
    // TODO TODO TODO run experiments multiple times, then extract min/max/avg of all runs for time compress/decompress, and mem use compress/decompress
}

