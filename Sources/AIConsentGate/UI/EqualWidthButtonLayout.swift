import SwiftUI

/// Lays out buttons in one row with equal widths when they all fit at the
/// width of the widest one; otherwise stacks them, full width.
///
/// Keeps "Not now" and "Allow" the same size in every language and text
/// size, so neither choice looks more important.
struct EqualWidthButtonLayout: Layout {
    var spacing: CGFloat = 12

    struct Cache {
        var isRow = true
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let widest = subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        let rowWidth = widest * CGFloat(subviews.count) + spacing * CGFloat(subviews.count - 1)
        let available = proposal.width ?? rowWidth
        cache.isRow = rowWidth <= available

        if cache.isRow {
            let itemWidth = (available - spacing * CGFloat(subviews.count - 1)) / CGFloat(subviews.count)
            let height = subviews.map { $0.sizeThatFits(.init(width: itemWidth, height: nil)).height }.max() ?? 0
            return CGSize(width: available, height: height)
        } else {
            let heights = subviews.map { $0.sizeThatFits(.init(width: available, height: nil)).height }
            return CGSize(width: available, height: heights.reduce(0, +) + spacing * CGFloat(subviews.count - 1))
        }
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        if cache.isRow {
            let itemWidth = (bounds.width - spacing * CGFloat(subviews.count - 1)) / CGFloat(subviews.count)
            var x = bounds.minX
            for subview in subviews {
                subview.place(at: CGPoint(x: x, y: bounds.minY),
                              proposal: .init(width: itemWidth, height: bounds.height))
                x += itemWidth + spacing
            }
        } else {
            var y = bounds.minY
            for subview in subviews {
                let height = subview.sizeThatFits(.init(width: bounds.width, height: nil)).height
                subview.place(at: CGPoint(x: bounds.minX, y: y),
                              proposal: .init(width: bounds.width, height: height))
                y += height + spacing
            }
        }
    }
}
