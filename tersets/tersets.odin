package tersets

foreign import tersets_native "libtersets.so.0"

Method :: enum u8 {
    Poor_Mans_Compression_Midrange = 0,
    Poor_Mans_Compression_Mean     = 1,
    Swing_Filter                   = 2,
    Swing_Filter_Disconnected      = 3,
    Slide_Filter                   = 4,
    Sim_Piece                      = 5,
    Piecewise_Constant_Histogram   = 6,
    Piecewise_Linear_Histogram     = 7,
    ABC_Linear_Approximation       = 8,
    Visvalingam_Whyatt             = 9,
    Sliding_Window                 = 10,
    Bottom_Up                      = 11,
    Mix_Piece                      = 12,
    Bit_Packed_Quantization        = 13,
    Run_Length_Encoding            = 14,
    Non_Linear_Approximation       = 15,
    Serf_Qt                        = 16,
}

Error :: enum i32 {
    No_Error                = 0,
    Unknown_Method          = 1,
    Empty_Input             = 2,
    Unsupported_Error_Bound = 3,
    Incorrect_Input         = 4,
    Out_Of_Memory           = 5,
    Item_Not_Found          = 6,
    Empty_Convex_Hull       = 7,
    Cannot_Quantize_Value   = 8,
}

Configuration :: struct {
    method:      Method,
    error_bound: f32,
}

Compressed :: struct {
    data: [^]u8,
    len:  uint,
}

Uncompressed :: struct {
    data: [^]f64,
    len:  uint,
}

foreign tersets_native {
    @(link_name = "compress")
    compress_native :: proc "c" (uncompressed: Uncompressed, compressed: ^Compressed, config: Configuration) -> Error ---
    @(link_name = "decompress")
    decompress_native :: proc "c" (compressed: Compressed, decompressed: ^Uncompressed) -> Error ---
    @(link_name = "freeCompressedValues")
    free_compressed :: proc "c" (compressed: ^Compressed) ---
    @(link_name = "freeUncompressedValues")
    free_uncompressed :: proc "c" (uncompressed: ^Uncompressed) ---
}

compress :: proc(
    uncompressed: []f64,
    method: Method,
    error_bound: f64,
) -> (
    compressed: []u8,
    error: Error,
) {
    u := Uncompressed {
        data = raw_data(uncompressed),
        len  = len(uncompressed),
    }
    c: Compressed
    error = compress_native(
        u,
        &c,
        Configuration{method = method, error_bound = f32(error_bound)},
    )
    if error != .No_Error {
        return
    }

    compressed = make([]u8, c.len)
    for i: uint = 0; i < c.len; i += 1 {
        compressed[i] = c.data[i]
    }
    free_compressed(&c)

    return
}

decompress :: proc(compressed: []u8) -> (decompressed: []f64, error: Error) {
    c := Compressed {
        data = raw_data(compressed),
        len  = len(compressed),
    }
    d: Uncompressed
    error = decompress_native(c, &d)
    if error != .No_Error {
        return
    }
    decompressed = make([]f64, d.len)
    for i: uint = 0; i < d.len; i += 1 {
        decompressed[i] = d.data[i]
    }
    free_uncompressed(&d)
    return
}

// TODO: bridge from Odin's allocators to Zig's allocators and provide a decently usable Odin API for TerseTS so I don't have to keep using the honestly kinda busted C API

