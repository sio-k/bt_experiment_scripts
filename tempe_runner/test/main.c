#include "tersets.h"

#include <assert.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <time.h>
#include <sys/resource.h>

typedef uint64_t u64;

int argc = 0;
char** argv = NULL;
#define INPUT_FILE_IDX 1
#define OUTPUT_COMPRESSED_IDX 2
#define OUTPUT_DECOMPRESSED_IDX 3
#define METHOD_NAME_IDX 4
#define METHOD_ARGS_IDX 5
#define MEASUREMENTS_FILE_IDX 6

void usage (void) {
	fprintf(stderr, "USAGE: %s input-file-name output-compressed output-decompressed method-name method-args measurement-file-name\n", argv[0]);
	fprintf(stderr, "got args:\n");
	for (int i = 0; i < argc; i += 1) {
		fprintf(stderr, "%s\n", argv[i]);
	}
	exit(EXIT_FAILURE);
}

uint32_t from_method_name (void) {
	char const* name = argv[METHOD_NAME_IDX];
	if (name[0] == '.') {
		name++; // skip leading . if present
	}

#define CMP(n1, n2, res) else if (0 == strcasecmp(n1, name) || 0 == strcasecmp(n2, name)) { return res; }

	if (0) {}
	CMP("poor_mans_compression_midrange", "poormanscompressionmidrange", PoorMansCompressionMidrange)
	CMP("poor_mans_compression_mean", "poormanscompressionmean", PoorMansCompressionMean)
	CMP("swing_filter", "swingfilter", SwingFilter)
	CMP("swing_filter_disconnected", "swingfilterdisconnected", SwingFilterDisconnected)
	CMP("slide_filter", "slidefilter", SlideFilter)
	CMP("sim_piece", "simpiece", SimPiece)
	CMP("piecewise_constant_histogram", "piecewiseconstanthistogram", PiecewiseConstantHistogram)
	CMP("piecewise_linear_histogram", "piecewiselinearhistogram", PiecewiseLinearHistogram)
	CMP("abc_linear_approximation", "abclinearapproximation", ABCLinearApproximation)
	CMP("visvalingam_whyatt", "visvalingamwhyatt", VisvalingamWhyatt)
	CMP("sliding_window", "slidingwindow", SlidingWindow)
	CMP("bottom_up", "bottomup", BottomUp)
	CMP("mix_piece", "mixpiece", MixPiece)
	CMP("bit_packed_quantization", "bitpackedquantization", BitPackedQuantization)
	CMP("run_length_encoding", "runlengthencoding", RunLengthEncoding)
	CMP("non_linear_approximation", "nonlinearapproximation", NonLinearApproximation)
	CMP("serf_qt", "serfqt", SerfQT)
	else {
		fprintf(stderr, "don't know how to translate method name %s\n", name);
		exit(EXIT_FAILURE);
	}

#undef CMP
}

double* read_inputs (long* total_count) {
	FILE* f = fopen(argv[INPUT_FILE_IDX], "r");
	if (!f) {
		fprintf(stderr, "failed to open inputs file at %s for reading, errno %s\n", argv[INPUT_FILE_IDX], strerror(errno));
		exit(EXIT_FAILURE);
	}

	fseek(f, SEEK_SET, SEEK_END);
	long size = ftell(f);
	assert(size > 0);
	rewind(f);

	if (size % 8 != 0) {
		fprintf(stderr, "size %% 8 == %ld, should be 0 (size is %ld)\ncontinuing...\n", size % 8, size);
	}
	// round up to nearest 8 bytes
	*total_count = (size + 7) & -8;
	*total_count /= sizeof(double);

	double* result = calloc(sizeof(double), *total_count);
	if (!result) {
		perror("failed to allocate space for input");
		exit(EXIT_FAILURE);
	}
	ssize_t count = 0;
	while (count < *total_count) {
		ssize_t current_count = fread(result + count, sizeof(double), *total_count - count, f);
		if (current_count > 0) {
			count += current_count;
		} else if (current_count <= 0 && feof(f)) {
			// EOF
			break;
		} else { // current_count <= 0 && ferror(f)
			perror("failed to read bytes from file");
			exit(EXIT_FAILURE);
		}
	}

	fclose(f);
	return result;
}

void write_compressed (uint8_t* compressed, size_t total_count) {
	FILE*f = fopen(argv[OUTPUT_COMPRESSED_IDX], "w");
	if (!f) {
		perror("failed to open compressed outputs file or writing");
		exit(EXIT_FAILURE);
	}

	fwrite(compressed, 1, total_count, f);
	fclose(f);
}

void write_decompressed (double* decompressed, size_t total_count) {
	FILE*f = fopen(argv[OUTPUT_DECOMPRESSED_IDX], "w");
	if (!f) {
		perror("failed to open decompressed outputs file for writing");
		exit(EXIT_FAILURE);
	}

	fwrite(decompressed, sizeof(double), total_count, f);
	fclose(f);
}

void write_out_measurements (
	uint32_t error_compress,
	uint32_t error_decompress,
	double seconds_compress,
	double seconds_decompress,
	size_t mem_used_compress,
	size_t mem_used_decompress
)
{
	FILE* f = fopen(argv[MEASUREMENTS_FILE_IDX], "w");
	if (!f) {
		perror("failed to open measurements file for writing");
		exit(EXIT_FAILURE);
	}
	fprintf(f, "error code compress, error code decompress, seconds compress, seconds decompress, max. mem used (kbytes) compress,max mem used (kbytes) decompress\n");
	fprintf(f, "%u, %u, %f, %f, %lu, %lu", error_compress, error_decompress, seconds_compress, seconds_decompress, mem_used_compress, mem_used_decompress);
	fclose(f);
}

struct timespec now(void) {
	struct timespec rv = {};
	if (0 != clock_gettime(CLOCK_MONOTONIC, &rv)) {
		perror("clock_gettime(2) error");
		exit(EXIT_FAILURE);
	}
	return rv;
}

double duration_sec(struct timespec start, struct timespec end) {
	u64 start_usec = (((u64) start.tv_sec) * 1000000ULL) + (((u64)start.tv_nsec) / 1000ULL);
	u64 end_usec = (((u64) end.tv_sec) * 1000000ULL) + (((u64) end.tv_nsec) / 1000ULL);
	assert(end_usec >= start_usec);
	u64 duration_usec = end_usec - start_usec;
	double seconds = duration_usec;
	seconds /= 1000000.0;
	return seconds;
}

int main (int _argc, char** _argv) {
	argc = _argc;
	argv = _argv;

	if (argc != 7) {
		fprintf(stderr, "wrong number of arguments\n");
		usage();
	}

	uint32_t method = from_method_name();

	long input_count = 0;
	double* inputs = read_inputs(&input_count);

	struct CompressedValues v = {};
	struct UncompressedValues uv = {
		.data = inputs,
		.len = (size_t) input_count
	};

	struct timespec start_compress = now();
	uint32_t err_compress = compress(uv, &v, method, argv[METHOD_ARGS_IDX]); //"{ \"abs_error_bound\": 0.01 }");
	struct timespec end_compress = now();
	struct rusage usage_compress = {};
	getrusage(RUSAGE_SELF, &usage_compress);
	printf("compressed %lu bytes down to %lu bytes, with error %u\n", uv.len, v.len, err_compress);

	write_compressed(v.data, v.len);

	double seconds_compress = duration_sec(start_compress, end_compress);
	size_t mem_used_compress = (size_t) usage_compress.ru_maxrss;

	struct UncompressedValues vuv = {};
	struct timespec start_decompress = now();
	uint32_t err_decompress = decompress(v, &vuv);
	struct timespec end_decompress = now();
	struct rusage usage_decompress = {};
	getrusage(RUSAGE_SELF, &usage_decompress);
	printf("decompressed with error %u\n", err_decompress);

	double seconds_decompress = duration_sec(start_decompress, end_decompress);
	size_t mem_used_decompress = (size_t) usage_decompress.ru_maxrss;

	write_out_measurements(
		err_compress, err_decompress,
		seconds_compress, seconds_decompress,
		mem_used_compress, mem_used_decompress
	);

	write_decompressed(vuv.data, vuv.len);

	freeUncompressedValues(&vuv);
	freeCompressedValues(&v);
	free(inputs);
	return 0;
}
