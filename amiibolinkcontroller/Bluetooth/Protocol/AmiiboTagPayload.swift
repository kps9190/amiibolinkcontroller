import Foundation

/// 두 프로필에서 공통으로 쓰는 전송용 태그 사본을 만든다.
nonisolated enum AmiiboTagPayload {
    static let tagSize = 540

    static func normalized(_ input: Data) -> [UInt8] {
        // 전송 길이를 540바이트로 맞춘다. 라이브러리에 보관한 원본 BIN은 수정하지 않는다.
        var bytes = Array(input.prefix(tagSize))
        bytes += Array(repeating: 0, count: tagSize - bytes.count)
        return bytes
    }

    static func blankTag() -> Data {
        // 초기화 명령 전에 쓸 빈 태그를 만든다. 식별 바이트를 채운 뒤 두 검사 바이트를 계산한다.
        var bytes = [UInt8](repeating: 0, count: tagSize)
        bytes[0] = 0x04
        for index in [1, 2, 4, 5, 6, 7] { bytes[index] = .random(in: 0...255) }
        bytes[3] = bytes[0...2].reduce(0x88, ^)
        bytes[8] = bytes[4...7].reduce(0, ^)
        bytes.replaceSubrange(9..<19, with: [0x48, 0, 0, 0xE1, 0x10, 0x3E, 0, 3, 0, 0xFE])
        bytes.replaceSubrange(0x20B..<0x212, with: [0xBD, 4, 0, 0, 0xFF, 0, 5])
        return Data(bytes)
    }
}
