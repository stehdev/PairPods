//
//  AboutView.swift
//  PairPods
//
//  Created by Pawel Wozniak on 24/02/2025.
//

import Sparkle
import SwiftUI

struct AboutView: View {
    @StateObject private var updaterViewModel = UpdaterViewModel()
    private let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown"
    private let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "Unknown"

    var body: some View {
        VStack(spacing: 16) {
            // App info section
            VStack(spacing: 8) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 64, height: 64)
                    .accessibilityHidden(true)

                Text("PairPods")
                    .font(.title)
                    .bold()
                Text("Version \(version) (Build \(build))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("Made with ❤️ by Pawel Wozniak")
                    .font(.subheadline)
            }

            Divider()

            // Links section
            VStack(alignment: .leading, spacing: 10) {
                // GitHub Repository
                Button(action: {
                    NSWorkspace.shared.open(URL(string: "https://github.com/wozniakpawel/PairPods")!)
                }, label: {
                    HStack(spacing: 8) {
                        Image(systemName: "chevron.left.forwardslash.chevron.right")
                            .imageScale(.medium)
                            .foregroundStyle(.blue)
                            .frame(width: 20, alignment: .center)
                        Text("View code on GitHub")
                    }
                    .frame(width: 200, alignment: .leading)
                })
                .buttonStyle(.link)

                // GitHub Sponsor
                Button(action: {
                    NSWorkspace.shared.open(URL(string: "https://github.com/sponsors/wozniakpawel")!)
                }, label: {
                    HStack(spacing: 8) {
                        Image(systemName: "heart.fill")
                            .imageScale(.medium)
                            .foregroundStyle(.pink)
                            .frame(width: 20, alignment: .center)
                        Text("Sponsor on GitHub")
                    }
                    .frame(width: 200, alignment: .leading)
                })
                .buttonStyle(.link)

                // Buy Me a Coffee
                Button(action: {
                    NSWorkspace.shared.open(URL(string: "https://www.buymeacoffee.com/wozniakpawel")!)
                }, label: {
                    HStack(spacing: 8) {
                        Image(systemName: "cup.and.saucer.fill")
                            .imageScale(.medium)
                            .foregroundStyle(.orange)
                            .frame(width: 20, alignment: .center)
                        Text("Buy me a coffee")
                    }
                    .frame(width: 200, alignment: .leading)
                })
                .buttonStyle(.link)
            }

            Divider()

            Button("Check for Updates...") {
                updaterViewModel.checkForUpdates()
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(20)
        .frame(width: 300)
    }
}
