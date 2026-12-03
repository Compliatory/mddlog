#!/usr/bin/env bash
# Compares Repro.cpp under TSan on one host with three standard libraries (#147):
#   packaged      libc++ from apt.llvm.org, not instrumented;
#   instrumented  libc++/libc++abi/libunwind built here with LLVM_USE_SANITIZER=Thread;
#   libstdcxx     GCC and its libstdc++, the control.
# Nothing is suppressed. A TSan report is a recorded result, not a script failure. The script fails
# when a build fails, the instrumented binary does not load the instrumented runtime, or a run ends
# with a nonzero status without a TSan warning (crash, shadow mapping failure).
#
# Usage: run-comparison.sh <output directory> <work directory>
set -euo pipefail

output="$(mkdir -p "$1" && cd "$1" && pwd)"
# Never mix two runs' evidence.
[[ -z "$(ls -A "$output")" ]] || { echo "output directory is not empty: $output"; exit 1; }
work="$(mkdir -p "$2" && cd "$2" && pwd)"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
tag=llvmorg-21.1.8
runs=10
clang="${CLANGXX:-clang++-21}"
clang_c="${CLANGC:-clang-21}"
gxx="${GXX:-g++}"
export TSAN_OPTIONS=halt_on_error=1

git clone --quiet --depth 1 --branch "$tag" https://github.com/llvm/llvm-project.git "$work/llvm-project"

# The two libc++ variants must differ by instrumentation, not by sources: apt.llvm.org versions
# carry the commit they were built from, which has to be the tag's.
packaged_version="$(dpkg-query -W -f='${Version}' libc++1)"
source_commit="$(git -C "$work/llvm-project" rev-parse HEAD)"
[[ "$packaged_version" == *"+${source_commit:0:12}-"* ]] || {
    echo "packaged libc++ $packaged_version was not built from $tag ($source_commit)"
    exit 1
}
{
    echo "date_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "repro_sha256=$(sha256sum "$here/Repro.cpp" | cut -d' ' -f1)"
    echo "kernel=$(uname -srm)"
    echo "vm_mmap_rnd_bits=$(cat /proc/sys/vm/mmap_rnd_bits)"
    echo "llvm_source_tag=$tag"
    echo "llvm_source_commit=$(git -C "$work/llvm-project" rev-parse HEAD)"
    echo "TSAN_OPTIONS=$TSAN_OPTIONS"
    echo "runs_per_variant=$runs"
    "$clang" --version
    "$gxx" --version
    cmake --version
    dpkg-query -W -f='${Package} ${Version}\n' 'libc++*' 'clang-21' 2>/dev/null || true
} > "$output/environment.txt"

configure=(cmake -G Ninja -S "$work/llvm-project/runtimes" -B "$work/runtimes"
    "-DLLVM_ENABLE_RUNTIMES=libcxx;libcxxabi;libunwind"
    "-DCMAKE_C_COMPILER=$clang_c" "-DCMAKE_CXX_COMPILER=$clang"
    -DCMAKE_BUILD_TYPE=RelWithDebInfo -DLLVM_USE_SANITIZER=Thread
    -DLIBCXX_INCLUDE_TESTS=OFF -DLIBCXX_INCLUDE_BENCHMARKS=OFF -DLIBCXXABI_INCLUDE_TESTS=OFF
    -DLIBUNWIND_INCLUDE_TESTS=OFF)
printf '%q ' "${configure[@]}" > "$output/commands.txt"
echo >> "$output/commands.txt"
"${configure[@]}" > "$work/configure.log" 2>&1 || { cat "$work/configure.log"; exit 1; }
cmake --build "$work/runtimes" --target cxx cxxabi unwind > "$work/build.log" 2>&1 || { tail -80 "$work/build.log"; exit 1; }

common=(-std=c++23 -fsanitize=thread -g -O1 -pthread "$here/Repro.cpp")
lib="$work/runtimes/lib"

compile() { # <variant> <compiler> <flags...>
    local variant="$1"
    shift
    printf '%q ' "$@" "${common[@]}" -o "$work/$variant" >> "$output/commands.txt"
    echo >> "$output/commands.txt"
    "$@" "${common[@]}" -o "$work/$variant"
    ldd "$work/$variant" > "$output/$variant.ldd.txt"
}
compile packaged "$clang" -stdlib=libc++
compile instrumented "$clang" -stdlib=libc++ -nostdinc++ -isystem "$work/runtimes/include/c++/v1" \
    "-L$lib" "-Wl,-rpath,$lib"
compile libstdcxx "$gxx"

grep -q "libc++.so.1 => $lib/" "$output/instrumented.ldd.txt" || { echo "instrumented libc++ not loaded"; exit 1; }
# Not `grep -q`: it would close the pipe early and pipefail would report nm's SIGPIPE.
nm -D "$lib/libc++.so.1" | grep __tsan_ > "$output/instrumented.tsan-symbols.txt" \
    || { echo "libc++ carries no TSan instrumentation"; exit 1; }

: > "$output/summary.txt"
failures=0
for variant in packaged instrumented libstdcxx; do
    reported=0
    for run in $(seq "$runs"); do
        status=0
        "$work/$variant" > "$work/$variant.$run.log" 2>&1 || status=$?
        echo "$variant run=$run exit=$status" >> "$output/summary.txt"
        if grep -q "WARNING: ThreadSanitizer:" "$work/$variant.$run.log"; then
            reported=$((reported + 1))
            # Keep the first report of each variant; later ones add only addresses.
            [[ -f "$output/$variant.first-report.log" ]] || cp "$work/$variant.$run.log" "$output/$variant.first-report.log"
        elif [[ $status -ne 0 ]]; then
            failures=$((failures + 1))
            cp "$work/$variant.$run.log" "$output/$variant.$run.failure.log"
        fi
    done
    echo "$variant tsan-reports=$reported/$runs" >> "$output/summary.txt"
done
cat "$output/environment.txt" "$output/summary.txt"
cat "$output"/*.first-report.log "$output"/*.failure.log 2>/dev/null || true
[[ $failures -eq 0 ]] || { echo "$failures run(s) failed without a TSan report"; exit 1; }
