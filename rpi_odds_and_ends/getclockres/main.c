#include <assert.h>
#include <stdio.h>
#include <time.h>

int main (void) {
    struct timespec resolution = {};
    int result = clock_getres(CLOCK_MONOTONIC, &resolution);
    assert(result == 0);

    printf("clock resolution: %ld seconds, %ld nanoseconds\n", resolution.tv_sec, resolution.tv_nsec);
    return 0;
}