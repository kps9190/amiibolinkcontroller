import Foundation

/// AmiLoop의 프레임 조립과 응답 검증만 담당한다. BLE 전송과 재시도는 서비스에서 처리한다.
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
