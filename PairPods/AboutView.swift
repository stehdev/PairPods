//
//  AboutView.swift
//  PairPods
//
//  Created by Pawel Wozniak on 24/02/2025.
//

import SwiftUI

struct AboutView: View {
    private let version = Bundle.main.object(forInfoDictionaryKey: "PairPodsDisplayVersion") as? String ?? "Unknown"
    #if DEBUG
        private let configuration = "Debug"
    #else
        private let configuration = "Release"
    #endif

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 6) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 64, height: 64)
                    .accessibilityHidden(true)
                Text("PairPods")
                    .font(.title.bold())
                Text("Share audio across headphones")
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 4) {
                Text("Version \(version) · \(configuration)")
                    .font(.headline)
                #if DEBUG
                    if !BuildRevision.value.isEmpty {
                        Text("Commit \(BuildRevision.value)")
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                #endif
            }
            .textSelection(.enabled)

            Link("View this fork on GitHub", destination: URL(string: "https://github.com/stehdev/PairPods")!)

            Text("Based on PairPods by Pawel Wozniak")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(width: 320)
    }
}
