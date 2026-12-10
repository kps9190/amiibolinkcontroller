import Foundation

nonisolated enum AmiLoopMode: UInt8, CaseIterable, Identifiable {
    case manual, sequential, automatic

    var id: Self { self }

    var title: String {
        switch self {
        case .manual: String(localized: "수동")
        case .sequential: String(localized: "순차")
        case .automatic: String(localized: "자동")
        }
    }
}

nonisolated enum AmiLoopProtocol {
    private static let tagMemorySize = 532
    private static let writeTrailer: [UInt8] = [0, 0, 0, 0, 0x80, 0x80, 0, 0]

    static let handshake = frame([0x89])
    static let reset = Data([0x12, 0x0D, 0, 0x02, 0x01, 0x8F, 0x8E, 0x03])

    static func mode(_ mode: AmiLoopMode) -> Data {
        frame([0x8A, mode.rawValue])
    }

    static let modeAcknowledgement = frame([0x00])

    static func isValidWriteResponse(_ data: Data) -> Bool {
        // 시작·종료 바이트와 길이를 먼저 확인하고, 길이부터 체크섬까지 XOR 값이 0인지 검사한다.
        guard data.count >= 4, data.first == 0x02, data.last == 0x03,
              data.dropFirst().first == UInt8(exactly: data.count - 4) else { return false }
        return data.dropFirst().dropLast().reduce(0, ^) == 0
    }

    static func firmware(from data: Data) -> String? {
        guard data.count >= 3 else { return nil }
        // 고정 헤더 뒤 문자열을 읽는다. 일부 펌웨어는 앞에 UTF-8 BOM을 붙인다.
        let payload = data.dropFirst(3).prefix(Int(data[data.startIndex + 1]))
        let bom: [UInt8] = [0xEF, 0xBB, 0xBF]
        return String(decoding: payload.starts(with: bom) ? payload.dropFirst(bom.count) : payload, as: UTF8.self)
    }

    static func packets(for input: Data) -> [Data] {
        let chunkSize = 128
        var bytes = AmiiboTagPayload.normalized(input)
        // AmiLoop은 태그 메모리 532바이트 뒤에 기기가 요구하는 고정 바이트를 붙여 전송한다.
        bytes.replaceSubrange(tagMemorySize..<bytes.count, with: writeTrailer)
        return stride(from: 0, to: bytes.count, by: chunkSize).enumerated().map { index, offset in
            let chunk = bytes[offset..<min(offset + chunkSize, bytes.count)]
            return frame([0x87, chunk.count < chunkSize ? 1 : 0, UInt8(index)] + chunk)
        }
    }

    private static func frame(_ body: [UInt8]) -> Data {
        // 프레임은 시작 바이트, 본문 길이, 명령과 본문, XOR 체크섬, 종료 바이트 순이다.
        let length = UInt8(body.count)
        return Data([0x02, length] + body + [body.reduce(length, ^), 0x03])
    }
}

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
