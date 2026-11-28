import SwiftUI

@main
struct BowlIQApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .preferredColorScheme(.dark)
                .tint(Color.seam)
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var screen: Screen =
        ProcessInfo.processInfo.arguments.contains("-analyse") ? .analyse : .discover

    /// Named Screen, not Tab: SwiftUI has its own Tab and the two collide.
    enum Screen: Hashable { case discover, analyse }

    var body: some View {
        ZStack {
            Color.backdrop.ignoresSafeArea()

            switch model.stage {
            case .home:
                // Two tabs, and that is the whole of the navigation. The map
                // is what the app is; everything else is one button.
                TabView(selection: $screen) {
                    Tab(value: Screen.discover) {
                        ClubMapView()
                    } label: {
                        Label("Discover", systemImage: "map.fill")
                    }

                    Tab(value: Screen.analyse) {
                        HomeView()
                    } label: {
                        Label("Analyse", systemImage: "figure.cricket")
                    }
                }
                .tint(Color.seam)
                .transition(.opacity)
            case .analysing(let name):
                AnalysingView(name: name)
                    .transition(.opacity)
            case .results:
                if let analysis = model.analysis {
                    ResultsView(analysis: analysis)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            case .failed(let message):
                FailureView(message: message)
                    .transition(.opacity)
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: model.stage)
    }
}

/// Reading a clip takes a few seconds, so say what is happening rather than
/// spinning. The stages are real: they are the passes the pipeline makes.
struct AnalysingView: View {
    let name: String
    @Environment(AppModel.self) private var model

    private var stageText: String {
        switch model.progress {
        case ..<0.08:  "Reading the clip"
        case ..<0.95:  "Finding the bowler, frame by frame"
        default:       "Measuring the action"
        }
    }

    var body: some View {
        VStack(spacing: Space.xl) {
            Spacer()

            ZStack {
                Circle()
                    .stroke(Color.separator, lineWidth: 3)
                Circle()
                    .trim(from: 0, to: model.progress)
                    .stroke(Color.seam, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.spring(response: 0.4, dampingFraction: 0.9),
                               value: model.progress)
                Text("\(Int(model.progress * 100))")
                    .font(.figure(TypeSize.title))
                    .foregroundStyle(Color.textPrimary)
            }
            .frame(width: 104, height: 104)

            VStack(spacing: Space.sm) {
                Text(stageText)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.textPrimary)
                Text(name)
                    .font(.subheadline)
                    .foregroundStyle(Color.textSecondary)
            }

            Text("All on this phone. Nothing is uploaded.")
                .font(.caption)
                .foregroundStyle(Color.textSecondary)

            Spacer()
        }
        .padding(Space.xl)
    }
}

struct FailureView: View {
    let message: String
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: Space.lg) {
            Spacer()
            Image(systemName: "exclamationmark.triangle")
                .font(.title)
                .foregroundStyle(Color.flame)
            Text("Couldn't measure this one")
                .font(.title)
                .foregroundStyle(Color.textPrimary)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Color.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button("Try another clip") { model.reset() }
                .buttonStyle(PrimaryButtonStyle())
        }
        .padding(Space.xl)
    }
}
