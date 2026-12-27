#if DEBUG || DIVEID_INTERNAL
import SwiftUI

/// Debug and Internal only: how a description search reached its results. The report is made
/// when the panel is opened, is never stored and never leaves the device.
struct IdentificationDiagnosticsPanel: View {
    let load: @MainActor () async -> String
    @State private var isExpanded = false
    @State private var report: String?

    var body: some View {
        DisclosureGroup("Identification diagnostics", isExpanded: $isExpanded) {
            Text(report ?? "Working…")
                .font(.caption2.monospaced())
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("identificationDiagnosticsReport")
        }
        .font(.footnote)
        .padding(AppTheme.Spacing.s)
        .appCard()
        .accessibilityIdentifier("identificationDiagnostics")
        .task(id: isExpanded) { if isExpanded, report == nil { report = await load() } }
    }
}
#endif
