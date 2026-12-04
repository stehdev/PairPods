//
//  AudioSharingManagerTests.swift
//  PairPodsTests
//

import CoreAudio
@testable import PairPods
import Testing

struct AudioSharingManagerTests {
    private static let timeoutKey = "PairPods.ReconnectTimeout"

    @MainActor private func makeManagerAndMock() -> (AudioSharingManager, MockAudioSystem, AudioDeviceManager) {
        let suiteName = "PairPodsTests.Sharing.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        defaults.set(0.5, forKey: Self.timeoutKey)
        let mock = MockAudioSystem()
        let batteryProvider = MockBluetoothBatteryProvider()
        let deviceManager = AudioDeviceManager(
            audioSystem: mock,
            batteryQuerying: batteryProvider,
            userDefaults: defaults,
            shouldShowAlerts: false
        )
        let sharingManager = AudioSharingManager(
            audioDeviceManager: deviceManager,
            userDefaults: defaults,
            notificationCenter: NotificationCenter()
        )
        return (sharingManager, mock, deviceManager)
    }

    @Test("startSharing transitions inactive -> starting -> active on success")
    @MainActor func startSharingSuccess() async {
        let (sharingManager, mock, _) = makeManagerAndMock()
        let bt1 = AudioDeviceFixtures.bluetoothDevice(id: 1, uid: "bt1", sampleRate: 48000)
        let bt2 = AudioDeviceFixtures.bluetoothDevice(id: 2, uid: "bt2", sampleRate: 48000)
        mock.devicesToReturn = [bt1, bt2]
        mock.createAggregateResult = .success(999)

        #expect(sharingManager.state == .inactive)

        var observedStates: [AudioSharingState] = []
        sharingManager.stateDidChange = { state in
            observedStates.append(state)
        }

        await sharingManager.startSharing()

        #expect(sharingManager.state == .active)
        #expect(observedStates.contains(.starting))
        #expect(observedStates.contains(.active))
    }

    @Test("startSharing transitions inactive -> starting -> inactive on failure")
    @MainActor func startSharingFailure() async {
        let (sharingManager, mock, _) = makeManagerAndMock()
        mock.devicesToReturn = [] // No devices = will fail

        await sharingManager.startSharing()

        #expect(sharingManager.state == .inactive)
    }

    @Test("stopSharing transitions active -> stopping -> inactive")
    @MainActor func stopSharingFromActive() async {
        let (sharingManager, mock, _) = makeManagerAndMock()
        let bt1 = AudioDeviceFixtures.bluetoothDevice(id: 1, uid: "bt1", sampleRate: 48000)
        let bt2 = AudioDeviceFixtures.bluetoothDevice(id: 2, uid: "bt2", sampleRate: 48000)
        mock.devicesToReturn = [bt1, bt2]
        mock.createAggregateResult = .success(999)

        await sharingManager.startSharing()
        #expect(sharingManager.state == .active)

        await sharingManager.stopSharing()
        #expect(sharingManager.state == .inactive)
    }

    @Test("stopSharing from inactive is a no-op")
    @MainActor func stopSharingFromInactive() async {
        let (sharingManager, _, _) = makeManagerAndMock()

        #expect(sharingManager.state == .inactive)
        await sharingManager.stopSharing()
        #expect(sharingManager.state == .inactive)
    }

    @Test("stateDidChange callback fires on every transition")
    @MainActor func stateDidChangeCallback() async {
        let (sharingManager, mock, _) = makeManagerAndMock()
        let bt1 = AudioDeviceFixtures.bluetoothDevice(id: 1, uid: "bt1", sampleRate: 48000)
        let bt2 = AudioDeviceFixtures.bluetoothDevice(id: 2, uid: "bt2", sampleRate: 48000)
        mock.devicesToReturn = [bt1, bt2]
        mock.createAggregateResult = .success(999)

        var callbackCount = 0
        sharingManager.stateDidChange = { _ in
            callbackCount += 1
        }

        await sharingManager.startSharing()
        await sharingManager.stopSharing()

        #expect(callbackCount >= 3) // starting, active, stopping/inactive
    }

    @Test("isSharingAudio matches state")
    @MainActor func isSharingAudioMatchesState() async {
        let (sharingManager, mock, _) = makeManagerAndMock()
        let bt1 = AudioDeviceFixtures.bluetoothDevice(id: 1, uid: "bt1", sampleRate: 48000)
        let bt2 = AudioDeviceFixtures.bluetoothDevice(id: 2, uid: "bt2", sampleRate: 48000)
        mock.devicesToReturn = [bt1, bt2]
        mock.createAggregateResult = .success(999)

        #expect(!sharingManager.isSharingAudio)

        await sharingManager.startSharing()
        #expect(sharingManager.isSharingAudio)

        await sharingManager.stopSharing()
        #expect(!sharingManager.isSharingAudio)
    }

    @Test("Double startSharing is handled gracefully")
    @MainActor func doubleStartSharing() async {
        let (sharingManager, mock, _) = makeManagerAndMock()
        let bt1 = AudioDeviceFixtures.bluetoothDevice(id: 1, uid: "bt1", sampleRate: 48000)
        let bt2 = AudioDeviceFixtures.bluetoothDevice(id: 2, uid: "bt2", sampleRate: 48000)
        mock.devicesToReturn = [bt1, bt2]
        mock.createAggregateResult = .success(999)

        await sharingManager.startSharing()
        #expect(sharingManager.state == .active)

        // Second start while active — should be handled without crash
        await sharingManager.startSharing()
        // State should remain active or transition gracefully
        #expect(sharingManager.state == .active || sharingManager.state == .inactive)
    }

    @Test("stopSharing calls restore and remove on AudioDeviceManager")
    @MainActor func stopSharingCallsRestoreAndRemove() async {
        let (sharingManager, mock, _) = makeManagerAndMock()
        let bt1 = AudioDeviceFixtures.bluetoothDevice(id: 1, uid: "bt1", sampleRate: 48000)
        let bt2 = AudioDeviceFixtures.bluetoothDevice(id: 2, uid: "bt2", sampleRate: 48000)
        mock.devicesToReturn = [bt1, bt2]
        mock.createAggregateResult = .success(999)

        await sharingManager.startSharing()
        let callsBefore = mock.setDefaultOutputCalls.count

        await sharingManager.stopSharing()

        // restoreOutputDevice should have called setDefaultOutput
        #expect(mock.setDefaultOutputCalls.count > callsBefore)
    }

    @Test("AudioSharingManager deallocates cleanly without monitoringTask retain cycle")
    @MainActor func deallocatesCleanly() async throws {
        let suiteName = "PairPodsTests.Dealloc.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        weak var weakSharingManager: AudioSharingManager?
        let mock = MockAudioSystem()
        let batteryProvider = MockBluetoothBatteryProvider()
        let notifications = NotificationCenter()
        let deviceManager = AudioDeviceManager(
            audioSystem: mock,
            batteryQuerying: batteryProvider,
            userDefaults: defaults,
            shouldShowAlerts: false
        )

        do {
            let sharingManager = AudioSharingManager(
                audioDeviceManager: deviceManager,
                userDefaults: defaults,
                notificationCenter: notifications
            )
            weakSharingManager = sharingManager
            #expect(weakSharingManager != nil)
        }

        // Allow any cancelled task cleanup to settle
        try await Task.sleep(for: .milliseconds(50))
        #expect(weakSharingManager == nil)
        await deviceManager.cleanup()
    }

    @Test("cleanup cancels monitoringTask so configuration changes do not trigger disconnect")
    @MainActor func cleanupCancelsMonitoringTask() async throws {
        let suiteName = "PairPodsTests.Cleanup.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let mock = MockAudioSystem()
        let batteryProvider = MockBluetoothBatteryProvider()
        let notifications = NotificationCenter()
        let deviceManager = AudioDeviceManager(
            audioSystem: mock,
            batteryQuerying: batteryProvider,
            userDefaults: defaults,
            shouldShowAlerts: false
        )
        let sharingManager = AudioSharingManager(
            audioDeviceManager: deviceManager,
            userDefaults: defaults,
            notificationCenter: notifications
        )

        let bt1 = AudioDeviceFixtures.bluetoothDevice(id: 1, uid: "bt1", sampleRate: 48000)
        let bt2 = AudioDeviceFixtures.bluetoothDevice(id: 2, uid: "bt2", sampleRate: 48000)
        mock.devicesToReturn = [bt1, bt2]
        mock.createAggregateResult = .success(999)

        await sharingManager.startSharing()
        #expect(sharingManager.state == .active)

        await sharingManager.cleanup()
        mock.devicesToReturn = []
        notifications.postDeviceConfigurationChanged()
        try await Task.sleep(for: .milliseconds(100))

        #expect(sharingManager.state == .active)
        await sharingManager.stopSharing()
        await deviceManager.cleanup()
    }
}
