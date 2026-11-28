import Foundation
import Testing
@testable import CmuxTerminalCore

@Suite("Terminal translation region geometry")
struct TerminalTranslationRegionGeometryTests {
    private let grid = CGRect(x: 0, y: 0, width: 100, height: 40)

    @Test("A rectangle inside one cell selects that cell")
    func singleCell() throws {
        let range = try #require(TerminalTranslationRegionGeometry.cellRange(
            for: CGRect(x: 12, y: 22, width: 3, height: 3),
            gridRect: grid,
            cellWidth: 10,
            cellHeight: 20,
            columns: 10,
            rows: 2
        ))

        #expect(range == TerminalTranslationCellRange(
            startColumn: 1,
            endColumn: 1,
            startRow: 0,
            endRow: 0
        ))
    }

    @Test("A rectangle spanning cells includes every touched column and row")
    func spanningCells() throws {
        let range = try #require(TerminalTranslationRegionGeometry.cellRange(
            for: CGRect(x: 2, y: 2, width: 26, height: 36),
            gridRect: grid,
            cellWidth: 10,
            cellHeight: 20,
            columns: 10,
            rows: 2
        ))

        #expect(range == TerminalTranslationCellRange(
            startColumn: 0,
            endColumn: 2,
            startRow: 0,
            endRow: 1
        ))
    }

    @Test("A rectangle ending on a cell boundary excludes the next cell")
    func boundaryExcludesNextCell() throws {
        let range = try #require(TerminalTranslationRegionGeometry.cellRange(
            for: CGRect(x: 0, y: 0, width: 30, height: 20),
            gridRect: grid,
            cellWidth: 10,
            cellHeight: 20,
            columns: 10,
            rows: 2
        ))

        #expect(range == TerminalTranslationCellRange(
            startColumn: 0,
            endColumn: 2,
            startRow: 1,
            endRow: 1
        ))
    }

    @Test("A rectangle outside the grid selects nothing")
    func outsideGrid() {
        #expect(TerminalTranslationRegionGeometry.cellRange(
            for: CGRect(x: 200, y: 200, width: 10, height: 10),
            gridRect: grid,
            cellWidth: 10,
            cellHeight: 20,
            columns: 10,
            rows: 2
        ) == nil)
    }

    @Test("A rectangle larger than the grid clamps to every cell")
    func clampsToGrid() throws {
        let range = try #require(TerminalTranslationRegionGeometry.cellRange(
            for: CGRect(x: -50, y: -50, width: 400, height: 400),
            gridRect: grid,
            cellWidth: 10,
            cellHeight: 20,
            columns: 10,
            rows: 2
        ))

        #expect(range == TerminalTranslationCellRange(
            startColumn: 0,
            endColumn: 9,
            startRow: 0,
            endRow: 1
        ))
    }

    @Test("A grid offset by padding maps the same way")
    func paddedGrid() throws {
        let padded = CGRect(x: 8, y: 12, width: 100, height: 40)
        let range = try #require(TerminalTranslationRegionGeometry.cellRange(
            for: CGRect(x: 19, y: 16, width: 2, height: 8),
            gridRect: padded,
            cellWidth: 10,
            cellHeight: 20,
            columns: 10,
            rows: 2
        ))

        #expect(range == TerminalTranslationCellRange(
            startColumn: 1,
            endColumn: 1,
            startRow: 1,
            endRow: 1
        ))
    }

    @Test("Invalid geometry selects nothing")
    func invalidGeometry() {
        #expect(TerminalTranslationRegionGeometry.cellRange(
            for: grid,
            gridRect: grid,
            cellWidth: 0,
            cellHeight: 20,
            columns: 10,
            rows: 2
        ) == nil)
        #expect(TerminalTranslationRegionGeometry.cellRange(
            for: grid,
            gridRect: grid,
            cellWidth: 10,
            cellHeight: 20,
            columns: 0,
            rows: 2
        ) == nil)
    }
}
