package utils

import rt "base:runtime"

import fmt "core:fmt"
import os "core:os"
import strings "core:strings"

import linux "core:sys/linux"

pwd :: proc(allocator := context.allocator) -> string {
    return os.get_current_directory(allocator)
}

cd :: proc(path: string, loc := #caller_location) {
    err := os.set_current_directory(path)
    assert(err == nil, loc = loc)
}

cp :: proc(src: string, dest: string) {
    spawn_and_wait("cp", []string{"-f", src, dest})
}

ls :: proc(
    path: string,
    allocator := context.allocator,
) -> (
    finfos: []os.File_Info,
) {
    assert(os.is_dir_path(path))

    handle, err := os.open(path)
    assert(err == nil)
    defer os.close(handle)

    finfos, err = os.read_dir(handle, 4096, allocator = allocator)
    assert(err == nil)
    return
}

spawn :: proc(path: string, args: []string) -> os.Pid {
    pid, err := os.fork()
    if pid == 0 {
        // child
        exec_err := os.execvp(path, args)

        // should be unreachable (unless execve(2) fails)
        fmt.eprintln("failed to exec")
        os.exit(1)
    } else if pid < 0 {
        fmt.eprintln("failed to fork, got errno", err)
        os.exit(1)
    }

    // parent
    return pid
}

wait :: proc(pid: os.Pid) -> (status: u32 = 0xFFFF) {
    wpid, werr := linux.wait4(linux.Pid(pid), &status, {}, nil)
    if werr != .NONE {
        os.exit(1)
    }
    return
}

spawn_and_wait :: proc(
    path: string,
    args: []string,
) -> (
    status: u32 = 0xFFFF,
) {
    pid := spawn(path, args)
    status = wait(pid)
    if status != 0 {
        fmt.eprintf(
            "failed to run %s %v: got exit code %v\n",
            path,
            args,
            status,
        )
        os.exit(int(status))
    }
    return
}

scp :: proc(args: []string) {
    spawn_and_wait("scp", args)
}

mkdir :: proc(path: string) {
    os.make_directory(path, 0o777)
}

rm :: proc(path: string) {
    err := os.remove(path)
    assert(err == nil)
}

file_size :: proc(path: string) -> int {
    h, err := os.open(path)
    assert(
        err == os.ERROR_NONE,
        message = fmt.tprintf(
            "failed to open file at %v to get it's size: error %v",
            path,
            err,
        ),
    )
    defer os.close(h)
    size, fserr := os.file_size(h)
    assert(
        fserr == os.ERROR_NONE,
        message = fmt.tprintf(
            "failed to get file size of file at %v: error %v",
            path,
            fserr,
        ),
    )
    return int(size)
}

