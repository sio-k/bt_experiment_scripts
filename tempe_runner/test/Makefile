all: run

LD_LIBRARY_PATH?=

clean:
	rm -f test

build: clean
	zig cc -std=gnu11 -Wall -L. -lm -ltersets -o test main.c

run:
	LD_LIBRARY_PATH="$(shell pwd):${LD_LIBRARY_PATH}" ./test

debug: build
	LD_LIBRARY_PATH="$(shell pwd):${LD_LIBRARY_PATH}" gdb ./test

