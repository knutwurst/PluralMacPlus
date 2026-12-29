//
//  CreateInstanceView.swift
//  PluralMac
//
//  Maintained by Knutwurst.
//  Originally created by Rafael Alexander Mejia Blanco on 4/2/26.
//

import SwiftUI
import UniformTypeIdentifiers

struct CreateInstanceView: View {
    
    @Bindable var viewModel: InstanceViewModel
    @Environment(\.dismiss) private var dismiss
    
    @State private var selectedAppURL: URL?
    @State private var instanceName: String = ""
    @State private var isValidating = false
    @State private var validationError: String?
    @State private var detectedApp: Application?
    
    @State private var showAdvancedOptions = false
    @State private var environmentVariables: [String: String] = [:]
    @State private var commandLineArguments: [String] = []
    @State private var customIconPath: URL?
    @State private var selectedIcon: NSImage?
    
    // nil = default from Settings
    @State private var customDataPath: URL?
    @State private var folderWithExistingData: URL?
    @State private var showReuseDialog = false
    @State private var dataFolderOwner: String?
    @State private var showFolderInUseAlert = false
    
    @State private var usePreset = true
    @State private var presetFolder: URL?
    @State private var copyPresetSettings = false
    
    @State private var createLauncher = true
    @State private var launcherFolder = LauncherFolderPicker.applicationsFolder
    @State private var launcherIconHue: Double?
    @State private var separateHardwareID = false
    @State private var separatePreferences = true
    
    var body: some View {
        NavigationStack {
            Form {
                appSelectionSection
                
                if detectedApp != nil {
                    instanceNameSection
                    dataFolderSection
                    launcherSection
                }
                
                if let app = detectedApp {
                    appInfoSection(app: app)
                }
                
                if detectedApp != nil {
                    advancedOptionsSection
                }
            }
            .formStyle(.grouped)
            .frame(minWidth: 500, minHeight: 400)
            .navigationTitle("Create Instance")
            .confirmationDialog(
                "This folder already contains data",
                isPresented: $showReuseDialog,
                titleVisibility: .visible,
                presenting: folderWithExistingData
            ) { folder in
                Button("Use Existing Data") {
                    customDataPath = folder
                }
                Button("Choose Another Folder...") {
                    // let the dialog close before the panel opens
                    DispatchQueue.main.async { chooseDataFolder() }
                }
                Button("Cancel", role: .cancel) {}
            } message: { folder in
                Text("\(folder.path)\n\nThe new instance can continue with this data, e.g. a profile from an earlier instance. Or choose another folder to start fresh. Nothing will be deleted.")
            }
            .alert("Folder already in use", isPresented: $showFolderInUseAlert) {
                Button("Choose Another Folder...") {
                    DispatchQueue.main.async {
                        if let preset = activePreset { choosePresetFolder(preset) } else { chooseDataFolder() }
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("\"\(dataFolderOwner ?? "")\" already uses this folder. Two instances cannot share a data folder.")
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        Task {
                            await createInstance()
                        }
                    }
                    .disabled(!canCreate)
                }
            }
        }
    }
    
    // MARK: - Sections
    
    private var appSelectionSection: some View {
        Section {
            HStack {
                if let url = selectedAppURL {
                    HStack(spacing: 12) {
                        appIcon(for: url)
                        
                        VStack(alignment: .leading) {
                            Text(url.deletingPathExtension().lastPathComponent)
                                .fontWeight(.medium)
                            Text(url.path)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    
                    Spacer()
                    
                    Button("Change") {
                        selectApp()
                    }
                } else {
                    Button {
                        selectApp()
                    } label: {
                        HStack {
                            Image(systemName: "plus.app")
                                .font(.title)
                            Text("Select Application")
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                    }
                    .buttonStyle(.bordered)
                }
            }
            
            if let error = validationError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                    .font(.caption)
            }
        } header: {
            Text("Application")
        } footer: {
            Text("Select the macOS application you want to create an instance of.")
        }
    }
    
    private var instanceNameSection: some View {
        Section {
            TextField("Instance Name", text: $instanceName, prompt: Text("My Instance"))
                .textFieldStyle(.roundedBorder)
        } header: {
            Text("Instance Name")
        } footer: {
            Text("Give your instance a unique name to identify it.")
        }
    }
    
    private var dataFolderSection: some View {
        Section {
            if knownPreset != nil, let app = detectedApp {
                Toggle("Use the \(app.name) preset", isOn: $usePreset)
            }
            
            if let preset = activePreset {
                presetRows(preset)
            } else {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        if let path = customDataPath {
                            Text(path.path)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            if folderHasContents(path) {
                                Text("Existing data in this folder will be used.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } else {
                            Text("Default")
                            Text(DataLocation.baseDirectory().path + "/…")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                
                    Spacer()
                
                    if customDataPath != nil {
                        Button("Use Default") {
                            customDataPath = nil
                        }
                    }
                
                    Button("Choose...") {
                        chooseDataFolder()
                    }
                }
            
            }
            
            Toggle("Separate preferences", isOn: $separatePreferences)
                .disabled(detectedApp.map { !PreferencesIsolation.allowsLibraryInjection(appAt: $0.path) } ?? false)
            Toggle("Separate device ID", isOn: $separateHardwareID)
        } header: {
            Text("Data Folder")
        } footer: {
            Text("Where this instance stores its profile, cache and login. Choose a folder that already contains data to reuse it. Turn on \"Separate device ID\" if the app identifies your Mac by its hardware ID and several instances interfere with each other.")
        }
    }
    
    private var knownPreset: AppPreset? {
        detectedApp.flatMap { AppPreset.preset(for: $0.bundleIdentifier) }
    }
    
    private var activePreset: AppPreset? {
        usePreset ? knownPreset : nil
    }
    
    // the folder is used as is, this is only a starting point
    private var suggestedPresetFolder: URL {
        let name = instanceName.trimmingCharacters(in: .whitespaces)
        return DataLocation.baseDirectory().appendingPathComponent(AppInstance.sanitizeFileName(name.isEmpty ? "Instance" : name))
    }
    
    private var effectivePresetFolder: URL {
        presetFolder ?? suggestedPresetFolder
    }
    
    @ViewBuilder
    private func presetRows(_ preset: AppPreset) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(effectivePresetFolder.path)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if presetFolder == nil {
                    Text("Suggestion, change it if you like.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button("Choose...") {
                choosePresetFolder(preset)
            }
        }
        Text(preset.folderNotes.map { "\($0.folder): \($0.note)" }.joined(separator: "\n"))
            .font(.caption)
            .foregroundStyle(.secondary)
        if let seed = preset.seed {
            Toggle("Copy \(seed.items.joined(separator: ", ")) from ~/\(seed.homeFolder)", isOn: $copyPresetSettings)
        }
    }
    
    private var launcherSection: some View {
        Section {
            Toggle("Create launcher app", isOn: $createLauncher)
            
            if createLauncher {
                HStack {
                    Text(launcherFolder.path)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button("Choose...") {
                        let name = instanceName.trimmingCharacters(in: .whitespaces)
                        if let folder = LauncherFolderPicker.choose(for: name, startingAt: launcherFolder) {
                            launcherFolder = folder
                        }
                    }
                }
                
                if let appURL = selectedAppURL {
                    LauncherIconColorPicker(
                        baseIcon: selectedIcon ?? NSWorkspace.shared.icon(forFile: appURL.path),
                        hue: $launcherIconHue
                    )
                }
            }
        } header: {
            Text("Launcher App")
        } footer: {
            Text("A small app with the instance name that starts this instance directly, e.g. from the Dock, Launchpad or Spotlight.")
        }
    }
    
    private func appInfoSection(app: Application) -> some View {
        Section {
            LabeledContent("App Type") {
                HStack {
                    Image(systemName: app.appType.compatibilityLevel.symbolName)
                        .foregroundStyle(app.appType.compatibilityLevel.color)
                    Text(app.appType.displayName)
                }
            }
            
            LabeledContent("Data Isolation") {
                Text(app.appType.isolationMethod.rawValue.capitalized)
            }
            
            LabeledContent("Bundle ID") {
                Text(app.bundleIdentifier)
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Detected Configuration")
        }
    }
    
    private var advancedOptionsSection: some View {
        Section(isExpanded: $showAdvancedOptions) {
            DisclosureGroup("Environment Variables & Arguments") {
                LaunchOptionsEditor(environment: $environmentVariables, arguments: $commandLineArguments)
                    .padding(.vertical, 4)
            }
            
            VStack(alignment: .leading, spacing: 8) {
                Text("Instance Icon")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                
                IconPickerView(
                    selectedIcon: $selectedIcon,
                    customIconPath: $customIconPath,
                    sourceAppURL: selectedAppURL
                )
            }
            .padding(.vertical, 4)
        } header: {
            Text("Advanced Options")
        }
    }
    
    @ViewBuilder
    private func appIcon(for url: URL) -> some View {
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        Image(nsImage: icon)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: 40, height: 40)
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }
    
    private var canCreate: Bool {
        detectedApp != nil && !instanceName.trimmingCharacters(in: .whitespaces).isEmpty
    }
    
    // MARK: - Actions
    
    private func selectApp() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [UTType.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "Select"
        panel.message = "Choose an application to create an instance of"
        
        if panel.runModal() == .OK, let url = panel.url {
            selectedAppURL = url
            validateApp(at: url)
        }
    }
    
    private func chooseDataFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.directoryURL = customDataPath ?? DataLocation.baseDirectory()
        panel.prompt = "Use Folder"
        panel.message = "Choose the data folder for this instance. Create a new folder or select one that already contains data."
        
        guard panel.runModal() == .OK, let url = panel.url else { return }
        
        if let owner = AppInstance.instance(usingDataPath: url, in: viewModel.instances) {
            dataFolderOwner = owner.name
            showFolderInUseAlert = true
        } else if folderHasContents(url) {
            folderWithExistingData = url
            showReuseDialog = true
        } else {
            customDataPath = url
        }
    }
    
    private func choosePresetFolder(_ preset: AppPreset) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.directoryURL = effectivePresetFolder.deletingLastPathComponent()
        panel.prompt = "Use Folder"
        panel.message = "Choose the folder for this instance. The preset creates its folders inside; no extra folder is added."
        
        guard panel.runModal() == .OK, let url = panel.url else { return }
        
        if let owner = AppInstance.instance(usingDataPath: url, in: viewModel.instances)
            ?? AppInstance.instance(usingDataPath: preset.dataPath(in: url), in: viewModel.instances) {
            dataFolderOwner = owner.name
            showFolderInUseAlert = true
        } else {
            presetFolder = url
        }
    }
    
    private func folderHasContents(_ url: URL) -> Bool {
        let contents = (try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? []
        return contents.contains { $0 != ".DS_Store" }
    }
    
    private func validateApp(at url: URL) {
        isValidating = true
        validationError = nil
        detectedApp = nil
        
        do {
            let app = try Application(from: url)
            try app.validate()
            
            detectedApp = app
            
            if instanceName.isEmpty {
                instanceName = "\(app.name) Instance"
            }
        } catch {
            validationError = error.localizedDescription
        }
        
        isValidating = false
    }
    
    private func createInstance() async {
        guard let app = detectedApp else { return }
        
        let trimmedName = instanceName.trimmingCharacters(in: .whitespaces)
        
        do {
            try await viewModel.createInstance(
                name: trimmedName,
                application: app,
                environmentVariables: environmentVariables,
                arguments: commandLineArguments,
                customIconPath: customIconPath,
                dataPath: activePreset == nil ? customDataPath : nil,
                launcherFolder: createLauncher ? launcherFolder : nil,
                launcherIconHue: launcherIconHue,
                separateHardwareID: separateHardwareID,
                separatePreferences: separatePreferences,
                presetRoot: activePreset == nil ? nil : effectivePresetFolder,
                copyPresetSettings: activePreset != nil && copyPresetSettings
            )
            dismiss()
        } catch {
            validationError = error.localizedDescription
        }
    }
}

#Preview {
    CreateInstanceView(viewModel: InstanceViewModel())
}
