import CoreGraphics
import XCTest
@testable import UsageIslandPrototype

final class SidePanelPlacementTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 1512, height: 982)
    private let visible = CGRect(x: 0, y: 0, width: 1512, height: 949)

    private func geometry(_ position: EdgePosition, along: CGFloat) -> EdgeWindowGeometry {
        EdgeWindowGeometry.resolve(screen: screen, visible: visible, requestedScale: 1, backingScale: 2,
                                   position: position, verticalPosition: along,
                                   detailHeight: CodexEdgeLayout.detailHeight)
    }

    func testAShortPanelStaysLevelWithAPillNearTheBottom() {
        for position in [EdgePosition.left, .right] {
            let g = geometry(position, along: 0.1)
            XCTAssertGreaterThan(g.detail.midY, g.tab.midY, "the tall window was pushed up to fit")
            // One provider: a panel well shorter than the window.
            let short = g.visibleDetail(height: 260, position: position)
            XCTAssertEqual(short.midY, g.tab.midY, accuracy: 0.5, "beside the pill again")
            XCTAssertTrue(g.detail.insetBy(dx: -0.01, dy: -0.01).contains(short), "inside its window")
            // The settings page is as tall as the window: it moves as before.
            let tall = g.visibleDetail(height: CodexEdgeLayout.detailHeight, position: position)
            XCTAssertEqual(tall.midY, g.detail.midY, accuracy: 0.5)
        }
    }

    func testAShortPanelStaysLevelWithAPillNearTheTop() {
        let g = geometry(.right, along: 0.85)
        XCTAssertLessThan(g.detail.midY, g.tab.midY, "the tall window was pushed down to fit")
        let short = g.visibleDetail(height: 260, position: .right)
        XCTAssertEqual(short.midY, g.tab.midY, accuracy: 0.5)
        XCTAssertLessThanOrEqual(short.maxY, visible.maxY + 0.01, "still on screen")
    }

    func testAtTheVeryEdgeTheShortPanelStopsAtTheScreen() {
        let bottom = geometry(.right, along: 0).visibleDetail(height: 260, position: .right)
        XCTAssertEqual(bottom.minY, visible.minY, accuracy: 0.5)
        let top = geometry(.right, along: 1).visibleDetail(height: 260, position: .right)
        XCTAssertEqual(top.maxY, visible.maxY, accuracy: 0.5)
    }

    func testTheOffsetMovesThePanelWhereTheHoverAreaIs() {
        let g = geometry(.right, along: 0.1)
        let height: CGFloat = 260
        let shown = g.visibleDetail(height: height, position: .right)
        // SwiftUI's y axis points down: a positive offset moves the panel down.
        XCTAssertEqual(g.detail.midY - g.sidePanelOffset(height: height) * g.scale, shown.midY, accuracy: 0.01)
        XCTAssertEqual(geometry(.right, along: 0.5).sidePanelOffset(height: height), 0, accuracy: 0.01, "centered pill: no offset")
    }
}
