import SwiftUI
import Testing
@testable import amiibolinkcontroller

struct PaneDivisionTests {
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
