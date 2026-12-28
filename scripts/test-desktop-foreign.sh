#!/usr/bin/env bash
# Exercise a real managed upgrade in an isolated home, with local projects only.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
old=$(cd "$1" && pwd)
sdk=$(cd "$2" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export RUSTUP_HOME="${RUSTUP_HOME:-$HOME/.rustup}"
export HOME="$work/home with spaces"
mkdir "$HOME"
unset MOIL_LIBRARY_ROOT MOIL_RUNTIME_ROOT MOIL MOI_FOREIGN
cd "$HOME"
export PATH="$HOME/.local/bin:$PATH"
sh "$root/scripts/install-desktop.sh" "$old"
test "$(moil --version)" = "moil $(sed 's/^moi//' "$old/VERSION")"
mpkg new sample
sh "$root/scripts/install-desktop.sh" "$sdk"
test "$(moil --version)" = "moil $(sed 's/^moi//' "$sdk/VERSION")"
cmp "$old/libexec/mpkg/mpkg.mlbc" "$HOME/.local/share/moilang/libexec/mpkg/mpkg.mlbc"
cd sample
mpkg check --locked --offline
mpkg run --locked --offline
mkdir -p "../native project/src"
cd "../native project"
printf 'root.package = sample\nsource.dir = src\n' >moislang.properties
echo 'int add_values(int x, int y) { return x + y; }' >'api sample.c'
echo 'int twice(int x) { return x * 2; }' >api.cpp
echo 'pub fn answer() -> i32 { return 42; }' >api.rs
mpkg install --native c MathApi 'api sample.c'
mpkg install --native cpp DoubleApi api.cpp "$PWD"
mpkg install --native rust AnswerApi api.rs
echo "template<typename T> T pick_larger(T x, T y) { return x < y ? y : x; }" >choices.cpp
echo "int increment(int *p) { *p += 1; return *p; }" >cell.c
cat >counter.cpp <<'CPP'
class Counter {
    int value;
public:
    explicit Counter(int start) : value(start) {}
    ~Counter() {}
    int current_value() const { return value; }
    int *cell() { return &value; }
};
CPP
mpkg install --native cpp Choices choices.cpp
mpkg install --native cpp Counter counter.cpp
mpkg install --native c Cell cell.c
cat >src/Main.moi <<'MOI'
package sample
import sample.MathApi
import sample.DoubleApi
import sample.AnswerApi
import sample.Choices
import sample.Counter
import sample.Cell
func viaInterface(api: MathApiSdk): int32 { return api.addValues(20, 22) }
func main(): int {
    if viaInterface(MathApiClient()) != 42 { return 1 }
    if DoubleApi.twice(21) != 42 { return 2 }
    if AnswerApi.answer() != 42 { return 3 }
    let values = Choices.int32Client()
    if values.pickLarger(12, 42) != 42 { return 4 }
    let pointer = Cell.pointer(41)
    if Cell.increment(pointer) != 42 || pointer.read() != 42 { return 5 }
    pointer.release()
    let counter = Counter(42)
    let view = counter.cell()
    if view.readOr(-1) != 42 || !counter.close() || view.isValid() { return 6 }
    return 0
}
MOI
moil build src/Main.moi -O3 --foreign-abi --emit-asm aarch64-apple-darwin -o main.s
clang++ main.s *_ffi.*.o -o app
./app
echo 'PASS managed upgrade, offline project and native C, C++ and Rust execution'
