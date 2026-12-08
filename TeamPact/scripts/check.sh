#!/usr/bin/env bash
# 一键自检入口。本地与 CI 共用同一份逻辑，避免"本地能跑、CI 红"的漂移。
#
#   ./scripts/check.sh all      依次执行 format static build test
#   ./scripts/check.sh format   格式检查（不改文件）
#   ./scripts/check.sh static   静态分析 + 静态检查
#   ./scripts/check.sh build    构建
#   ./scripts/check.sh test     单元测试
#   ./scripts/check.sh asan     ASan + UBSan 构建与测试（红区改动必跑）

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

BUILD_DIR="${BUILD_DIR:-build}"
ASAN_DIR="${ASAN_DIR:-build-asan}"
SRC_GLOB=('*.c' '*.h')

RED=$'\033[31m'; GREEN=$'\033[32m'; YELLOW=$'\033[33m'; RESET=$'\033[0m'
step() { printf '\n%s==> %s%s\n' "$YELLOW" "$1" "$RESET"; }
ok()   { printf '%s  ok  %s%s\n' "$GREEN" "$1" "$RESET"; }
die()  { printf '%s FAIL %s%s\n' "$RED" "$1" "$RESET" >&2; exit 1; }

need() {
    command -v "$1" >/dev/null 2>&1 || die "缺少工具 $1，请先安装（见 README 环境准备）"
}

sources() {
    git ls-files -- "${SRC_GLOB[@]}"
}

do_format() {
    step "格式检查"
    need clang-format
    local files
    files=$(sources)
    [ -n "$files" ] || die "git 未跟踪任何 .c/.h 文件"
    # shellcheck disable=SC2086
    clang-format --dry-run --Werror $files || die "格式不符合 .clang-format，运行 clang-format -i 修正"
    ok "格式检查"
}

do_static() {
    step "静态分析"
    need cmake

    # clang-tidy 依赖 compile_commands.json
    if [ ! -f "$BUILD_DIR/compile_commands.json" ]; then
        cmake -B "$BUILD_DIR" -DCMAKE_EXPORT_COMPILE_COMMANDS=ON >/dev/null
    fi

    if command -v clang-tidy >/dev/null 2>&1; then
        local c_files
        c_files=$(git ls-files -- '*.c')
        # shellcheck disable=SC2086
        clang-tidy -p "$BUILD_DIR" $c_files || die "clang-tidy 存在告警"
        ok "clang-tidy"
    else
        printf '%s  skip clang-tidy (未安装)%s\n' "$YELLOW" "$RESET"
    fi

    if command -v cppcheck >/dev/null 2>&1; then
        cppcheck --quiet --enable=warning,performance,portability \
                 --error-exitcode=1 --inline-suppr \
                 --suppress=missingIncludeSystem \
                 -I include -I src . || die "cppcheck 发现问题"
        ok "cppcheck"
    else
        printf '%s  skip cppcheck (未安装)%s\n' "$YELLOW" "$RESET"
    fi
}

do_build() {
    step "构建"
    need cmake
    cmake -B "$BUILD_DIR" -DCMAKE_BUILD_TYPE=Debug -DCMAKE_EXPORT_COMPILE_COMMANDS=ON
    cmake --build "$BUILD_DIR" --parallel
    ok "构建"
}

do_test() {
    step "单元测试"
    need ctest
    [ -d "$BUILD_DIR" ] || do_build
    ctest --test-dir "$BUILD_DIR" --output-on-failure
    ok "单元测试"
}

do_asan() {
    step "ASan + UBSan"
    need cmake
    cmake -B "$ASAN_DIR" -DCMAKE_BUILD_TYPE=Debug \
        -DCMAKE_C_FLAGS="-fsanitize=address,undefined -fno-omit-frame-pointer -g" \
        -DCMAKE_EXE_LINKER_FLAGS="-fsanitize=address,undefined"
    cmake --build "$ASAN_DIR" --parallel
    ASAN_OPTIONS=detect_leaks=1:abort_on_error=1 \
    UBSAN_OPTIONS=halt_on_error=1:print_stacktrace=1 \
        ctest --test-dir "$ASAN_DIR" --output-on-failure
    ok "ASan + UBSan"
}

case "${1:-all}" in
    format) do_format ;;
    static) do_static ;;
    build)  do_build ;;
    test)   do_test ;;
    asan)   do_asan ;;
    all)
        do_format
        do_static
        do_build
        do_test
        printf '\n%s全部通过%s\n' "$GREEN" "$RESET"
        ;;
    *)
        die "未知参数 '$1'，可用：all|format|static|build|test|asan"
        ;;
esac