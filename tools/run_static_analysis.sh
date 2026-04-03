#!/usr/bin/env bash
# Helper script to run static analysis locally.
# Usage: ./tools/run_static_analysis.sh
set -euo pipefail

echo "Generating compile_commands.json via CMake (if project supports it)..."
mkdir -p build
cd build || exit 1
cmake -DCMAKE_EXPORT_COMPILE_COMMANDS=ON .. || true

if [ ! -f compile_commands.json ]; then
  echo "compile_commands.json not found; attempting to run bear with make"
  cd ..
  if command -v bear >/dev/null 2>&1; then
    bear -- make -j$(nproc)
  else
    echo "Install 'bear' to capture a compilation database: sudo apt install bear"
    exit 1
  fi
fi

echo "Running clang-tidy..."
if command -v clang-tidy >/dev/null 2>&1; then
  clang-tidy -p=build $(git ls-files '*.c' '*.cpp' '*.cc' | tr '\n' ' ') || true
else
  echo "clang-tidy not installed. Install clang-tools or run via the CI workflow."
fi

echo "Running cppcheck..."
if command -v cppcheck >/dev/null 2>&1; then
  cppcheck --enable=warning,performance,portability --inconclusive --project=build/compile_commands.json || true
else
  echo "cppcheck not installed. Install cppcheck to run the checks."
fi

echo "Static analysis complete. Review the output above for findings."
