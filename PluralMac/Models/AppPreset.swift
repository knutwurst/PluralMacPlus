//
//  AppPreset.swift
//  PluralMac
//
//  Created by Knutwurst on 16.12.26.
//

import Foundation

/// Ready-made setup for an app I know: which folders an instance needs, which environment
/// variables point into them and what can be copied over from the normal setup.
nonisolated struct AppPreset: Equatable, Sendable {

    let bundleIdentifier: String

    /// Created below the folder the user picks
    let folders: [String]

    /// The folder that becomes the instance's data/profile folder
    let profileFolder: String

    /// Variable name -> folder below the root it points to
    let environment: [String: String]

    /// What each folder is for, shown in the UI
    let folderNotes: [(folder: String, note: String)]

    /// Optional copy of existing settings: folder in the user's home, target folder, items to copy
    let seed: Seed?

    struct Seed: Equatable, Sendable {
        let homeFolder: String
        let targetFolder: String
        let items: [String]
    }

    static func == (lhs: AppPreset, rhs: AppPreset) -> Bool {
        lhs.bundleIdentifier == rhs.bundleIdentifier
    }

    static let known: [AppPreset] = [
        AppPreset(
            bundleIdentifier: "com.anthropic.claudefordesktop",
            // Named like the app's own folder. It puts its third-party data next to it in
            // "Claude-3p", and tools such as config switchers go by these names.
            folders: ["Claude", "Code", "Temp"],
            profileFolder: "Claude",
            environment: [
                "CLAUDE_CONFIG_DIR": "Code",
                "CLAUDE_CODE_TMPDIR": "Temp",
            ],
            folderNotes: [
                ("Claude", "the app's own profile and login"),
                ("Code", "Claude Code settings, skills and sessions (CLAUDE_CONFIG_DIR)"),
                ("Temp", "Claude Code's temporary files (CLAUDE_CODE_TMPDIR)"),
            ],
            seed: Seed(homeFolder: ".claude", targetFolder: "Code", items: ["CLAUDE.md", "settings.json", "skills"])
        ),
    ]

    static func preset(for bundleIdentifier: String) -> AppPreset? {
        known.first { $0.bundleIdentifier.caseInsensitiveCompare(bundleIdentifier) == .orderedSame }
    }

    func folderURL(_ folder: String, in root: URL) -> URL {
        root.appendingPathComponent(folder)
    }

    func dataPath(in root: URL) -> URL {
        folderURL(profileFolder, in: root)
    }

    func environment(in root: URL) -> [String: String] {
        environment.mapValues { folderURL($0, in: root).path }
    }
}
