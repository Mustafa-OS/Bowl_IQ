import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Where you are in the app.
///
/// Film is not in here. It is not a place you go — it is the thing you do,
/// which is why it is a button sitting on top of the bar rather than a fifth
/// equal tab.
enum MainTab: Hashable, CaseIterable {
    case map, discover, history, profile

    var title: String {
        switch self {
        case .map:      "Map"
        case .discover: "Discover"
        case .history:  "History"
        case .profile:  "Profile"
        }
    }

    var symbol: String {
        switch self {
        case .map:      "map"
        case .discover: "square.stack"
        case .history:  "clock.arrow.circlepath"
        case .profile:  "person"
        }
    }

    /// SF Symbols mostly offer a filled twin; the few that don't are the same
    /// name, which is harmless.
    var filledSymbol: String {
        switch self {
        case .map:      "map.fill"
        case .discover: "square.stack.fill"
        case .history:  "clock.arrow.circlepath"
        case .profile:  "person.fill"
        }
    }
}

struct MainShell: View {
    @Environment(AppModel.self) private var model
    @State private var tab: MainTab = MainShell.startingTab
    @State private var showingFilm = ProcessInfo.processInfo.arguments.contains("-film")
    @State private var showingNets = ProcessInfo.processInfo.arguments.contains("-nets")

    /// Demo and screenshot deep link: -tab discover|map|history|profile.
    static var startingTab: MainTab {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-tab"), i + 1 < args.count else { return .map }
        return MainTab.allCases.first { $0.title.lowercased() == args[i + 1].lowercased() }
            ?? .map
    }

    var body: some View {
        ZStack {
            PitchBackground()

            Group {
                switch tab {
                case .map:      ClubMapView()
                case .discover: DiscoverView()
                case .history:  HistoryView()
                case .profile:  ProfileView()
                }
            }
            .safeAreaPadding(.bottom, BowlTabBar.height)
        }
        // The bar is an overlay rather than a `safeAreaInset`: an inset view
        // is not allowed to ignore the safe area, so its material stopped
        // short of the home indicator and the feed showed through the gap.
        .overlay(alignment: .bottom) {
            BowlTabBar(selection: $tab) { showingFilm = true }
        }
        .sheet(isPresented: $showingFilm) { FilmSheet() }
        // Deep link straight into a session, for testing and for demos.
        .fullScreenCover(isPresented: $showingNets) {
            NetsModeView { showingNets = false }
        }
        .overlay { if showingWatch { WatchPreview() } }
        // Parse the coastline once, before the first feed card asks for it.
        .task { MapAtlas.shared.load() }
    }

    /// -watch renders the watch app's own view at watch size on the phone.
    /// A watch simulator runtime is a separate multi-gigabyte download, and
    /// the layout should not go unchecked for want of it. The view here is
    /// the file the watch target compiles, not a copy of it.
    private var showingWatch: Bool {
        ProcessInfo.processInfo.arguments.contains("-watch")
    }
}

/// The watch app's screen, framed, for checking it from the phone.
private struct WatchPreview: View {
    /// Apple Watch Series 10, 46mm, in points.
    private static let screen = CGSize(width: 208, height: 248)

    var body: some View {
        ZStack {
            Color.black.opacity(0.9).ignoresSafeArea()

            VStack(spacing: Space.xl) {
                frame(.init(balls: 4, lastMPH: 63, fastestMPH: 71, finished: false))
                frame(.init(balls: 6, lastMPH: 71, fastestMPH: 71, finished: true))
            }
        }
    }

    private func frame(_ state: NetsSnapshot) -> some View {
        WatchSessionView(state: state)
            .frame(width: Self.screen.width, height: Self.screen.height)
            .clipShape(RoundedRectangle(cornerRadius: 48, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 48, style: .continuous)
                    .strokeBorder(Theme.cream.opacity(0.14), lineWidth: 1)
            }
    }
}

/// The bar. Built by hand because the native one cannot raise its middle
/// item, and the raised middle item is the whole point.
///
/// Icons only. A label under every icon is four words of chrome on a screen
/// whose job is to show cricket, and a map, a stack, a clock and a face do
/// not need explaining twice. The last item is you — your initials in a ring
/// rather than a generic silhouette, so the bar has one thing on it that
/// belongs to this phone and nobody else's.
struct BowlTabBar: View {
    @Binding var selection: MainTab
    var onFilm: () -> Void

    @Environment(AppModel.self) private var model

    /// What the content above has to clear.
    static let height: CGFloat = 58 + Space.xxl
    private static let bar: CGFloat = 58
    private static let ball: CGFloat = 60

    var body: some View {
        ZStack(alignment: .top) {
            HStack(spacing: 0) {
                item(.map)
                item(.discover)
                // The gap the ball sits in.
                Color.clear.frame(width: Self.ball + Space.lg)
                item(.history)
                avatarItem
            }
            .frame(height: Self.bar)
            .frame(maxWidth: .infinity)
            // Reach past the home indicator so the glass runs to the very
            // bottom edge, with the items sitting above it.
            .padding(.bottom, Space.xxl)
            .barGlass()
            .overlay(alignment: .top) {
                Rectangle().fill(Color.separator).frame(height: 1)
            }

            filmButton
                .offset(y: -Self.ball / 2.4)
        }
        .ignoresSafeArea(edges: .bottom)
    }

    private func item(_ tab: MainTab) -> some View {
        let active = selection == tab
        return Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { selection = tab }
        } label: {
            VStack(spacing: Space.xs) {
                Image(systemName: active ? tab.filledSymbol : tab.symbol)
                    .font(.system(size: 22, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(active ? Color.textPrimary
                                            : Color.textPrimary.opacity(0.4))
                    .symbolEffect(.bounce, value: active)
                // The only thing marking the selection, now the words are
                // gone. Gold, because gold is what this app uses to say
                // "this one".
                Circle()
                    .fill(active ? Color.gold : .clear)
                    .frame(width: 5, height: 5)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .accessibilityLabel(tab.title)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: selection)
    }

    /// You, as a tab.
    private var avatarItem: some View {
        let active = selection == .profile
        return Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                selection = .profile
            }
        } label: {
            VStack(spacing: Space.xs) {
                ZStack {
                    Circle().fill(Color.elevated)
                    Circle().strokeBorder(active ? Color.gold
                                                 : Color.textPrimary.opacity(0.25),
                                          lineWidth: 1.5)
                    Text(initials)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(active ? Color.textPrimary
                                                : Color.textPrimary.opacity(0.55))
                }
                .frame(width: 26, height: 26)
                Circle()
                    .fill(active ? Color.gold : .clear)
                    .frame(width: 5, height: 5)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .accessibilityLabel("Profile")
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private var initials: String {
        let parts = model.displayName.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first }.map(String.init)
        return letters.isEmpty ? "?" : letters.joined().uppercased()
    }

    /// A cricket ball. Red, with a seam.
    ///
    /// It replaced a camera icon in a red circle. A camera says "this app
    /// takes video"; a ball says what the video is of, and it is the one
    /// control on the screen that is always the answer.
    private var filmButton: some View {
        Button(action: onFilm) {
            CricketBall(size: Self.ball)
                .modifier(Pulsing())
        }
        .buttonStyle(FilmPressStyle())
        .accessibilityLabel("New delivery")
        .sensoryFeedback(.impact(weight: .medium), trigger: selection)
    }
}

private struct FilmPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6),
                       value: configuration.isPressed)
    }
}

// MARK: - What the Film button opens

/// One row of the Film sheet. A view rather than a method on the sheet,
/// because `PhotosPicker` builds its label outside the sheet's isolation and
/// a method's result cannot cross that boundary.
struct FilmOptionLabel: View {
    let title: String
    let detail: String
    let symbol: String
    var prominent = false

    var body: some View {
        HStack(spacing: Space.lg) {
            Image(systemName: symbol)
                .font(.title3)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(prominent ? Color.textPrimary : Color.tan)
                .frame(width: 44, height: 44)
                .background(prominent ? Color.ballRed : Color.elevated, in: Circle())

            VStack(alignment: .leading, spacing: Space.xs) {
                Text(title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.textPrimary)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .card()
    }
}

/// Three ways to get a delivery in. Nets Mode first, because it is the one
/// that does not need anyone to hold the phone.
struct FilmSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var photoItem: PhotosPickerItem?
    @State private var showingNets = false
    @State private var showingCamera = false
    @State private var showingFiles = false
    @State private var showingSamples = false
    @State private var importing = false

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            Text("New delivery")
                .font(.title)
                .foregroundStyle(Color.textPrimary)
                .padding(.bottom, Space.xs)

            option(title: "Nets Mode", detail: "Prop the phone up and bowl an over. Hands free.",
                   symbol: "sportscourt.fill", prominent: true) {
                showingNets = true
            }

            option(title: "Record", detail: "Film one delivery yourself.",
                   symbol: "video.fill") {
                showingCamera = true
            }

            PhotosPicker(selection: $photoItem, matching: .videos, photoLibrary: .shared()) {
                FilmOptionLabel(title: importing ? "Loading clip" : "Pre-recorded video",
                                detail: "Measure a delivery you filmed earlier.",
                                symbol: "photo.stack.fill")
            }
            .disabled(importing)

            option(title: "From Files", detail: "A clip from iCloud Drive or anywhere else.",
                   symbol: "folder.fill") {
                showingFiles = true
            }

            option(title: "Try a sample", detail: "Real footage that ships with the app.",
                   symbol: "play.rectangle.fill") {
                showingSamples = true
            }

            Spacer(minLength: 0)
        }
        .screenPadding()
        .padding(.top, Space.xl)
        .padding(.bottom, Space.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pitchBackground()
        .presentationDetents([.height(600), .large])
        .presentationBackground(Color.backdrop)
        .presentationDragIndicator(.visible)
        .fullScreenCover(isPresented: $showingNets) {
            NetsModeView { dismiss() }
        }
        .fullScreenCover(isPresented: $showingCamera) {
            CaptureView { url in
                showingCamera = false
                dismiss()
                model.analyse(url: url, name: "Your delivery")
            } onCancel: {
                showingCamera = false
            }
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            importing = true
            Task { await load(item) }
        }
        // A clip that never went through Photos — AirDropped from a coach,
        // exported from an editor, sitting in iCloud Drive.
        .fileImporter(isPresented: $showingFiles, allowedContentTypes: [.movie, .video]) { result in
            guard case .success(let picked) = result else { return }
            // A file outside the app's own container needs the sandbox opened
            // for as long as it takes to copy it in.
            let opened = picked.startAccessingSecurityScopedResource()
            defer { if opened { picked.stopAccessingSecurityScopedResource() } }
            let copy = FileManager.default.temporaryDirectory
                .appendingPathComponent("files-\(UUID().uuidString).\(picked.pathExtension)")
            guard (try? FileManager.default.copyItem(at: picked, to: copy)) != nil else { return }
            dismiss()
            model.analyse(url: copy, name: picked.deletingPathExtension().lastPathComponent)
        }
        .sheet(isPresented: $showingSamples) {
            SampleClipSheet { clip in
                showingSamples = false
                guard let url = clip.url else { return }
                dismiss()
                model.analyse(url: url, name: clip.title)
            }
        }
    }

    private func option(title: String, detail: String, symbol: String,
                        prominent: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            FilmOptionLabel(title: title, detail: detail, symbol: symbol,
                            prominent: prominent)
        }
        .buttonStyle(.plain)
    }

    private func load(_ item: PhotosPickerItem) async {
        defer { importing = false; photoItem = nil }
        guard let data = try? await item.loadTransferable(type: Data.self) else { return }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("import-\(UUID().uuidString).mov")
        guard (try? data.write(to: url)) != nil else { return }
        dismiss()
        model.analyse(url: url, name: "Your clip")
    }
}
