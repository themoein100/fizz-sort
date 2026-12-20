#!/bin/sh
#
# Rebuilds Fizz sort/Domain/Rules/ParTable.swift from scratch.
#
# Run this after ANY change to LevelGenerator, Board or Solver — those decide
# which boards get dealt, and the table is keyed by a fingerprint of the board,
# so a stale table silently matches nothing and every level loses its target.
#
# Takes a while: it proves the optimal solution length for all 960 levels.
# Answers already in the table are kept as-is, so a second run only works on
# what is still unproven. Pass a bigger node budget to chip away at those:
#
#     Tools/regenerate_par_table.sh 12000000
#
# Progress goes to the terminal, the generated Swift straight into the project.
#
set -e
cd "$(dirname "$0")/.."

BIN=$(mktemp -d)/partable
SRC="Fizz sort"

swiftc -O -parse-as-library -o "$BIN" \
    Tools/generate_par_table.swift \
    "$SRC/Domain/Models/Board.swift" \
    "$SRC/Domain/Models/GameMode.swift" \
    "$SRC/Domain/Models/Level.swift" \
    "$SRC/Domain/Models/SodaColor.swift" \
    "$SRC/Domain/Rules/LevelGenerator.swift" \
    "$SRC/Domain/Rules/ParTable.swift" \
    "$SRC/Domain/Rules/Solver.swift" \
    "$SRC/Support/SeededRandom.swift" \
    "$SRC/Presentation/Design/VesselShape.swift" \
    "$SRC/Presentation/Design/GlassMouth.swift"

# Written to a temporary file first: the tool reads the old table in as one of
# its own sources, and a half-written one would be a mess to recover from.
OUT=$(mktemp)
"$BIN" "$@" > "$OUT"
mv "$OUT" "$SRC/Domain/Rules/ParTable.swift"
echo "Wrote $SRC/Domain/Rules/ParTable.swift"
