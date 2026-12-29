import AppKit
import SwiftUI

private let ink = Color(hex: "#28243f")
private let muted = Color(hex: "#68647a")
private let paper = Color(hex: "#fbf9f5")
private let line = Color(hex: "#e8e1dc")
private let aubergine = Color(hex: "#302642")
private let lilac = Color(hex: "#e8dcf1")

extension Color {
    init(hex: String) {
        let value = UInt64(hex.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16) ?? 0
        self.init(red: Double((value >> 16) & 255) / 255,
                  green: Double((value >> 8) & 255) / 255,
                  blue: Double(value & 255) / 255)
    }
}

struct StudioView: View {
    @ObservedObject var studio: Studio
    @FocusState private var composing: Bool
    @State private var imageWindow: NSWindow?

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            if studio.mode == .inventory {
                inventory
            } else {
                HSplitView {
                    conversation.frame(minWidth: 425)
                    preview.frame(minWidth: 290, idealWidth: 380)
                }
            }
        }
        .background(paper)
        .foregroundStyle(ink)
    }

    private func showImage(_ asset: PreviewAsset) {
        let window: NSWindow
        if let existing = imageWindow {
            window = existing
        } else {
            window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 850, height: 700),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.minSize = NSSize(width: 430, height: 360)
            window.center()
            imageWindow = window
        }
        window.title = asset.title
        window.contentView = NSHostingView(rootView: DetailPreview(asset: asset))
        window.makeKeyAndOrderFront(nil)
    }

    private func expandable<Content: View>(_ asset: PreviewAsset, @ViewBuilder content: () -> Content) -> some View {
        Button { showImage(asset) } label: {
            content()
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 12, weight: .medium))
                        .frame(width: 29, height: 29)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 7))
                        .padding(9)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Open a larger, resizable preview")
        .accessibilityLabel("Enlarge " + asset.title)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 11) {
                Image(systemName: "sparkle").font(.system(size: 21, weight: .light))
                    .frame(width: 36, height: 36)
                    .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 11))
                Text("Atelier").font(.system(size: 29, weight: .regular, design: .serif))
            }
            .padding(.bottom, 38)
            ForEach(Mode.allCases, id: \.self) { item in
                Button {
                    studio.mode = item
                    studio.draft = ""
                    studio.error = nil
                    studio.source = nil
                } label: {
                    Label(item.label, systemImage: item.icon)
                        .font(.system(size: 13, weight: .medium))
                        .padding(.horizontal, 11).frame(height: 41)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(studio.mode == item ? Color.white.opacity(0.14) : .clear,
                                    in: RoundedRectangle(cornerRadius: 9))
                }
                .buttonStyle(.plain)
                .disabled(studio.busy)
                .padding(.bottom, 5)
            }
            Spacer()
            Divider().overlay(.white.opacity(0.15))
            HStack(spacing: 8) {
                Circle().fill(studio.ready ? Color(hex: "#a9c7aa") : Color(hex: "#e3b57c"))
                    .frame(width: 6, height: 6)
                Text(studio.ready ? "Local workspace" : "Local backend").font(.system(size: 12))
            }.padding(.top, 17)
            Button {
                Task { await studio.connect() }
            } label: {
                Label("Check models", systemImage: "arrow.clockwise")
                    .font(.system(size: 11)).foregroundStyle(lilac)
            }.buttonStyle(.plain).disabled(studio.busy).padding(.top, 10)
            Text(studio.models?.text != nil ? "Design model ready" : "Guided design")
                .font(.system(size: 10)).foregroundStyle(lilac).padding(.top, 12)
            Text(studio.models?.vision != nil ? "Vision model ready" : "Palette styling")
                .font(.system(size: 10)).foregroundStyle(lilac).padding(.top, 5)
        }
        .padding(20)
        .frame(width: 190)
        .background(aubergine)
        .foregroundStyle(Color(hex: "#fff7ec"))
    }

    private var conversation: some View {
        VStack(spacing: 0) {
            HStack {
                Label(studio.mode.label, systemImage: studio.mode.icon)
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Button { studio.reset(); composing = true } label: {
                    Label("New", systemImage: "plus")
                }.buttonStyle(.plain).foregroundStyle(muted).disabled(studio.busy)
            }.padding(.horizontal, 27).frame(height: 67)
            Divider().overlay(line)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 19) {
                        if studio.turns.isEmpty { welcome }
                        ForEach(studio.turns) { turn in
                            message(turn)
                        }
                        if studio.busy {
                            HStack(spacing: 10) {
                                ProgressView().controlSize(.small)
                                Text(studio.mode == .design ? "Working on your design…" : "Finding pieces…")
                                    .font(.system(size: 13)).foregroundStyle(muted)
                            }.padding(.vertical, 8)
                        }
                        Color.clear.frame(height: 1).id("bottom")
                    }.frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 27).padding(.vertical, 28)
                }
                .onChange(of: studio.turns.count) { _, _ in
                    withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo("bottom", anchor: .bottom) }
                }
            }
            composer
        }.frame(maxWidth: .infinity)
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 15) {
            Image(systemName: studio.mode.icon)
                .font(.system(size: 23, weight: .light))
                .frame(width: 51, height: 51)
                .background(lilac, in: RoundedRectangle(cornerRadius: 15))
                .accessibilityHidden(true)
            Text(studio.mode == .design ? "What would you\nlike to create?" : "Find jewellery for\nyour outfit")
                .font(.system(size: 42, weight: .regular, design: .serif))
                .lineSpacing(-2).fixedSize(horizontal: false, vertical: true)
            Text(studio.mode == .design
                 ? "Describe a piece you have in mind. We’ll work through the details and sketch a concept together."
                 : "Add a photo or describe what you’re wearing. We’ll suggest pieces from the inventory.")
                .font(.system(size: 14)).foregroundStyle(muted).lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
            if studio.mode == .design {
                VStack(alignment: .leading, spacing: 9) {
                    suggestion("I’d like earrings for a wedding")
                    suggestion("Design a minimal silver ring")
                    suggestion("Help me design an everyday necklace")
                }.padding(.top, 7)
            } else if studio.photo == nil {
                Button { studio.choosePhoto() } label: {
                    Label("Choose outfit photo", systemImage: "photo.badge.plus")
                }.buttonStyle(.borderedProminent).tint(aubergine)
            }
        }.padding(.top, 22)
    }

    private func suggestion(_ text: String) -> some View {
        Button { Task { await studio.send(text) } } label: {
            HStack(spacing: 9) {
                Text(text).font(.system(size: 13))
                Image(systemName: "arrow.up.right").font(.system(size: 9, weight: .medium))
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(.white, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(line))
        }.buttonStyle(.plain).disabled(!studio.ready || studio.busy)
    }

    private func message(_ turn: Turn) -> some View {
        let own = turn.role == "user"
        return HStack(alignment: .top, spacing: 10) {
            if own { Spacer(minLength: 35) }
            if !own {
                Image(systemName: "sparkle").font(.system(size: 14))
                    .frame(width: 29, height: 29)
                    .background(lilac, in: Circle()).accessibilityHidden(true)
            }
            Text(turn.content)
                .font(.system(size: 14)).lineSpacing(4)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 14).padding(.vertical, 11)
                .background(own ? lilac.opacity(0.7) : .white, in: RoundedRectangle(cornerRadius: 13))
                .accessibilityLabel((own ? "You. " : "Atelier. ") + turn.content)
            if !own { Spacer(minLength: 16) }
        }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let error = studio.error {
                Text(error).font(.system(size: 12)).foregroundStyle(Color(hex: "#9b3445"))
            }
            if studio.mode == .outfit, let photo = studio.photo {
                HStack {
                    Label(photo.name, systemImage: "paperclip").lineLimit(1)
                    Button { studio.removePhoto() } label: {
                        Image(systemName: "xmark.circle.fill")
                    }.buttonStyle(.plain).accessibilityLabel("Remove photo").disabled(studio.busy)
                }.font(.system(size: 12)).foregroundStyle(muted)
            }
            HStack(spacing: 10) {
                if studio.mode == .outfit {
                    Button { studio.choosePhoto() } label: {
                        Image(systemName: "paperclip").frame(width: 26, height: 29)
                    }.buttonStyle(.plain).accessibilityLabel("Attach outfit photo").disabled(studio.busy)
                }
                TextField(studio.mode == .design ? "Describe your jewellery idea…" : "Describe your outfit or ask for matches…",
                          text: $studio.draft, axis: .vertical)
                    .font(.system(size: 14)).textFieldStyle(.plain).lineLimit(1...4)
                    .focused($composing)
                    .onKeyPress(.return) {
                        Task { await studio.send() }
                        return .handled
                    }
                Button { Task { await studio.send() } } label: {
                    Image(systemName: "arrow.up").font(.system(size: 14, weight: .semibold))
                        .frame(width: 33, height: 33)
                        .background(aubergine, in: RoundedRectangle(cornerRadius: 8))
                        .foregroundStyle(.white)
                }.buttonStyle(.plain).accessibilityLabel("Send message")
                    .disabled(!studio.ready || studio.busy ||
                              (studio.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && studio.photo == nil))
            }
            .padding(9).padding(.leading, 5)
            .background(.white, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(line))
            if let source = studio.source {
                Text(source).font(.system(size: 10)).foregroundStyle(muted)
            }
        }.padding(.horizontal, 27).padding(.bottom, 22).padding(.top, 12)
    }

    private var preview: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(studio.mode == .design ? "Design sketch" : "Outfit matches")
                    .font(.system(size: 21, design: .serif))
                if studio.mode == .design {
                    if let piece = studio.concept {
                        expandable(.jewellery(piece)) {
                            Sketch(piece: piece.piece, tone: piece.tone, accent: piece.accent, style: piece.style)
                                .aspectRatio(1.08, contentMode: .fit)
                        }
                        Text(piece.title).font(.system(size: 23, design: .serif))
                        Text(metadata(piece)).font(.system(size: 12)).foregroundStyle(muted)
                        if let description = piece.description {
                            Text(description).font(.system(size: 13)).lineSpacing(4).textSelection(.enabled)
                        }
                    } else {
                        expandable(.sample) {
                            Sketch(piece: "necklace", tone: "#b68b50", accent: "#60796d", style: "classic")
                                .aspectRatio(1.08, contentMode: .fit)
                        }
                        Text("Your sketch will appear here").font(.system(size: 17, design: .serif))
                        Text("Share the piece, metal and style you have in mind.")
                            .font(.system(size: 12)).foregroundStyle(muted).lineSpacing(3)
                    }
                } else {
                    if let photo = studio.photo {
                        expandable(.outfit(photo)) {
                            Image(nsImage: photo.image)
                                .resizable().interpolation(.high).scaledToFit()
                                .frame(maxWidth: .infinity)
                                .aspectRatio(1, contentMode: .fit)
                                .background(line, in: RoundedRectangle(cornerRadius: 12))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    if studio.matches.isEmpty {
                        Text("Suggested pieces will appear here.")
                            .font(.system(size: 13)).foregroundStyle(muted)
                        if studio.photo != nil {
                            Button("Match this outfit") { Task { await studio.send() } }
                                .buttonStyle(.borderedProminent).tint(aubergine).disabled(studio.busy || !studio.ready)
                        }
                    }
                    ForEach(studio.matches) { piece in
                        Button { showImage(.jewellery(piece)) } label: {
                            HStack(alignment: .top, spacing: 10) {
                                Sketch(piece: piece.piece, tone: piece.tone, accent: piece.accent, style: piece.style)
                                    .frame(width: 62, height: 67)
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(piece.title).font(.system(size: 14, weight: .semibold))
                                    Text(metadata(piece)).font(.system(size: 11)).foregroundStyle(muted)
                                    if let reason = piece.reason {
                                        Text(reason).font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                                Spacer(minLength: 0)
                            }.padding(9).background(.white, in: RoundedRectangle(cornerRadius: 10))
                        }.buttonStyle(.plain)
                    }
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
        }.background(Color(hex: "#f2ece8"))
    }

    private var inventory: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                Text("Inventory").font(.system(size: 38, design: .serif))
                Text("\(studio.inventory.count) sample pieces")
                    .font(.system(size: 14)).foregroundStyle(muted)
                if let error = studio.error {
                    Text(error).font(.system(size: 12)).foregroundStyle(Color(hex: "#9b3445"))
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 183), spacing: 16)], spacing: 16) {
                    ForEach(studio.inventory) { piece in
                        Button { showImage(.jewellery(piece)) } label: {
                            VStack(alignment: .leading, spacing: 7) {
                                Sketch(piece: piece.piece, tone: piece.tone, accent: piece.accent, style: piece.style)
                                    .frame(height: 140)
                                Text(piece.title).font(.system(size: 18, design: .serif))
                                Text(metadata(piece)).font(.system(size: 12)).foregroundStyle(muted)
                            }.padding(10).background(.white, in: RoundedRectangle(cornerRadius: 12))
                        }.buttonStyle(.plain)
                    }
                }
            }.padding(27)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func metadata(_ piece: Piece) -> String {
        var values = [piece.metal.capitalized]
        if let stone = piece.stone, stone != "no stone" { values.append(stone.capitalized) }
        if let price = piece.price { values.append("$\(price)") }
        return values.joined(separator: "  ·  ")
    }
}

private enum PreviewAsset {
    case outfit(OutfitPhoto)
    case jewellery(Piece)
    case sample

    var title: String {
        switch self {
        case .outfit(let photo): return photo.name
        case .jewellery(let piece): return piece.title
        case .sample: return "Example pendant sketch"
        }
    }

    var note: String? {
        switch self {
        case .jewellery(let piece): return piece.reason ?? piece.description ?? piece.detail
        default: return nil
        }
    }

    @ViewBuilder var artwork: some View {
        switch self {
        case .outfit(let photo):
            Image(nsImage: photo.image)
                .resizable().interpolation(.high).scaledToFit()
                .accessibilityLabel("Outfit photo")
        case .jewellery(let piece):
            Sketch(piece: piece.piece, tone: piece.tone, accent: piece.accent, style: piece.style)
        case .sample:
            Sketch(piece: "necklace", tone: "#b68b50", accent: "#60796d", style: "classic")
        }
    }
}

private struct DetailPreview: View {
    let asset: PreviewAsset
    @State private var zoom = 1.0

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text(asset.title).font(.system(size: 16, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 16)
                Button("Fit") { zoom = 1 }
                    .help("Fit the image to the window")
                Slider(value: $zoom, in: 1...3, step: 0.05) {
                    Text("Zoom")
                }.labelsHidden().frame(width: 115)
                Text("\(Int((zoom * 100).rounded()))%")
                    .monospacedDigit()
                    .frame(width: 42, alignment: .trailing)
                    .accessibilityLabel("Zoom \(Int((zoom * 100).rounded())) percent")
            }.padding(12)
            Divider()
            GeometryReader { geometry in
                ScrollView([.horizontal, .vertical]) {
                    asset.artwork
                        .frame(width: max(1, geometry.size.width - 24) * zoom,
                               height: max(1, geometry.size.height - 24) * zoom)
                        .padding(12)
                }
                .background(Color(hex: "#e9e1da"))
            }
            if let note = asset.note {
                Text(note).font(.system(size: 13)).lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(12)
            }
        }.foregroundStyle(ink).background(paper).preferredColorScheme(.light)
    }
}

struct Sketch: View {
    let piece, tone, accent, style: String

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 160
            var drawing = context
            drawing.translateBy(x: size.width / 2, y: size.height / 2)
            drawing.scaleBy(x: scale, y: scale)
            let metal = Color(hex: tone)
            let stone = Color(hex: accent.isEmpty ? tone : accent)
            let width: CGFloat = style == "statement" ? 5.5 : 3.2
            let glow = Path(ellipseIn: CGRect(x: -63, y: -63, width: 126, height: 126))
            drawing.stroke(glow, with: .color(metal.opacity(0.19)), lineWidth: 0.5)

            func rim(_ path: Path, width: CGFloat) {
                drawing.stroke(path, with: .color(metal.opacity(0.3)), style: StrokeStyle(lineWidth: width + 2, lineCap: .round))
                drawing.stroke(path, with: .color(metal), style: StrokeStyle(lineWidth: width, lineCap: .round))
                drawing.stroke(path, with: .color(.white.opacity(0.58)), lineWidth: 0.65)
            }

            func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h))
            }

            func jewel(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
                let shape = oval(x, y, w, h)
                if !accent.isEmpty {
                    drawing.fill(shape, with: .radialGradient(
                        Gradient(colors: [.white.opacity(0.9), stone, stone.opacity(0.75)]),
                        center: CGPoint(x: x - w * 0.19, y: y - h * 0.24), startRadius: 0, endRadius: w * 0.8))
                }
                rim(shape, width: 1.5)
                if !accent.isEmpty && accent != "#f3e5ca" {
                    let facet = Path { path in
                        path.move(to: CGPoint(x: x, y: y - h * 0.36))
                        path.addLine(to: CGPoint(x: x + w * 0.3, y: y))
                        path.addLine(to: CGPoint(x: x, y: y + h * 0.36))
                        path.addLine(to: CGPoint(x: x - w * 0.3, y: y))
                        path.closeSubpath()
                    }
                    drawing.stroke(facet, with: .color(.white.opacity(0.45)), lineWidth: 0.65)
                }
            }

            switch piece {
            case "necklace":
                let chain = Path { path in
                    path.move(to: CGPoint(x: -53, y: -40))
                    path.addQuadCurve(to: CGPoint(x: 0, y: 24), control: CGPoint(x: -40, y: 12))
                    path.addQuadCurve(to: CGPoint(x: 53, y: -40), control: CGPoint(x: 40, y: 12))
                }
                rim(chain, width: width * 0.5)
                rim(oval(0, 27, 7, 12), width: 1.2)
                jewel(0, 42, width * 4.8, width * 6.5)
            case "earrings":
                for x in [-22.0, 22.0] {
                    if style == "minimal" {
                        rim(oval(x, 1, 21, 43), width: width)
                    } else if style == "classic" {
                        jewel(x, 0, 16, 17)
                    } else {
                        rim(oval(x, -17, 9, 12), width: 1.9)
                        rim(oval(x, 4, 22, 38), width: 2.2)
                        jewel(x, 13, 14, 23)
                    }
                }
            case "ring":
                rim(oval(0, 10, 68, 47), width: width * 1.25)
                if !accent.isEmpty { jewel(0, -13, 24, 16) }
            default:
                rim(oval(0, 0, 88, 55), width: width * 1.15)
                rim(oval(0, -2, 82, 49), width: 1.1)
                if !accent.isEmpty { jewel(0, 26, 12, 8) }
            }
        }
        .background(
            RadialGradient(colors: [Color(hex: "#fcf8f0"), Color(hex: "#e5d9ce")],
                           center: .center, startRadius: 0, endRadius: 190),
            in: RoundedRectangle(cornerRadius: 12)
        )
        .accessibilityHidden(true)
    }
}
