//
//  IconShapeService.swift
//  Fizz sort
//
//  Created by Moein on 05/08/2026.
//

import CoreGraphics
import Foundation

final class IconShapeService {
    static let shared = IconShapeService()

    /// Solid, filled pictogram sets only. An outline set would give us hollow
    /// rings that fill like a doughnut.
    private static let collections = ["noto", "fluent-emoji-flat", "twemoji"]

    /// How many icon names to keep from each set. Plenty to never repeat.
    private static let namesPerCollection = 1200

    private let cacheURL: URL
    private let indexURL: URL
    private let session: URLSession
    /// Disk reads, SVG parsing and cache writes. None of it belongs on the
    /// main thread: re-parsing the cached icons alone took a tenth of a second
    /// on the first level load, right in the middle of opening a board.
    private let io = DispatchQueue(label: "fizz.iconshapes.io", qos: .utility)

    /// Every icon name we know about. Fetched once, then cached.
    private(set) var catalogue: [String] = []

    /// Shapes fetched from the network, ready to use. Main thread only.
    private(set) var downloaded: [VesselShape] = []

    private var hasStarted = false
    private var hasPrimed = false
    /// Icons that came back but could not hold liquid. Remembered so we do not
    /// download them again on every launch.
    private var rejected: Set<String> = []

    private init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        cacheURL = caches.appendingPathComponent("vessel-shapes.json")
        indexURL = caches.appendingPathComponent("vessel-catalogue.json")

        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 10
        configuration.waitsForConnectivity = false
        session = URLSession(configuration: configuration)

    }

    /// Called when a level opens. Reads what is on disk the first time, then
    /// pulls the catalogue and picks up a few more shapes on each call.
    ///
    /// Returns immediately: everything it does is either a background read or
    /// a network request.
    func start() {
        guard hasPrimed else {
            hasPrimed = true
            io.async { [weak self] in
                guard let self else { return }
                let shapes = self.readCachedShapes()
                let names = self.readCatalogue()
                DispatchQueue.main.async {
                    self.downloaded.append(contentsOf: shapes)
                    self.catalogue = names
                    self.resume()
                }
            }
            return
        }
        resume()
    }

    private func resume() {
        if catalogue.isEmpty {
            guard !hasStarted else { return }
            hasStarted = true
            fetchCatalogue()
        } else {
            fetchSomeShapes()
        }
    }

    /// One small request per set, giving us the names only. The icons
    /// themselves are fetched on demand.
    private func fetchCatalogue() {
        for collection in Self.collections {
            guard let url = URL(string: "https://api.iconify.design/collection?prefix=\(collection)")
            else { continue }

            session.dataTask(with: url) { [weak self] data, response, _ in
                guard let data,
                      let http = response as? HTTPURLResponse, http.statusCode == 200,
                      let names = Self.iconNames(inCollection: data) else { return }

                DispatchQueue.main.async {
                    guard let self else { return }
                    let prefixed = names.prefix(Self.namesPerCollection).map { "\(collection):\($0)" }
                    self.catalogue.append(contentsOf: prefixed)
                    self.saveCatalogue()
                    self.fetchSomeShapes()
                }
            }.resume()
        }
    }

    /// Grabs a few shapes we do not have yet.
    private func fetchSomeShapes() {
        let known = Set(downloaded.map(\.name)) .union(rejected)
        let candidates = catalogue.filter { !known.contains($0) }
        guard !candidates.isEmpty else { return }

        for icon in candidates.shuffled().prefix(4) {
            fetch(icon)
        }
    }

    /// The API's collection payload lists icons under "uncategorized" and under
    /// named categories; we want every name from both.
    private static func iconNames(inCollection data: Data) -> [String]? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        var names: [String] = []
        if let uncategorised = root["uncategorized"] as? [String] {
            names += uncategorised
        }
        if let categories = root["categories"] as? [String: [String]] {
            for (_, list) in categories { names += list }
        }
        return names.isEmpty ? nil : names
    }

    // MARK: - Fetching

    private func fetch(_ icon: String) {
        // The API serves an icon as a standalone SVG document at /<set>/<name>.svg
        let slug = icon.replacingOccurrences(of: ":", with: "/")
        guard let url = URL(string: "https://api.iconify.design/\(slug).svg?height=240") else { return }

        session.dataTask(with: url) { [weak self] data, response, _ in
            guard let data,
                  let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let svg = String(data: data, encoding: .utf8) else { return }

            guard let path = Self.vesselPath(fromSVG: svg) else {
                DispatchQueue.main.async { self?.rejected.insert(icon) }
                return
            }

            DispatchQueue.main.async {
                guard let self else { return }
                guard !self.downloaded.contains(where: { $0.name == icon }) else { return }
                self.downloaded.append(VesselShape(name: icon, makePath: { path }))
                self.saveCache(icon: icon, svg: svg)
            }
        }.resume()
    }

    /// Extracts the largest path from an SVG document and normalises it into the
    /// unit square with y pointing up, or returns `nil` if nothing in the
    /// document works as a vessel.
    static func vesselPath(fromSVG svg: String) -> CGPath? {
        let candidates = pathData(in: svg).compactMap { SVGPathParser.path(fromPathData: $0) }
        guard !candidates.isEmpty else { return nil }

        // Icons are usually a stack of pieces; the biggest one is the body.
        guard let body = candidates.max(by: { $0.boundingBoxOfPath.area < $1.boundingBoxOfPath.area }),
              isUsableAsVessel(body) else { return nil }

        let box = body.boundingBoxOfPath
        guard box.width > 0, box.height > 0 else { return nil }

        // Normalise into the unit square and flip y: SVG grows downwards,
        // SpriteKit upwards.
        var transform = CGAffineTransform(translationX: 0, y: 1)
            .scaledBy(x: 1 / box.width, y: -1 / box.height)
            .translatedBy(x: -box.minX, y: -box.minY)
        return body.copy(using: &transform)
    }

    /// A usable vessel is chunky and fills most of its bounding box. Rules out
    /// outlines and thin glyphs.
    private static func isUsableAsVessel(_ path: CGPath) -> Bool {
        let box = path.boundingBoxOfPath
        guard box.width > 0, box.height > 0 else { return false }

        let aspect = box.width / box.height
        guard aspect > 0.45, aspect < 2.2 else { return false }

        // Grid sample: a solid pictogram covers well over a third of its box,
        // a ring or an outline nowhere near.
        var inside = 0
        let steps = 24
        for row in 0..<steps {
            for column in 0..<steps {
                let point = CGPoint(
                    x: box.minX + (CGFloat(column) + 0.5) / CGFloat(steps) * box.width,
                    y: box.minY + (CGFloat(row) + 0.5) / CGFloat(steps) * box.height)
                if path.contains(point, using: .winding) { inside += 1 }
            }
        }
        let coverage = CGFloat(inside) / CGFloat(steps * steps)
        guard coverage > 0.38 else { return false }

        // Every horizontal band has to have some width, or the liquid would
        // vanish partway up.
        for row in 0..<steps {
            let y = box.minY + (CGFloat(row) + 0.5) / CGFloat(steps) * box.height
            var widthAtRow = 0
            for column in 0..<steps {
                let x = box.minX + (CGFloat(column) + 0.5) / CGFloat(steps) * box.width
                if path.contains(CGPoint(x: x, y: y), using: .winding) { widthAtRow += 1 }
            }
            if widthAtRow == 0 { return false }
        }

        return true
    }

    /// Pulls every `d="..."` out of an SVG document.
    private static func pathData(in svg: String) -> [String] {
        var results: [String] = []
        var remainder = Substring(svg)

        while let marker = remainder.range(of: "d=\"") {
            let afterMarker = remainder[marker.upperBound...]
            guard let closing = afterMarker.firstIndex(of: "\"") else { break }
            results.append(String(afterMarker[..<closing]))
            remainder = afterMarker[afterMarker.index(after: closing)...]
        }
        return results
    }

    // MARK: - Disk cache

    /// Reads and re-parses the cached icons. Runs on `io`.
    private func readCachedShapes() -> [VesselShape] {
        guard let data = try? Data(contentsOf: cacheURL),
              let stored = try? JSONDecoder().decode([String: String].self, from: data) else { return [] }

        return stored.compactMap { icon, svg in
            guard let path = Self.vesselPath(fromSVG: svg) else { return nil }
            return VesselShape(name: icon, makePath: { path })
        }
    }

    /// Runs on `io`.
    private func readCatalogue() -> [String] {
        guard let data = try? Data(contentsOf: indexURL),
              let names = try? JSONDecoder().decode([String].self, from: data) else { return [] }
        return names
    }

    private func saveCatalogue() {
        let names = catalogue
        io.async { [indexURL] in
            guard let data = try? JSONEncoder().encode(names) else { return }
            try? data.write(to: indexURL, options: .atomic)
        }
    }

    private func saveCache(icon: String, svg: String) {
        io.async { [cacheURL] in
            var stored = (try? Data(contentsOf: cacheURL))
                .flatMap { try? JSONDecoder().decode([String: String].self, from: $0) } ?? [:]
            stored[icon] = svg
            guard let data = try? JSONEncoder().encode(stored) else { return }
            try? data.write(to: cacheURL, options: .atomic)
        }
    }
}

private extension CGRect {
    var area: CGFloat { width * height }
}
