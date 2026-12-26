import Foundation
import Testing
@testable import amiibolinkcontroller

struct AmiiboDeviceProtocolTests {
    @MainActor
    @Test func resetHintOnlyAppearsForConnectionAndResponseTimeouts() {
        #expect(AmiLoopService.ConnectionIssue(error: AmiLoopService.Failure.connectionTimedOut).recommendsDeviceReset)
        #expect(AmiLoopService.ConnectionIssue(error: AmiLoopService.Failure.configurationTimedOut).recommendsDeviceReset)
        #expect(AmiLoopService.ConnectionIssue(error: AmiLoopService.Failure.firmwareTimedOut).recommendsDeviceReset)
        #expect(AmiLoopService.ConnectionIssue(error: AmiLoopService.Failure.timedOut).recommendsDeviceReset)
        #expect(!AmiLoopService.ConnectionIssue(error: AmiLoopService.Failure.scanTimedOut).recommendsDeviceReset)
        #expect(!AmiLoopService.ConnectionIssue(error: AmiLoopService.Failure.poweredOff).recommendsDeviceReset)
    }

    @Test func advertisementSelectsOnlyKnownProfiles() {
        #expect(AmiiboDeviceProfile(advertisedName: "AmiLoop") == .amiLoop)
        #expect(AmiiboDeviceProfile(advertisedName: "amiibolink") == .amiiboLink)
        #expect(AmiiboDeviceProfile(advertisedName: "AMIIBOLINK") == .amiiboLink)
        #expect(AmiiboDeviceProfile(advertisedName: "UART") == nil)
    }

    @Test func profileChecksRepliesForTheCommandThatWasSent() {
        let writeReply = Data([0x02, 0x01, 0x87, 0x86, 0x03])
        let linkReply = Data([0xAC, 0xAC])
        let loop = AmiiboDeviceProfile.amiLoop
        let link = AmiiboDeviceProfile.amiiboLink

        #expect(loop.acceptsModeReply(AmiLoopProtocol.modeAcknowledgement))
        #expect(!loop.acceptsModeReply(writeReply))
        #expect(loop.acceptsWriteReply(writeReply))
        #expect(!loop.acceptsWriteReply(linkReply))
        #expect(link.acceptsModeReply(linkReply))
        #expect(link.acceptsWriteReply(linkReply))
    }

    @Test func resetSequenceDependsOnProfile() {
        #expect(AmiiboDeviceProfile.amiLoop.requiresBlankTagBeforeReset)
        #expect(!AmiiboDeviceProfile.amiLoop.resetExpectsReply)
        #expect(!AmiiboDeviceProfile.amiiboLink.requiresBlankTagBeforeReset)
        #expect(AmiiboDeviceProfile.amiiboLink.resetExpectsReply)
    }

    @Test func loopWriteResponseRequiresAValidFrame() {
        #expect(AmiLoopProtocol.isValidWriteResponse(Data([0x02, 0x01, 0x00, 0x01, 0x03])))
        #expect(AmiLoopProtocol.isValidWriteResponse(Data([0x02, 0x01, 0x87, 0x86, 0x03])))
        #expect(!AmiLoopProtocol.isValidWriteResponse(Data([0x02, 0x02, 0x00, 0x02, 0x03])))
        #expect(!AmiLoopProtocol.isValidWriteResponse(Data([0x02, 0x01, 0x00, 0x00, 0x03])))
        #expect(!AmiLoopProtocol.isValidWriteResponse(Data([0x02, 0x01, 0x00, 0x01])))
    }

    @Test func linkPacketsKeepTheTagBytesAndUseTheOriginalSequence() {
        let input = Data((0..<572).map { UInt8(truncatingIfNeeded: $0) })
        let frames = AmiiboDeviceProfile.amiiboLink.packets(for: input)
        #expect(frames.count == 32)
        #expect(frames.prefix(3) == [
            Data([0xA0, 0xB0]),
            Data([0xAC, 0xAC, 0x00, 0x04, 0x00, 0x00, 0x02, 0x1C]),
            Data([0xAB, 0xAB, 0x02, 0x1C])
        ])
        let chunks = frames.dropFirst(3).dropLast(2)
        for (index, frame) in chunks.enumerated() {
            #expect(frame.count == 26)
            #expect(frame.prefix(4) == Data([0xDD, 0xAA, 0x00, 0x14]))
            #expect(frame.suffix(2) == Data([0, UInt8(index + 1)]))
        }
        #expect(Data(chunks.flatMap { $0.dropFirst(4).dropLast(2) }) == input.prefix(540))
        #expect(frames.suffix(2) == [Data([0xBC, 0xBC]), Data([0xCC, 0xDD])])
    }

    @Test func loopPacketsUseTheDeviceTrailerAndPadShortInput() {
        let frames = AmiiboDeviceProfile.amiLoop.packets(for: Data())
        #expect(frames.map(\.count) == [135, 135, 135, 135, 35])
        let finalPayload = frames.last?.dropFirst(5).dropLast(2)
        #expect(finalPayload?.suffix(8) == Data([0, 0, 0, 0, 0x80, 0x80, 0, 0]))
    }

    @Test(arguments: [532, 540, 572])
    func loopPacketsPreserveTagMemoryAndReplaceDumpTrailer(size: Int) {
        let input = Data((0..<size).map { UInt8(truncatingIfNeeded: $0) })
        let frames = AmiiboDeviceProfile.amiLoop.packets(for: input)
        let payload = Data(frames.flatMap { $0.dropFirst(5).dropLast(2) })
        #expect(payload.count == 540)
        #expect(payload.prefix(532) == input.prefix(532))
        #expect(payload.suffix(8) == Data([0, 0, 0, 0, 0x80, 0x80, 0, 0]))
    }

    @Test func loopBlankTagPacketsContainNoItemID() {
        let tag = AmiiboTagPayload.blankTag()
        let packets = AmiiboDeviceProfile.amiLoop.packets(for: tag)
        let payload = Data(packets.flatMap { $0.dropFirst(5).dropLast(2) })
        #expect(payload.count == 540)
        #expect(payload[0] == 0x04)
        #expect(payload[0x54..<0x5c].allSatisfy { $0 == 0 })
        #expect(payload[0x20b..<0x212] == tag[0x20b..<0x212])
        #expect(payload[536...537] == Data([0x80, 0x80]))
    }
}
