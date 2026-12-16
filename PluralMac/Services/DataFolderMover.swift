//
//  DataFolderMover.swift
//  PluralMac
//
//  Created by Knutwurst on 13.10.26.
//

import Foundation

/// Moves an instance's data folder to exactly the folder the user picked.
nonisolated struct DataFolderMover {

    enum MoveError: LocalizedError, Equatable {
        case instanceRunning
        case destinationNotEmpty(URL)
        case destinationIsVolume(URL)
        case destinationInsideSource

        var errorDescription: String? {
            switch self {
            case .instanceRunning:
                return "Quit the instance before moving its data folder."
            case .destinationNotEmpty(let url):
                return "\(url.path) already contains files. Pick an empty folder or create a new one."
            case .destinationIsVolume(let url):
                return "\(url.path) is a whole volume. Pick or create a folder on it."
            case .destinationInsideSource:
                return "The new location must not be inside the current data folder."
            }
        }
    }

    private let fileManager = FileManager.default

    /// Moves `source` to `destination` and returns it. An existing empty folder is fine, it gets
    /// replaced by the data. If `source` doesn't exist yet (never launched), nothing moves.
    func move(from source: URL, to destination: URL, instanceIsRunning: Bool) throws -> URL {
        guard !instanceIsRunning else {
            throw MoveError.instanceRunning
        }

        let sourcePath = source.standardizedFileURL.path
        let destinationPath = destination.standardizedFileURL.path
        if destinationPath == sourcePath || destinationPath.hasPrefix(sourcePath + "/") {
            throw MoveError.destinationInsideSource
        }

        let exists = fileManager.fileExists(atPath: destination.path)
        if exists {
            if (try? destination.resourceValues(forKeys: [.isVolumeKey]).isVolume) == true {
                throw MoveError.destinationIsVolume(destination)
            }
            let contents = (try? fileManager.contentsOfDirectory(atPath: destination.path)) ?? ["?"]
            guard contents.allSatisfy({ $0 == ".DS_Store" }) else {
                throw MoveError.destinationNotEmpty(destination)
            }
        }

        guard fileManager.fileExists(atPath: source.path) else {
            return destination
        }

        if exists {
            // only ever an empty folder (or one with a .DS_Store)
            try fileManager.removeItem(at: destination)
        } else {
            try fileManager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        }
        try fileManager.moveItem(at: source, to: destination)
        return destination
    }
}
