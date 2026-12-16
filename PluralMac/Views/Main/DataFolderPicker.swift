//
//  DataFolderPicker.swift
//  PluralMac
//
//  Created by Knutwurst on 13.10.26.
//

import AppKit

/// Asks the user for the folder an instance's data should move to.
enum DataFolderPicker {

    /// The chosen folder itself is the new location, no subfolder gets created in it.
    static func chooseFolder(for instance: AppInstance) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.directoryURL = instance.storageRoot.deletingLastPathComponent()
        panel.prompt = "Move Here"
        panel.message = "Choose the new folder for \"\(instance.name)\". Use New Folder to create it. The data moves into exactly this folder; it has to be empty."

        guard panel.runModal() == .OK else { return nil }
        return panel.url
    }
}

/// Asks the user where to put a launcher app.
enum LauncherFolderPicker {

    static let applicationsFolder = URL(fileURLWithPath: "/Applications")

    static func choose(for instanceName: String, startingAt folder: URL = applicationsFolder) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.directoryURL = folder
        panel.prompt = "Save Launcher Here"
        panel.message = "Choose where to save the launcher app for \"\(instanceName)\"."

        guard panel.runModal() == .OK else { return nil }
        return panel.url
    }
}
