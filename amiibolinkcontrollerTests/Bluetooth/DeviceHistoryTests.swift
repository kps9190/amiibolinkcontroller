import Foundation
import Testing
@testable import amiibolinkcontroller

struct DeviceHistoryTests {
    @MainActor
    @Test func latestModeIsSavedSeparatelyForEachDeviceAndCanBeCleared() throws {
        let suite = "DeviceModeHistoryTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let history = DeviceHistory(defaults: defaults)
        let deviceID = UUID()
        let anotherDeviceID = UUID()

        #expect(history[deviceID, .amiLoop] == nil)
        history[deviceID, .amiLoop] = .manual
        history[deviceID, .amiLoop] = .automatic
        history[anotherDeviceID, .amiLoop] = .sequential
        history[deviceID, .amiiboLink] = .manual

        let reopened = DeviceHistory(defaults: try #require(UserDefaults(suiteName: suite)))
        #expect(reopened[deviceID, .amiLoop] == .automatic)
        #expect(reopened[anotherDeviceID, .amiLoop] == .sequential)
        #expect(reopened[deviceID, .amiiboLink] == .manual)

        reopened[deviceID, .amiLoop] = nil
        #expect(history[deviceID, .amiLoop] == nil)
        #expect(history[anotherDeviceID, .amiLoop] == .sequential)
        #expect(history[deviceID, .amiiboLink] == .manual)
    }

    @MainActor
    @Test func lastWrittenNameIsRestoredPerDeviceWithoutChangingModeHistory() throws {
        let suite = "DeviceHistoryTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let history = DeviceHistory(defaults: defaults)
        let deviceID = UUID()
        let anotherDeviceID = UUID()

        #expect(history.lastWrittenName(for: deviceID, profile: .amiLoop) == nil)
        history[deviceID, .amiLoop] = .manual
        history.setLastWrittenName("First", for: deviceID, profile: .amiLoop)
        history.setLastWrittenName("Latest", for: deviceID, profile: .amiLoop)
        history.setLastWrittenName("Other", for: anotherDeviceID, profile: .amiLoop)

        let reopened = DeviceHistory(defaults: try #require(UserDefaults(suiteName: suite)))
        #expect(reopened.lastWrittenName(for: deviceID, profile: .amiLoop) == "Latest")
        #expect(reopened.lastWrittenName(for: anotherDeviceID, profile: .amiLoop) == "Other")
        #expect(reopened.lastWrittenName(for: deviceID, profile: .amiiboLink) == nil)
        reopened.setLastWrittenName(nil, for: deviceID, profile: .amiLoop)
        #expect(history.lastWrittenName(for: deviceID, profile: .amiLoop) == nil)
        #expect(history[deviceID, .amiLoop] == .manual)
    }
}
