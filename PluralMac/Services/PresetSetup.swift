//
//  PresetSetup.swift
//  PluralMac
//
//  Created by Knutwurst on 16.12.26.
//

import Foundation

/// Creates the folders of an app preset and optionally copies existing settings into them.
nonisolated enum PresetSetup {

    /// Creates `root` and the preset's folders. With `home` set, the seed items found in the
    /// user's home are copied; existing files are never overwritten. Returns the copied names.
    @discardableResult
    static func prepare(_ preset: AppPreset, root: URL, copySettingsFrom home: URL? = nil) throws -> [String] {
        let fileManager = FileManager.default
        for folder in preset.folders {
            try fileManager.createDirectory(at: preset.folderURL(folder, in: root), withIntermediateDirectories: true)
        }

        guard let home, let seed = preset.seed else { return [] }
        let source = home.appendingPathComponent(seed.homeFolder)
        let target = preset.folderURL(seed.targetFolder, in: root)
        try fileManager.createDirectory(at: target, withIntermediateDirectories: true)

        var copied: [String] = []
        for item in seed.items {
            let from = source.appendingPathComponent(item)
            let to = target.appendingPathComponent(item)
            guard fileManager.fileExists(atPath: from.path), !fileManager.fileExists(atPath: to.path) else { continue }
            try fileManager.copyItem(at: from, to: to)
            copied.append(item)
        }
        return copied
    }
}
