#!/usr/bin/env bash
# Сборка Linux-порта (ANSI-терминал): build/linux/boulder_term (+ boulder_null).
# Запускается внутри Linux или WSL Ubuntu из корня проекта.
set -euo pipefail

cd "$(dirname "$0")"

missing=0
for tool in gcc cmake ninja; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "[!!] Не найден $tool" >&2
        missing=1
    fi
done
if [ "$missing" -ne 0 ]; then
    echo "Установите инструменты: sudo apt update && sudo apt install -y build-essential cmake ninja-build" >&2
    exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
    echo "[!!] python3 не найден: будет использован готовый core/assets.c" >&2
fi

ROOT="$(pwd -P)"

# В новых WSL (3.x) chmod на файлах в /mnt/c возвращает EPERM, и CMake 4.x
# падает на configure_file при первой сборке в build/linux на /mnt/c.
# Поэтому под WSL собираем во внутренней ФС Linux (ext4), а готовые бинарники
# копируем в build/linux. В обычном Linux сборка идёт прямо в build/linux.
BUILD_DIR="$ROOT/build/linux"
case "$ROOT" in
    /mnt/[a-z]/*)
        CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/boulderlike"
        KEY="$(printf '%s' "$ROOT" | cksum | cut -d' ' -f1)"
        NATIVE_DIR="$CACHE_DIR/linux-$KEY"
        mkdir -p "$NATIVE_DIR"
        # Исходники проекта могли переехать в другую папку — сбрасываем кэш CMake.
        if [ -f "$NATIVE_DIR/CMakeCache.txt" ] && ! grep -Fqx "CMAKE_HOME_DIRECTORY:INTERNAL=$ROOT" "$NATIVE_DIR/CMakeCache.txt"; then
            rm -rf "$NATIVE_DIR"
            mkdir -p "$NATIVE_DIR"
        fi
        echo "[i] WSL: сборка во внутренней ФС Linux: $NATIVE_DIR"
        cmake -S "$ROOT" -B "$NATIVE_DIR" -G Ninja -DCMAKE_BUILD_TYPE=Release
        cmake --build "$NATIVE_DIR"
        mkdir -p "$BUILD_DIR"
        for exe in boulder_term boulder_null; do
            if [ ! -x "$NATIVE_DIR/$exe" ]; then
                echo "[FAIL] Ожидаемый файл не создан: $NATIVE_DIR/$exe" >&2
                exit 1
            fi
            cp -f "$NATIVE_DIR/$exe" "$BUILD_DIR/$exe"
        done
        ;;
    *)
        cmake -S . -B build/linux -G Ninja -DCMAKE_BUILD_TYPE=Release
        cmake --build build/linux
        ;;
esac

for f in build/linux/boulder_term build/linux/boulder_null; do
    if [ ! -x "$f" ]; then
        echo "[FAIL] Ожидаемый файл не создан: $f" >&2
        exit 1
    fi
done

echo
echo "[OK] Linux build: build/linux/boulder_term"
echo "     headless checks: ./build/linux/boulder_null --check"
echo "                      ./build/linux/boulder_null --sim 5"
