import SwiftUI

/// Lays subviews out in rows, wrapping to the next row when the width runs out (like text).
struct FlowLayout: Layout {
    var horizontalSpacing: CGFloat = 6
    var verticalSpacing: CGFloat = 4
    var isCentered = true

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = makeRows(maxWidth: proposal.width ?? .infinity, subviews: subviews)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + verticalSpacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var rowOriginY = bounds.minY
        for row in makeRows(maxWidth: bounds.width, subviews: subviews) {
            var itemOriginX = isCentered ? bounds.minX + (bounds.width - row.width) / 2 : bounds.minX
            for subviewIndex in row.subviewIndices {
                let itemSize = subviews[subviewIndex].sizeThatFits(.unspecified)
                subviews[subviewIndex].place(
                    at: CGPoint(x: itemOriginX, y: rowOriginY + (row.height - itemSize.height) / 2),
                    proposal: ProposedViewSize(itemSize)
                )
                itemOriginX += itemSize.width + horizontalSpacing
            }
            rowOriginY += row.height + verticalSpacing
        }
    }

    private struct Row {
        var subviewIndices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func makeRows(maxWidth: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var currentRow = Row()
        for subviewIndex in subviews.indices {
            let itemSize = subviews[subviewIndex].sizeThatFits(.unspecified)
            let widthWithItem = currentRow.subviewIndices.isEmpty
                ? itemSize.width
                : currentRow.width + horizontalSpacing + itemSize.width
            if widthWithItem > maxWidth, !currentRow.subviewIndices.isEmpty {
                rows.append(currentRow)
                currentRow = Row()
            }
            currentRow.width = currentRow.subviewIndices.isEmpty
                ? itemSize.width
                : currentRow.width + horizontalSpacing + itemSize.width
            currentRow.height = max(currentRow.height, itemSize.height)
            currentRow.subviewIndices.append(subviewIndex)
        }
        if !currentRow.subviewIndices.isEmpty {
            rows.append(currentRow)
        }
        return rows
    }
}
