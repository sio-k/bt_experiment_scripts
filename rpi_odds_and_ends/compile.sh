#!/bin/sh

clang -O0 -g3 -std=gnu11 -mcpu=native -march=native -lm -o main "$@"
