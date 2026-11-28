import SwiftUI

@main
struct BowlIQApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .preferredColorScheme(.dark)
                .tint(Color.pitch)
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
            Color.ground.ignoresSafeArea()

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
                .tint(Color.pitch)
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
        .animation(.smooth(duration: 0.35), value: model.stage)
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
        VStack(spacing: 22) {
            Spacer()

            ZStack {
                Circle()
                    .stroke(Color.hairline, lineWidth: 3)
                Circle()
                    .trim(from: 0, to: model.progress)
                    .stroke(Color.pitch, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.2), value: model.progress)
                Text("\(Int(model.progress * 100))")
                    .font(.readout(26, .bold))
                    .foregroundStyle(Color.bone)
            }
            .frame(width: 104, height: 104)

            VStack(spacing: 6) {
                Text(stageText)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.bone)
                Text(name)
                    .font(.system(size: 13))
                    .foregroundStyle(Color.bone.opacity(0.5))
            }

            Text("All on this phone. Nothing is uploaded.")
                .font(.system(size: 12))
                .foregroundStyle(Color.bone.opacity(0.35))

            Spacer()
        }
        .padding(28)
    }
}

struct FailureView: View {
    let message: String
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 32))
                .foregroundStyle(Color.tele)
            Text("Couldn't measure this one")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(Color.bone)
            Text(message)
                .font(.system(size: 14))
                .foregroundStyle(Color.bone.opacity(0.6))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button("Try another clip") { model.reset() }
                .buttonStyle(PitchButtonStyle())
        }
        .padding(28)
    }
}
