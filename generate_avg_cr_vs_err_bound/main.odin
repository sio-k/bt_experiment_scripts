package main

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

infile: os.Handle
outfile_cr: os.Handle
outfile_errb: os.Handle

read_record :: proc() -> (record: File_Record, ok: bool = true) {
    buf := rt.Raw_Slice {
        data = &record,
        len  = size_of(File_Record),
    }
    count, err := os.read(infile, transmute([]u8)buf)
		if err != nil || count != size_of(File_Record) {
        ok = false
    }
    return
}

write_f64 :: proc(handle: os.Handle, v: f64) {
    v := v
		buf := rt.Raw_Slice {
        data = &v,
        len  = size_of(f64),
    }
    os.write(handle, transmute([]u8)buf)
}

data_path :: "/home/sio/uni/scratch/bt"

open_file :: proc(
				  name: string,
				  flags := os.O_WRONLY | os.O_CREATE,
				  ) -> os.Handle {
    rt.DEFAULT_TEMP_ALLOCATOR_TEMP_GUARD()
		
		path := fmt.tprintf("%s/%s.bin", data_path, name)
		handle, err := os.open(path, flags, 0o777)
		assert(err == nil)
		return handle
}

main :: proc() {
    infile = open_file("records", os.O_RDONLY)
		defer os.close(infile)
		
		outfile_cr = open_file("avg_cr_vs_err_bound_cr")
		defer os.close(outfile_cr)
		
		outfile_errb = open_file("avg_cr_vs_err_bound_errb")
		defer os.close(outfile_errb)
		
		// compression ratio data indexed by error bound
		crm := make(map[f64][dynamic]f64)
		for i := 1; i < 10; i += 1 {
        error_bound := f64(1) / (f64(i) * f64(10))
			arr, arr_err := make([dynamic]f64)
			assert(arr_err == nil)
			map_insert(&crm, error_bound, arr)
    }
	
    for record, record_ok := read_record();
	record_ok;
	record, record_ok = read_record() {
        append(&crm[record.error_bound], record.compression_ratio)
    }
	
    for i := 1; i < 10; i += 1 {
        error_bound := f64(1) / (f64(i) * f64(10))
			arr := crm[error_bound]
			avg := 0.0
			for v in arr {
            avg += v
        }
        avg /= f64(len(arr) * size_of(f64))
			write_f64(outfile_errb, error_bound)
			write_f64(outfile_cr, avg)
    }
}

