import XCTest
@testable import PluralMac

final class DataFolderMoverTests: XCTestCase {

    private var root: URL!
    private var source: URL!
    private var targetParent: URL!
    private let mover = DataFolderMover()

    override func setUpWithError() throws {
        root = try makeTemporaryDirectory(self)
        source = root.appendingPathComponent("Data/1234")
        targetParent = root.appendingPathComponent("External")
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: targetParent, withIntermediateDirectories: true)
        try Data("profile".utf8).write(to: source.appendingPathComponent("profile.db"))
    }

    func testMoveUsesExactlyTheChosenFolder() throws {
        let chosen = targetParent.appendingPathComponent("Work Profile")
        let destination = try mover.move(from: source, to: chosen, instanceIsRunning: false)

        XCTAssertEqual(destination.path, chosen.path)
        XCTAssertFalse(FileManager.default.fileExists(atPath: source.path))
        XCTAssertEqual(try String(contentsOf: chosen.appendingPathComponent("profile.db"), encoding: .utf8), "profile")
        XCTAssertFalse(FileManager.default.fileExists(atPath: chosen.appendingPathComponent("Work Profile").path))
    }

    func testMoveIntoExistingEmptyFolder() throws {
        let chosen = targetParent.appendingPathComponent("Prepared")
        try FileManager.default.createDirectory(at: chosen, withIntermediateDirectories: true)
        try Data().write(to: chosen.appendingPathComponent(".DS_Store"))

        _ = try mover.move(from: source, to: chosen, instanceIsRunning: false)

        XCTAssertTrue(FileManager.default.fileExists(atPath: chosen.appendingPathComponent("profile.db").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: source.path))
    }

    func testMoveRefusesFolderWithFiles() throws {
        let chosen = targetParent.appendingPathComponent("Busy")
        try FileManager.default.createDirectory(at: chosen, withIntermediateDirectories: true)
        try Data("mine".utf8).write(to: chosen.appendingPathComponent("keep.txt"))

        XCTAssertThrowsError(try mover.move(from: source, to: chosen, instanceIsRunning: false)) { error in
            XCTAssertEqual(error as? DataFolderMover.MoveError, .destinationNotEmpty(chosen))
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: source.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: chosen.appendingPathComponent("keep.txt").path))
    }

    func testMoveRefusesWhileInstanceIsRunning() {
        XCTAssertThrowsError(try mover.move(from: source, to: targetParent.appendingPathComponent("X"), instanceIsRunning: true)) { error in
            XCTAssertEqual(error as? DataFolderMover.MoveError, .instanceRunning)
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: source.path))
    }

    func testMoveRefusesDestinationInsideSource() {
        XCTAssertThrowsError(try mover.move(from: source, to: source.appendingPathComponent("inner"), instanceIsRunning: false)) { error in
            XCTAssertEqual(error as? DataFolderMover.MoveError, .destinationInsideSource)
        }
        XCTAssertThrowsError(try mover.move(from: source, to: source, instanceIsRunning: false))
    }

    func testMoveWithoutExistingSourceOnlyReturnsNewPath() throws {
        let missing = root.appendingPathComponent("Data/never-launched")
        let chosen = targetParent.appendingPathComponent("Fresh")
        let destination = try mover.move(from: missing, to: chosen, instanceIsRunning: false)

        XCTAssertEqual(destination.path, chosen.path)
        XCTAssertFalse(FileManager.default.fileExists(atPath: destination.path))
    }
}
