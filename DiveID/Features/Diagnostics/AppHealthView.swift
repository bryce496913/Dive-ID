import SwiftUI

/// The health report to read, and to share as a file after a session on the phone.
struct AppHealthView: View {
    let catalog: any MarineSpeciesCatalogRepository
    let saved: any SavedIdentificationRepository
    var events = AppHealthEvents.shared
    @State private var report: AppHealthReport?
    @State private var files: [URL] = []
    @State private var problem: String?
    @State private var progress: (done: Int, of: Int)?
    @State private var checking: Task<Void, Never>?
    @Environment(\.speciesIllustrations) private var illustrations

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppTheme.Spacing.l) {
                Text("Use the app first, then share this. It has counts, times and versions, and nothing you wrote, photographed or logged. Nothing is sent unless you share it.")
                    .font(.subheadline).foregroundStyle(Color.appTextSecondary)
                pictureCheck
                if !files.isEmpty {
                    ShareLink(items: files) { Label("Share Report", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity, minHeight: 44) }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("shareHealthReport")
                }
                if let problem { Text(problem).foregroundStyle(Color.appError) }
                if let report {
                    Text(report.text)
                        .font(.footnote.monospaced())
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .appCard()
                        .accessibilityIdentifier("healthReport")
                } else {
                    LoadingStateView(message: "Looking at the app…")
                }
            }
            .padding()
        }
        .appScreenBackground()
        .navigationTitle("App Health")
        .navigationBarTitleDisplayMode(.inline)
        .task { await refresh() }
        .onDisappear { checking?.cancel() }
    }

    @ViewBuilder private var pictureCheck: some View {
        if let progress {
            ProgressView(value: Double(progress.done), total: Double(max(progress.of, 1))) { Text("Checking \(progress.done) of \(progress.of) files") }
                .accessibilityIdentifier("pictureCheckProgress")
        } else {
            Button { check() } label: { Label("Check Every Picture", systemImage: "photo.stack").frame(maxWidth: .infinity, minHeight: 44) }
                .buttonStyle(.bordered)
                .disabled(report == nil || illustrations.isEmpty)
                .accessibilityHint("Opens each illustration with this phone's decoder. It can take a minute.")
                .accessibilityIdentifier("checkEveryPicture")
        }
    }

    private func check() {
        progress = (0, 2 * illustrations.primaries.count)
        let store = illustrations.store
        checking = Task {
            let result = await IllustrationCheck.run(store) { done, all in progress = (done, all) }
            events.check = result
            progress = nil
            await refresh()
        }
    }

    private func refresh() async {
        let made = await AppHealthReport.collect(catalog: catalog, illustrations: illustrations.store, saved: saved, engine: Self.engine)
        guard !Task.isCancelled else { return }
        report = made
        do { files = try made.write(); problem = nil } catch { files = []; problem = "The report file couldn't be written. Check the storage left on this device." }
    }

    /// The same settings the app reads when it opens.
    private static var engine: DescriptionRetrievalEngine {
#if DEBUG
        UserDefaults.standard.bool(forKey: "DiveIDExperimentalSemanticSearch") ? .experimentalCoreML
            : UserDefaults.standard.bool(forKey: "DiveIDPreviousSearch") ? .productionBM25 : .productionDefault
#else
        .productionDefault
#endif
    }
}
