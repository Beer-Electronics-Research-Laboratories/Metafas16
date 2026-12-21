#!/usr/bin/env bash
# Build all Metafas16 host tools into tools/bin/. Warnings are errors.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p bin
gcc -std=c99 -Wall -Wextra -Werror -O2 -o bin/metafas16_model metafas16_model.c
gcc -std=c99 -Wall -Wextra -Werror -O2 -o bin/randprog randprog.c
gcc -std=c99 -Wall -Wextra -Werror -O2 -o bin/statecmp statecmp.c
# static libstdc++: ISE puts an old libstdc++ first in LD_LIBRARY_PATH
g++ -std=c++11 -Wall -Wextra -Werror -O2 -static-libstdc++ -static-libgcc -o bin/asm asm.cpp
echo "tools built in $(pwd)/bin"
