import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

/// The user's past consent decisions, newest first, with what they saw each
/// time and a button to export them as a JSON file.
///
/// Shows only the latest decision per provider unless
/// ``AIConsentManager/keepsHistory`` is on. Nothing leaves the device unless
/// the user shares the file themselves.
public struct AIConsentHistoryView: View {
    private let manager: AIConsentManager

    @Environment(\.aiConsentIsInSheet) private var isInSheet

    /// Creates the history view.
    public init(_ manager: AIConsentManager) {
        self.manager = manager
    }

    public var body: some View {
        List {
            ForEach(manager.history) { record in
                HistoryRow(record: record)
            }
        }
        .overlay {
            if manager.history.isEmpty {
                ContentUnavailableView {
                    Label {
                        Text("No decisions yet", bundle: #bundle,
                             comment: "Empty consent history title.")
                    } icon: {
                        Image(systemName: "clock")
                    }
                } description: {
                    Text("Your choices about sharing data with AI services will appear here.", bundle: #bundle,
                         comment: "Empty consent history description.")
                }
            }
        }
        .navigationTitle(Text("Consent history", bundle: #bundle,
                              comment: "Title of the consent history screen."))
        .toolbar {
            if !isInSheet {
                ToolbarItem { exportLink }
            }
        }
        // In the macOS sheet there is no toolbar: Export goes under the list.
        .safeAreaInset(edge: .bottom) {
            if isInSheet, !manager.history.isEmpty {
                HStack {
                    exportLink
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
            }
        }
    }

    @ViewBuilder private var exportLink: some View {
        if !manager.history.isEmpty, let data = try? manager.exportHistory() {
            ShareLink(
                item: ConsentHistoryFile(data: data),
                preview: SharePreview(Text("AI consent history", bundle: #bundle,
                                           comment: "Name of the exported consent history file in the share sheet."))
            ) {
                Label {
                    Text("Export", bundle: #bundle,
                         comment: "Button that exports the consent history as a file.")
                } icon: {
                    Image(systemName: "square.and.arrow.up")
                }
            }
        }
    }
}

private struct HistoryRow: View {
    let record: ConsentRecord

    var body: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: record.disclosure.purpose)
                Text("Sent: \(record.disclosure.dataSent.formatted())", bundle: #bundle,
                     comment: "History detail. %@ is a list of data that was sent.")
                if !record.disclosure.dataNotSent.isEmpty {
                    Text("Not sent: \(record.disclosure.dataNotSent.formatted())", bundle: #bundle,
                         comment: "History detail. %@ is a list of data that was not sent.")
                }
                Text("Disclosure version \(record.disclosureVersion)", bundle: #bundle,
                     comment: "History detail. %lld is the disclosure version number.")
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: record.disclosure.providerName)
                    .font(.headline)
                HStack {
                    DecisionText(decision: record.decision)
                    Text(record.date, format: .dateTime.day().month().year().hour().minute())
                        .foregroundStyle(.secondary)
                }
                .font(.subheadline)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

private struct DecisionText: View {
    let decision: ConsentRecord.Decision

    var body: some View {
        switch decision {
        case .granted:
            Text("Allowed", bundle: #bundle, comment: "History entry: the user allowed sending data.")
        case .denied:
            Text("Declined", bundle: #bundle, comment: "History entry: the user tapped Not now.")
        case .revoked:
            Text("Turned off", bundle: #bundle, comment: "History entry: the user withdrew consent.")
        }
    }
}

/// The exported history as a `.json` file for `ShareLink`.
struct ConsentHistoryFile: Transferable {
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { $0.data }
            .suggestedFileName("AI consent history.json")
    }
}
