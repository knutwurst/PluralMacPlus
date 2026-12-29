import XCTest
@testable import PluralMac

final class AppPresetTests: XCTestCase {

    private var folder: URL!
    private let bundleID = "com.anthropic.claudefordesktop"

    override func setUpWithError() throws {
        folder = try makeTemporaryDirectory(self)
    }

    private func presetInstance(root: URL) throws -> AppInstance {
        let preset = try XCTUnwrap(AppPreset.preset(for: bundleID))
        var base = AppInstance(name: "Second", application: makeTestApplication(), dataPath: preset.dataPath(in: root))
        base.isolationMethodOverride = .userDataDir
        return try presetInstance(root: root, like: base)
    }

    func testPresetIsFoundByBundleID() {
        XCTAssertNotNil(AppPreset.preset(for: bundleID))
        XCTAssertNotNil(AppPreset.preset(for: bundleID.uppercased()))
        XCTAssertNil(AppPreset.preset(for: "com.example.other"))
    }

    func testPresetCreatesItsFolders() throws {
        let preset = try XCTUnwrap(AppPreset.preset(for: bundleID))
        let root = folder.appendingPathComponent("Second")

        try PresetSetup.prepare(preset, root: root)

        for name in preset.folders {
            var isDirectory: ObjCBool = false
            XCTAssertTrue(FileManager.default.fileExists(atPath: root.appendingPathComponent(name).path, isDirectory: &isDirectory), name)
            XCTAssertTrue(isDirectory.boolValue)
        }
    }

    func testSettingsAreCopiedOnlyWhenAskedAndNeverOverwritten() throws {
        let preset = try XCTUnwrap(AppPreset.preset(for: bundleID))
        let seed = try XCTUnwrap(preset.seed)
        let home = folder.appendingPathComponent("home")
        let source = home.appendingPathComponent(seed.homeFolder)
        try FileManager.default.createDirectory(at: source.appendingPathComponent("skills/one"), withIntermediateDirectories: true)
        try Data("rules".utf8).write(to: source.appendingPathComponent("CLAUDE.md"))
        try Data("{}".utf8).write(to: source.appendingPathComponent("settings.json"))
        try Data("secret".utf8).write(to: source.appendingPathComponent("history.jsonl"))

        let plain = folder.appendingPathComponent("plain")
        XCTAssertEqual(try PresetSetup.prepare(preset, root: plain), [])
        XCTAssertFalse(FileManager.default.fileExists(atPath: plain.appendingPathComponent("Code/CLAUDE.md").path))

        let root = folder.appendingPathComponent("with-copy")
        try FileManager.default.createDirectory(at: root.appendingPathComponent("Code"), withIntermediateDirectories: true)
        try Data("mine".utf8).write(to: root.appendingPathComponent("Code/CLAUDE.md"))
        let copied = try PresetSetup.prepare(preset, root: root, copySettingsFrom: home)

        XCTAssertEqual(Set(copied), ["settings.json", "skills"])
        XCTAssertEqual(try String(contentsOf: root.appendingPathComponent("Code/CLAUDE.md"), encoding: .utf8), "mine")
        XCTAssertTrue(FileManager.default.fileExists(atPath: root.appendingPathComponent("Code/skills/one").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("Code/history.jsonl").path))
    }

    func testInstanceGetsPresetEnvironmentAndKeepsTheRealHome() throws {
        let root = folder.appendingPathComponent("Second")
        let instance = try presetInstance(root: root)

        let env = instance.effectiveEnvironmentVariables
        XCTAssertEqual(env["CLAUDE_CONFIG_DIR"], root.appendingPathComponent("Code").path)
        XCTAssertEqual(env["CLAUDE_CODE_TMPDIR"], root.appendingPathComponent("Temp").path)
        XCTAssertNil(env["HOME"])
        XCTAssertEqual(instance.effectiveCommandLineArguments, ["--user-data-dir=\(root.appendingPathComponent("Claude").path)"])
        XCTAssertEqual(instance.storageRoot, root)
    }

    func testOwnVariablesBeatPresetVariables() throws {
        let root = folder.appendingPathComponent("Second")
        var instance = try presetInstance(root: root)
        instance.environmentVariables["CLAUDE_CODE_TMPDIR"] = "/elsewhere"

        XCTAssertEqual(instance.effectiveEnvironmentVariables["CLAUDE_CODE_TMPDIR"], "/elsewhere")
        XCTAssertEqual(instance.effectiveEnvironmentVariables["CLAUDE_CONFIG_DIR"], root.appendingPathComponent("Code").path)
    }

    func testMovingTheRootMovesTheWholeSetup() throws {
        let root = folder.appendingPathComponent("Second")
        var instance = try presetInstance(root: root)
        let moved = folder.appendingPathComponent("Elsewhere/Second")

        InstanceViewModel.repoint(&instance, from: instance.storageRoot, to: moved)

        XCTAssertEqual(instance.presetRoot, moved)
        XCTAssertEqual(instance.dataPath, moved.appendingPathComponent("Claude"))
        XCTAssertEqual(instance.effectiveEnvironmentVariables["CLAUDE_CONFIG_DIR"], moved.appendingPathComponent("Code").path)
    }

    func testStartScriptPreparesEveryPresetFolder() throws {
        let root = folder.appendingPathComponent("Second")
        let instance = try presetInstance(root: root)

        let script = LauncherBuilder().script(for: instance, cleanAppleDouble: false)

        for name in ["Claude", "Code", "Temp"] {
            XCTAssertTrue(script.contains("mkdir -p \(LauncherBuilder.shellQuote(root.appendingPathComponent(name).path))"), name)
        }
    }

    func testDeletingDataOfAPresetInstanceTrashesTheWholeRoot() throws {
        let root = folder.appendingPathComponent("Second")
        let instance = try presetInstance(root: root)
        XCTAssertEqual(InstanceViewModel.dataFolderToDelete(for: instance), root)
    }

    func testInstancesWithoutPresetDecodeAsBefore() throws {
        let instance = AppInstance(name: "Plain", application: makeTestApplication())
        let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(AppInstance.self, from: encoder.encode(instance))
        XCTAssertNil(decoded.presetRoot)
        XCTAssertNil(decoded.preset)
    }

    /// Set up before the profile folder was renamed: must keep using "App"
    func testInstanceWithOlderProfileFolderKeepsIt() throws {
        let root = folder.appendingPathComponent("Second")
        var instance = try presetInstance(root: root)
        instance.dataPath = root.appendingPathComponent("App")

        let script = LauncherBuilder().script(for: instance, cleanAppleDouble: false)

        XCTAssertTrue(script.contains("mkdir -p \(LauncherBuilder.shellQuote(root.appendingPathComponent("App").path))"))
        XCTAssertFalse(script.contains(root.appendingPathComponent("Claude").path))
        XCTAssertEqual(instance.effectiveCommandLineArguments, ["--user-data-dir=\(root.appendingPathComponent("App").path)"])
    }

    func testPresetRootCountsAsUsed() throws {
        let root = folder.appendingPathComponent("Second")
        let instance = try presetInstance(root: root)

        XCTAssertEqual(AppInstance.instance(usingDataPath: root, in: [instance])?.id, instance.id)
        XCTAssertNil(AppInstance.instance(usingDataPath: folder.appendingPathComponent("Third"), in: [instance]))
    }

    private func presetInstance(root: URL, like base: AppInstance) throws -> AppInstance {
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: {
            let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
            return try encoder.encode(base)
        }()) as? [String: Any])
        json["targetBundleIdentifier"] = bundleID
        json["presetRoot"] = root.absoluteString
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(AppInstance.self, from: JSONSerialization.data(withJSONObject: json))
    }
}
