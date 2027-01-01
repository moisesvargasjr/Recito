//
//  BibleSetupSheet.swift
//  Recito
//
//  Walks through getting the Bible file: download it from jw.org, find it in
//  Files, pick it. Done once.
//

import SwiftUI
import UniformTypeIdentifiers

struct BibleSetupSheet: View {
    @ObservedObject var library: BibleLibrary
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var isPicking = false
    @State private var isFindingLink = false
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            Form {
                if library.isInstalled { installedSection } else { steps }
            }
            .navigationTitle("Bible Text")
            .navigationBarTitleDisplayMode(.inline)
            .pinnedNavigationBar()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .accessibilityIdentifier(AXID.Bible.done)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AXID.Bible.setup)
        .fileImporter(isPresented: $isPicking, allowedContentTypes: [.epub]) { result in
            switch result {
            case .success(let url): install(url)
            case .failure(let error): problem = error.localizedDescription
            }
        }
    }

    @ViewBuilder private var steps: some View {
        Section {
            Text("Recito can show just the verse, in large type and without internet. It uses the free Bible file from jw.org, which you download once.")
                .foregroundStyle(Theme.ink)
        }
        Section {
            Button(action: download) {
                row("Download the Bible", symbol: "arrow.down.circle", isBusy: isFindingLink)
            }
            .disabled(isFindingLink)
            .accessibilityIdentifier(AXID.Bible.download)
        } header: {
            Text("Step 1")
        } footer: {
            Text("Safari asks if you want to download “nwt_S.epub” (15 MB). Tap Download. A small arrow next to the address shows it working. The file goes to the Downloads folder in the Files app.")
        }
        Section {
            Button { isPicking = true } label: {
                row("Choose the File", symbol: "folder", isBusy: library.isInstalling)
            }
            .disabled(library.isInstalling)
            .accessibilityIdentifier(AXID.Bible.choose)
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(Theme.warning)
            }
        } header: {
            Text("Step 2")
        } footer: {
            Text("When it's done, come back here and choose the file: tap Browse, open Downloads, then tap “nwt_S.epub”. Downloads can be in iCloud Drive or On My \(UIDevice.current.model).\n\nRecito keeps its own copy, so you can delete the download afterwards.")
        }
    }

    private var installedSection: some View {
        Section {
            Label("The Bible text is ready", systemImage: "checkmark.circle.fill")
                .foregroundStyle(Theme.good)
            Button("Remove Bible Text", role: .destructive) {
                do { try library.remove() } catch { problem = error.localizedDescription }
            }
            .accessibilityIdentifier(AXID.Bible.remove)
        } footer: {
            Text("Verses open as plain text, even without internet. If you remove it, they open as jw.org pages instead.")
        }
    }

    private func row(_ title: String, symbol: String, isBusy: Bool) -> some View {
        HStack {
            Label(title, systemImage: symbol)
            Spacer()
            if isBusy { ProgressView() }
        }
    }

    private func download() {
        isFindingLink = true
        Task {
            let link = await BibleDownloadLink.current()
            isFindingLink = false
            openURL(link)
        }
    }

    private func install(_ url: URL) {
        problem = nil
        Task {
            do { try await library.install(from: url) } catch { problem = error.localizedDescription }
        }
    }
}
