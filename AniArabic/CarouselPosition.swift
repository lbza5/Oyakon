import Foundation

enum CarouselPosition {
    static func wrappedPage(page: Int, count: Int) -> Int {
        guard count > 1 else { return 0 }
        if page <= 0 { return count }
        if page >= count + 1 { return 1 }
        return page
    }
    static func logicalIndex(page: Int, count: Int) -> Int {
        guard count > 1 else { return 0 }
        return wrappedPage(page: page, count: count) - 1
    }
}
