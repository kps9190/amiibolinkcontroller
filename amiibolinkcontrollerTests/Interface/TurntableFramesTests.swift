import Testing
import UIKit
@testable import amiibolinkcontroller

@MainActor
struct TurntableFramesTests {
    @Test func allFramesDecodeAtOriginalSize() throws {
        for variant in TurntableFrames.Variant.allCases {
            for frame in 0..<TurntableFrames.frameCount {
                let image = try #require(TurntableFrames.image(at: frame, variant: variant))
                #expect(image.size == CGSize(width: 480, height: 752))
            }
        }
    }
}
