import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

struct Turn: Codable, Identifiable {
    var id = UUID()
    let role: String
    let content: String
    enum CodingKeys: CodingKey { case role, content }
}

struct Piece: Codable, Identifiable {
    var id: String { sku ?? title }
    let sku, reason, detail, stone, description: String?
    let title, piece, metal, style, tone, accent: String
    let price: Int?
    enum CodingKeys: String, CodingKey {
        case sku = "id"
        case title, piece, metal, style, tone, accent, price, reason, detail, stone, description
    }
}

struct Reply: Decodable {
    let reply, source: String
    let design: Piece?
    let matches: [Piece]?
}

struct ModelStatus: Decodable {
    let text, vision: String?
}

struct ChatRequest: Encodable {
    let mode: String
    let history: [Turn]
    let photo: String?
    let palette: [String]
}

enum Mode: String, CaseIterable {
    case design, outfit, inventory
    var label: String {
        switch self {
        case .design: return "Design a piece"
        case .outfit: return "Style an outfit"
        case .inventory: return "Inventory"
        }
    }
    var icon: String {
        switch self {
        case .design: return "sparkle"
        case .outfit: return "photo"
        case .inventory: return "square.grid.2x2"
        }
    }
}

enum StudioError: LocalizedError {
    case backend, image, request
    var errorDescription: String? {
        switch self {
        case .backend: return "The local backend couldn’t start. Check that Python 3 is available, then reopen Atelier."
        case .image: return "This photo couldn’t be opened. Try a JPEG, PNG, or HEIC image."
        case .request: return "The local backend couldn’t complete this request. Please try again."
        }
    }
}

final class Backend {
    private var process: Process?
    private(set) var base: URL?
    private let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 100
        configuration.connectionProxyDictionary = [:]
        return URLSession(configuration: configuration)
    }()

    func start() async throws {
        if let process, process.isRunning, base != nil { return }
        base = nil
        guard let script = Bundle.main.url(forResource: "atelier", withExtension: "py") else {
            throw StudioError.backend
        }
        let child = Process()
        child.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        child.arguments = ["python3", "-B", script.path]
        let output = Pipe()
        child.standardOutput = output
        do { try child.run() } catch { throw StudioError.backend }
        process = child
        let address = try await Task.detached {
            let data = output.fileHandleForReading.availableData
            guard let line = String(data: data, encoding: .utf8),
                  let port = Int(line.trimmingCharacters(in: .whitespacesAndNewlines)),
                  let url = URL(string: "http://127.0.0.1:\(port)") else {
                throw StudioError.backend
            }
            return url
        }.value
        base = address
    }

    func stop() {
        if let process, process.isRunning { process.terminate() }
    }

    func get<T: Decodable>(_ endpoint: String) async throws -> T {
        guard let base else { throw StudioError.backend }
        return try await decode(URLRequest(url: base.appendingPathComponent(endpoint)))
    }

    func chat(_ body: ChatRequest) async throws -> Reply {
        guard let base else { throw StudioError.backend }
        var request = URLRequest(url: base.appendingPathComponent("chat"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        return try await decode(request)
    }

    private func decode<T: Decodable>(_ request: URLRequest) async throws -> T {
        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw StudioError.request }
        return try JSONDecoder().decode(T.self, from: data)
    }
}

struct OutfitPhoto {
    let name: String
    let image: NSImage
    let jpeg: Data
    let palette: [String]

    init(url: URL) throws {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: 960
              ] as CFDictionary),
              let displayImage = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: 4096
              ] as CFDictionary) else { throw StudioError.image }
        let bitmap = NSBitmapImageRep(cgImage: thumbnail)
        guard let data = bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.78]) else {
            throw StudioError.image
        }
        name = url.lastPathComponent
        image = NSImage(cgImage: displayImage, size: .zero)
        jpeg = data
        palette = Self.sample(thumbnail)
    }

    private static func sample(_ image: CGImage) -> [String] {
        let side = 36
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let colors: [String: (Double, Double, Double)] = [
            "black": (22, 22, 25), "white": (247, 246, 241), "cream": (231, 218, 184),
            "beige": (188, 162, 131), "brown": (112, 71, 48), "navy": (29, 43, 78),
            "blue": (62, 113, 169), "green": (69, 112, 75), "red": (161, 49, 55),
            "pink": (213, 142, 167), "purple": (112, 67, 135), "yellow": (218, 188, 62),
            "orange": (218, 122, 59), "gray": (129, 129, 134)
        ]
        return pixels.withUnsafeMutableBytes { buffer in
            guard let canvas = CGContext(data: buffer.baseAddress, width: side, height: side,
                                         bitsPerComponent: 8, bytesPerRow: side * 4,
                                         space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return [] }
            canvas.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            var counts: [String: Int] = [:]
            for y in 7..<29 {
                for x in 8..<28 {
                    let index = (y * side + x) * 4
                    guard buffer[index + 3] > 100 else { continue }
                    let nearest = colors.min { left, right in
                        func distance(_ color: (Double, Double, Double)) -> Double {
                            let r = Double(buffer[index]) - color.0
                            let g = Double(buffer[index + 1]) - color.1
                            let b = Double(buffer[index + 2]) - color.2
                            return r * r + g * g + b * b
                        }
                        return distance(left.value) < distance(right.value)
                    }
                    if let nearest { counts[nearest.key, default: 0] += 1 }
                }
            }
            return counts.sorted { ($0.value, $0.key) > ($1.value, $1.key) }.prefix(2).map(\.key)
        }
    }
}

@MainActor final class Studio: ObservableObject {
    @Published var mode: Mode = .design
    @Published var draft = ""
    @Published var designTurns: [Turn] = []
    @Published var outfitTurns: [Turn] = []
    @Published var concept: Piece?
    @Published var matches: [Piece] = []
    @Published var inventory: [Piece] = []
    @Published var photo: OutfitPhoto?
    @Published var models: ModelStatus?
    @Published var error: String?
    @Published var busy = false
    @Published var ready = false
    @Published var source: String?
    let backend = Backend()
    private var connecting = false

    var turns: [Turn] { mode == .design ? designTurns : outfitTurns }

    func connect() async {
        guard !connecting else { return }
        connecting = true
        defer { connecting = false }
        do {
            try await backend.start()
            let pieces: [Piece] = try await backend.get("inventory")
            inventory = pieces
            try await refreshModels()
            ready = true
            error = nil
        } catch {
            ready = false
            self.error = error.localizedDescription
        }
    }

    func refreshModels() async throws {
        models = try await backend.get("status")
    }

    func choosePhoto() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Use Photo"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let selected = try OutfitPhoto(url: url)
            outfitTurns = []
            matches = []
            source = nil
            photo = selected
            error = nil
        } catch { self.error = error.localizedDescription }
    }

    func removePhoto() {
        photo = nil
        outfitTurns = []
        matches = []
        source = nil
    }

    func reset() {
        draft = ""
        error = nil
        source = nil
        if mode == .design { designTurns = []; concept = nil }
        if mode == .outfit { removePhoto() }
    }

    func send(_ suggestion: String? = nil) async {
        guard ready, !busy, mode != .inventory else { return }
        let input = (suggestion ?? draft).trimmingCharacters(in: .whitespacesAndNewlines)
        let target = mode
        let content = input.isEmpty && target == .outfit && photo != nil
            ? "Suggest jewellery from the inventory for this outfit." : input
        guard !content.isEmpty else { return }
        guard content.count <= 4000 else { error = "Keep messages under 4,000 characters."; return }
        draft = ""
        error = nil
        busy = true
        let userTurn = Turn(role: "user", content: content)
        let previous = turns
        if target == .design { designTurns.append(userTurn) } else { outfitTurns.append(userTurn) }
        let request = ChatRequest(mode: target.rawValue, history: Array(previous.suffix(38)) + [userTurn],
                                  photo: target == .outfit ? photo?.jpeg.base64EncodedString() : nil,
                                  palette: target == .outfit ? photo?.palette ?? [] : [])
        defer { busy = false }
        do {
            let result = try await backend.chat(request)
            let answer = Turn(role: "assistant", content: result.reply)
            if target == .design {
                designTurns.append(answer)
                if let revised = result.design { concept = revised }
            } else {
                outfitTurns.append(answer)
                matches = result.matches ?? []
            }
            source = result.source
        } catch {
            if target == .design { designTurns = previous } else { outfitTurns = previous }
            draft = input
            self.error = error.localizedDescription
        }
    }
}

@MainActor final class Lifecycle: NSObject, NSApplicationDelegate {
    var backend: Backend?
    func applicationWillTerminate(_ notification: Notification) { backend?.stop() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main struct AtelierApp: App {
    @StateObject private var studio = Studio()
    @NSApplicationDelegateAdaptor(Lifecycle.self) var lifecycle

    var body: some Scene {
        WindowGroup("Atelier") {
            StudioView(studio: studio)
                .frame(minWidth: 1020, minHeight: 660)
                .preferredColorScheme(.light)
                .task {
                    lifecycle.backend = studio.backend
                    await studio.connect()
                }
        }
        .defaultSize(width: 1180, height: 760)
    }
}
