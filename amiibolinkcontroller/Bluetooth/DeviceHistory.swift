import Foundation

/// 장치별로 앱에서 마지막으로 성공한 모드 변경과 전송 이름을 저장한다.
/// 프로필과 CoreBluetooth 식별자를 함께 키에 넣어 서로 다른 기기의 이력이 섞이지 않게 한다.
struct DeviceHistory {
    var defaults = UserDefaults.standard

    subscript(deviceID: UUID, profile: AmiiboDeviceProfile) -> AmiLoopMode? {
        get {
            let key = key("lastDeviceMode", for: deviceID, profile: profile)
            guard let value = defaults.object(forKey: key) as? Int,
                  let rawValue = UInt8(exactly: value) else { return nil }
            return AmiLoopMode(rawValue: rawValue)
        }
        nonmutating set {
            let key = key("lastDeviceMode", for: deviceID, profile: profile)
            if let newValue {
                defaults.set(Int(newValue.rawValue), forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
        }
    }

    func lastWrittenName(for deviceID: UUID, profile: AmiiboDeviceProfile) -> String? {
        defaults.string(forKey: key("lastDeviceWrite", for: deviceID, profile: profile))
    }

    func setLastWrittenName(_ name: String?, for deviceID: UUID, profile: AmiiboDeviceProfile) {
        defaults.set(name, forKey: key("lastDeviceWrite", for: deviceID, profile: profile))
    }

    private func key(_ prefix: String, for deviceID: UUID, profile: AmiiboDeviceProfile) -> String {
        "\(prefix).\(profile.rawValue).\(deviceID.uuidString)"
    }
}
