all: run

LD_LIBRARY_PATH?=

clean:
	rm -f test

build: clean
	clang -std=gnu11 -Wall -lm -L. -ltersets_arm_rp3a0 -o test main.c

run:
	LD_LIBRARY_PATH="/home/sio:${LD_LIBRARY_PATH}" ./test

debug: build
	LD_LIBRARY_PATH="/home/sio:${LD_LIBRARY_PATH}" gdb ./test

