public import Foundation

/// An inclusive rectangle of terminal cells covered by a translated region.
public struct TerminalTranslationCellRange: Equatable, Sendable {
    /// The first column in the range.
    public let startColumn: Int
    /// The last column in the range, inclusive.
    public let endColumn: Int
    /// The top row in the range, in viewport coordinates.
    public let startRow: Int
    /// The bottom row in the range, inclusive.
    public let endRow: Int

    /// Creates a cell range.
    /// - Parameters:
    ///   - startColumn: The first column, inclusive.
    ///   - endColumn: The last column, inclusive.
    ///   - startRow: The top viewport row, inclusive.
    ///   - endRow: The bottom viewport row, inclusive.
    public init(startColumn: Int, endColumn: Int, startRow: Int, endRow: Int) {
        self.startColumn = startColumn
        self.endColumn = endColumn
        self.startRow = startRow
        self.endRow = endRow
    }
}

/// Maps a marquee rectangle drawn over the terminal to terminal cells.
///
/// The terminal grid uses a top-left origin while the hosting view on macOS is
/// not flipped, so callers pass the grid rectangle in view coordinates and this
/// type handles the row inversion.
public enum TerminalTranslationRegionGeometry {
    /// Returns the inclusive cell range touched by `rect`, clamped to the grid.
    ///
    /// A rectangle that only partially covers a cell includes that cell so a
    /// small drag still translates something. Returns `nil` when the rectangle
    /// misses the grid or the grid has no usable geometry.
    ///
    /// - Parameters:
    ///   - rect: The marquee rectangle in view coordinates.
    ///   - gridRect: The terminal grid rectangle in view coordinates.
    ///   - cellWidth: The width of one terminal cell, in points.
    ///   - cellHeight: The height of one terminal cell, in points.
    ///   - columns: The terminal column count.
    ///   - rows: The terminal row count.
    /// - Returns: The covered cells, or `nil` when nothing is covered.
    public static func cellRange(
        for rect: CGRect,
        gridRect: CGRect,
        cellWidth: CGFloat,
        cellHeight: CGFloat,
        columns: Int,
        rows: Int
    ) -> TerminalTranslationCellRange? {
        guard columns > 0, rows > 0,
              cellWidth.isFinite, cellWidth > 0,
              cellHeight.isFinite, cellHeight > 0 else {
            return nil
        }
        let clipped = rect.intersection(gridRect)
        guard !clipped.isNull, clipped.width > 0, clipped.height > 0 else {
            return nil
        }

        let startColumn = Int(((clipped.minX - gridRect.minX) / cellWidth).rounded(.down))
        let endColumn = Int(((clipped.maxX - gridRect.minX) / cellWidth).rounded(.up)) - 1
        let startRow = Int(((gridRect.maxY - clipped.maxY) / cellHeight).rounded(.down))
        let endRow = Int(((gridRect.maxY - clipped.minY) / cellHeight).rounded(.up)) - 1

        let clampedStartColumn = min(max(startColumn, 0), columns - 1)
        let clampedEndColumn = min(max(max(endColumn, clampedStartColumn), 0), columns - 1)
        let clampedStartRow = min(max(startRow, 0), rows - 1)
        let clampedEndRow = min(max(max(endRow, clampedStartRow), 0), rows - 1)

        return TerminalTranslationCellRange(
            startColumn: clampedStartColumn,
            endColumn: clampedEndColumn,
            startRow: clampedStartRow,
            endRow: clampedEndRow
        )
    }
}
