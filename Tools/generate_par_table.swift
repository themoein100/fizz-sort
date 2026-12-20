//
//  generate_par_table.swift
//  Fizz sort — offline tool
//
//  Proves the optimal solution length for every generated level and writes
//  ParTable.swift.
//
//  Levels are generated deterministically from their number and chapter, so
//  the answer for a given level never changes as long as the generator does
//  not. Proving an optimum is an A* over the whole position graph, which is
//  far too slow to run while a player waits — so it runs here instead, once,
//  and the app just looks the answer up.
//
//  Run it after ANY change to LevelGenerator, Board or Solver: those change
//  which boards get dealt, and a stale table silently stops matching.
//
//      Tools/regenerate_par_table.sh
//
//  or directly:
//
//      swiftc -O -parse-as-library -o /tmp/partable \
//        Tools/generate_par_table.swift \
//        "Fizz sort/Domain/Models/Board.swift" \
//        "Fizz sort/Domain/Models/GameMode.swift" \
//        "Fizz sort/Domain/Models/Level.swift" \
//        "Fizz sort/Domain/Models/SodaColor.swift" \
//        "Fizz sort/Domain/Rules/LevelGenerator.swift" \
//        "Fizz sort/Domain/Rules/ParTable.swift" \
//        "Fizz sort/Domain/Rules/Solver.swift" \
//        "Fizz sort/Support/SeededRandom.swift"
//      /tmp/partable > "Fizz sort/Domain/Rules/ParTable.swift"
//
//  Answers already in the table are kept, so running it again only grinds on
//  the levels that are still unproven — raise the budget and run it again to
//  chip away at them:
//
//      Tools/regenerate_par_table.sh 12000000
//
//  Progress goes to stderr, the generated Swift to stdout.
//

import Foundation

/// The generator names its stages after the glassware they use, so it reaches
/// into the presentation layer for `Silhouette`. That type lives in
/// `BottleArt`, which is SpriteKit and UIKit all the way down and has no macOS
/// build, so the tool stands in the shape of it that the generator actually
/// touches. Nothing here cares what a level looks like.
enum Silhouette {
    case glassware
    case vessel(VesselShape)
}

extension GameMode {
    var silhouette: Silhouette { .glassware }
}

@main
enum ParTableBuilder {

    static func log(_ message: String) {
        FileHandle.standardError.write((message + "\n").data(using: .utf8)!)
    }

    static func main() {

    /// How much of the position graph a proof may explore. Generous: this is
    /// the one place in the project where the search is allowed to take its
    /// time. Override it with the first argument to chip away at the levels a
    /// smaller budget could not finish.
    let nodeLimit = CommandLine.arguments.dropFirst().first.flatMap(Int.init) ?? 3_000_000
    log("node limit \(nodeLimit)")



    var entries: [(fingerprint: UInt64, par: Int)] = []
    var proven = 0
    var total = 0
    let started = CFAbsoluteTimeGetCurrent()

    for mode in GameMode.allCases {
        var chapterProven = 0
        let chapterStart = CFAbsoluteTimeGetCurrent()

        for number in 1...LevelGenerator.levelsPerChapter {
            total += 1
            let level = LevelGenerator.makeLevel(number: number, mode: mode)

            // An answer already in the table was proved by an earlier run and
            // cannot change while the generator does not, so it is never
            // searched for twice. That is what makes a second pass at a bigger
            // budget cheap: it only sees the levels still missing.
            if let known = ParTable.par(for: level.board) {
                entries.append((level.board.fingerprint, known))
                proven += 1
                chapterProven += 1
                continue
            }

            let solveStart = CFAbsoluteTimeGetCurrent()
            let par = Solver.shortestSolution(for: level.board, nodeLimit: nodeLimit)?.count
            let seconds = CFAbsoluteTimeGetCurrent() - solveStart

            if let par {
                entries.append((level.board.fingerprint, par))
                proven += 1
                chapterProven += 1
            }
            log(String(format: "  %@ %3d: %@ (%.1fs)", "\(mode)", number,
                       par.map { "NEW par \($0)" } ?? "still unproven", seconds))
        }

        log(String(format: "%@: %d/%d proven in %.0fs", "\(mode)", chapterProven,
                   LevelGenerator.levelsPerChapter, CFAbsoluteTimeGetCurrent() - chapterStart))
    }

    log(String(format: "TOTAL %d/%d proven in %.0fs", proven, total,
               CFAbsoluteTimeGetCurrent() - started))

    var out = """
    //
    //  ParTable.swift
    //  Fizz sort
    //
    //  Created by Moein on 05/08/2026.
    //

    import Foundation

    /// Proven optimal solution lengths, worked out ahead of time.
    ///
    /// Par has to be the real minimum. A player who finishes in seven moves after
    /// being told the target was nine is right to call the game wrong, and that is
    /// exactly what happened while par fell back to the length of whatever
    /// solution a depth-first pass happened to find.
    ///
    /// Proving the optimum is a much harder search than finding *a* solution — an
    /// A* over the whole position graph, which on a late board took thirteen
    /// seconds and froze the app when it ran while a level opened. Levels are
    /// generated deterministically, though, so the answers are computed once by
    /// `Tools/generate_par_table.swift` and looked up here by a fingerprint of the
    /// board itself.
    ///
    /// REGENERATE THIS FILE after any change to `LevelGenerator`, `Board` or
    /// `Solver`: they decide which boards get dealt, and a stale table simply
    /// stops matching, leaving every level without a target.
    nonisolated enum ParTable {

        static func par(for board: Board) -> Int? {
            entries[board.fingerprint]
        }

        // Generated by Tools/generate_par_table.swift.
        // \(proven)/\(total) levels proven optimal
        private static let entries: [UInt64: Int] = [

    """

    // Two levels can deal the same board — the same fingerprint twice in a
    // dictionary literal is a compiler warning, and the second copy says
    // nothing the first did not.
    var written = Set<UInt64>()
    for entry in entries where written.insert(entry.fingerprint).inserted {
        out += "        0x\(String(entry.fingerprint, radix: 16)): \(entry.par),\n"
    }
    out += """
        ]
    }

    """

    print(out, terminator: "")

    }
}
