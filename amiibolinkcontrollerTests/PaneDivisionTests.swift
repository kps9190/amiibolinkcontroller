import SwiftUI
import Testing
@testable import amiibolinkcontroller

struct PaneDivisionTests {
    @Test func unfoldedSearchEndsAtKeyboardWithoutCountingHomeInsetTwice() {
        let overlay = CGRect(x: 0, y: 65, width: 669, height: 865)
        for top: CGFloat in [555, 600, 951] {
            let keyboard = CGRect(x: 0, y: top, width: 669, height: 396)
            let inset = SearchKeyboardPlacement.bottomInset(in: overlay, keyboard: keyboard)
            #expect(overlay.maxY - inset == min(overlay.maxY, top))
        }
    }

    @Test func flexSearchStaysBelowHingeWhenKeyboardReservesUpperPanel() {
        let overlay = CGRect(x: 0, y: 65, width: 669, height: 865)
        let lowerPanelY: CGFloat = 496
        for top: CGFloat in [456, 555, 610, 951] {
            let keyboard = CGRect(x: 0, y: top, width: 669, height: 951 - top)
            let inset = SearchKeyboardPlacement.bottomInset(
                in: overlay, keyboard: keyboard, lowerPanelStart: lowerPanelY - overlay.minY
            )
            let barBottom = overlay.maxY - inset
            let buttonTop = barBottom - WideSearchBar.height + WideSearchBar.verticalPadding
            #expect(buttonTop >= lowerPanelY)
            #expect(barBottom == (top == 456 ? 552 : min(top, overlay.maxY)))
        }
    }

    @Test func floatingOrHiddenKeyboardLeavesSearchAtBottom() {
        let overlay = CGRect(x: 0, y: 65, width: 669, height: 865)
        for keyboard in [CGRect.null,
                         CGRect(x: 0, y: 200, width: 669, height: 300),
                         CGRect(x: 360, y: 700, width: 309, height: 251)] {
            #expect(SearchKeyboardPlacement.bottomInset(in: overlay, keyboard: keyboard) == 0)
        }
    }

    @Test func bookUsesActualFoldInsteadOfWindowCenter() throws {
        let size = CGSize(width: 811, height: 650)
        let fold = try #require(PaneDivision.fold(in: size,
            frame: CGRect(x: 367, y: -45, width: 42, height: 760)))
        #expect(fold.axis == .horizontal)
        #expect(fold.firstSize(in: size) == CGSize(width: 367, height: 650))
        #expect(fold.firstLength + fold.spacing == 409)
    }

    @Test func tabletopKeepsControlsBelowReservedArea() throws {
        let size = CGSize(width: 570, height: 708)
        let fold = try #require(PaneDivision.fold(in: size,
            frame: CGRect(x: -12, y: 288, width: 610, height: 44)))
        #expect(fold.axis == .vertical)
        #expect(fold.firstSize(in: size) == CGSize(width: 570, height: 288))
        #expect(fold.firstLength + fold.spacing == 332)
    }

    @Test func windowsOnOneSideDoNotCreateAnEmptyPanel() {
        let size = CGSize(width: 380, height: 760)
        for x in [-100, -10, 360, 500] {
            let frame = CGRect(x: x, y: 0, width: 40, height: 760)
            #expect(PaneDivision.fold(in: size, frame: frame) == nil)
        }
        #expect(PaneDivision.fold(in: size, frame: .zero) == nil)
    }

    @Test func ordinaryWindowsKeepTheirColumnThresholdAndSpacing() {
        #expect(PaneDivision.columns(width: 599, spacing: 0) == nil)
        #expect(PaneDivision.columns(width: 600, spacing: 0)?.firstLength == 300)
        #expect(PaneDivision.columns(width: 800, spacing: 28)?.firstLength == 386)
    }
}
