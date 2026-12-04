//
//  AudioDeviceBatteryRefreshTests.swift
//  PairPodsTests
//
//  Created by PairPods Tests on 2026-11-24.
//

import CoreAudio
import Foundation
@testable import PairPods
import Testing

@Suite("AudioDevice Non-Blocking Battery Refresh")
struct AudioDeviceBatteryRefreshTests {
    @MainActor
    private func makeManager(
        devices: [AudioDevice] = [],
        batteryProvider: MockBluetoothBatteryProvider = MockBluetoothBatteryProvider()
    ) -> (MockAudioSystem, MockBluetoothBatteryProvider, AudioDeviceManager) {
        let suiteName = "PairPodsTests.Battery.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        let mockAudio = MockAudioSystem()
        mockAudio.devicesToReturn = devices
        let manager = AudioDeviceManager(
            audioSystem: mockAudio,
            batteryQuerying: batteryProvider,
            userDefaults: defaults,
            shouldShowAlerts: false
        )
        return (mockAudio, batteryProvider, manager)
    }

    @Test("refreshCompatibleDevices does not block when battery provider stalls")
    @MainActor func refreshDoesNotBlockOnSlowBatteryProvider() async {
        let bt1 = AudioDeviceFixtures.bluetoothDevice(id: 1, uid: "20-F4-D4-49-C9-47:output")
        let batteryProvider = MockBluetoothBatteryProvider()
        batteryProvider.delay = .seconds(1.5)
        batteryProvider.resultByUID = [bt1.uid: BatteryInfo(left: 80, right: 85, case_: 90, single: nil)]

        let (_, _, manager) = makeManager(devices: [bt1], batteryProvider: batteryProvider)

        let clock = ContinuousClock()
        let elapsed = await clock.measure {
            await manager.refreshCompatibleDevices()
        }

        #expect(elapsed < .milliseconds(250))
        #expect(manager.compatibleDevices.count == 1)
        #expect(manager.compatibleDevices.first?.uid == bt1.uid)
        await manager.cleanup()
    }

    @Test("refreshCompatibleDevices skips Bluetooth when zero compatible devices exist")
    @MainActor func skipsBluetoothWhenNoCompatibleDevices() async throws {
        let speaker = AudioDeviceFixtures.builtInSpeaker()
        let usb = AudioDeviceFixtures.usbOutputDevice()
        let batteryProvider = MockBluetoothBatteryProvider()

        let (mockAudio, _, manager) = makeManager(devices: [speaker, usb], batteryProvider: batteryProvider)
        await manager.refreshCompatibleDevices()
        try await Task.sleep(for: .milliseconds(50))

        #expect(manager.compatibleDevices.isEmpty)
        #expect(batteryProvider.fetchCalls.isEmpty)

        mockAudio.devicesToReturn = []
        await manager.refreshCompatibleDevices()
        try await Task.sleep(for: .milliseconds(50))

        #expect(batteryProvider.fetchCalls.isEmpty)
        await manager.cleanup()
    }

    @Test("Background battery refresh populates batteryInfo and leaves missing devices nil")
    @MainActor func backgroundRefreshPopulatesBatteryInfo() async throws {
        let bt1 = AudioDeviceFixtures.bluetoothDevice(id: 1, uid: "AA-BB-CC-DD-EE-01:output")
        let bt2 = AudioDeviceFixtures.bluetoothDevice(id: 2, uid: "AA-BB-CC-DD-EE-02:output")
        let batteryProvider = MockBluetoothBatteryProvider()
        let expected = BatteryInfo(left: 70, right: 85, case_: 95, single: nil)
        batteryProvider.resultByUID = [bt1.uid: expected]

        let (_, _, manager) = makeManager(devices: [bt1, bt2], batteryProvider: batteryProvider)
        await manager.refreshCompatibleDevices()

        for _ in 0 ..< 40 where manager.batteryInfo(for: bt1) == nil {
            try await Task.sleep(for: .milliseconds(20))
        }

        #expect(manager.batteryInfo(for: bt1) == expected)
        #expect(manager.batteryInfo(for: bt1)?.displayLevel == 70)
        #expect(manager.batteryInfo(for: bt2) == nil)
        await manager.cleanup()
    }

    @Test("Disconnecting device prunes batteryInfo while re-enumeration preserves connected cache")
    @MainActor func disconnectPrunesAndConnectedPreservesCache() async throws {
        let bt1 = AudioDeviceFixtures.bluetoothDevice(id: 1, uid: "AA-BB-CC-DD-EE-01:output")
        let bt2 = AudioDeviceFixtures.bluetoothDevice(id: 2, uid: "AA-BB-CC-DD-EE-02:output")
        let batteryProvider = MockBluetoothBatteryProvider()
        let info1 = BatteryInfo(left: 80, right: 80, case_: nil, single: nil)
        let info2 = BatteryInfo(left: nil, right: nil, case_: nil, single: 55)
        batteryProvider.resultByUID = [bt1.uid: info1, bt2.uid: info2]

        let (mockAudio, _, manager) = makeManager(devices: [bt1, bt2], batteryProvider: batteryProvider)
        await manager.refreshCompatibleDevices()
        for _ in 0 ..< 40 where manager.batteryInfo(for: bt1) == nil || manager.batteryInfo(for: bt2) == nil {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(manager.batteryInfo(for: bt1) == info1)
        #expect(manager.batteryInfo(for: bt2) == info2)

        // Simulate bt2 disconnecting while bt1 remains connected and new query returns empty (e.g. transient timeout)
        mockAudio.devicesToReturn = [bt1]
        batteryProvider.resultByUID = [:]
        await manager.refreshCompatibleDevices()
        try await Task.sleep(for: .milliseconds(50))

        #expect(manager.batteryInfoByUID[bt2.uid] == nil)
        #expect(manager.batteryInfo(for: bt2) == nil)
        #expect(manager.batteryInfo(for: bt1) == info1)
        await manager.cleanup()
    }

    @Test("New refresh cancels prior in-flight battery refresh")
    @MainActor func newerRefreshCancelsOlderRefresh() async throws {
        let bt1 = AudioDeviceFixtures.bluetoothDevice(id: 1, uid: "AA-BB-CC-DD-EE-01:output")
        let batteryProvider = MockBluetoothBatteryProvider()
        let staleInfo = BatteryInfo(left: 15, right: 15, case_: nil, single: nil)
        let freshInfo = BatteryInfo(left: 92, right: 95, case_: nil, single: nil)

        actor CallTracker {
            var count = 0
            func next() -> Int {
                count += 1
                return count
            }
        }
        let tracker = CallTracker()

        batteryProvider.customHandler = { _ in
            let callNum = await tracker.next()
            if callNum == 1 {
                try? await Task.sleep(for: .seconds(1))
                return Task.isCancelled ? [:] : [bt1.uid: staleInfo]
            } else {
                try? await Task.sleep(for: .milliseconds(20))
                return [bt1.uid: freshInfo]
            }
        }

        let (_, _, manager) = makeManager(devices: [bt1], batteryProvider: batteryProvider)
        await manager.refreshCompatibleDevices()
        // Immediately trigger a second refresh while first is in-flight
        await manager.refreshCompatibleDevices()

        for _ in 0 ..< 40 where manager.batteryInfo(for: bt1) == nil {
            try await Task.sleep(for: .milliseconds(20))
        }

        #expect(manager.batteryInfo(for: bt1) == freshInfo)
        await manager.cleanup()
    }

    @Test("cleanup cancels in-flight battery refresh task")
    @MainActor func cleanupCancelsBatteryRefresh() async throws {
        let bt1 = AudioDeviceFixtures.bluetoothDevice(id: 1, uid: "AA-BB-CC-DD-EE-01:output")
        let batteryProvider = MockBluetoothBatteryProvider()
        batteryProvider.delay = .milliseconds(300)
        batteryProvider.resultByUID = [bt1.uid: BatteryInfo(left: 88, right: 88, case_: nil, single: nil)]

        let (_, _, manager) = makeManager(devices: [bt1], batteryProvider: batteryProvider)
        await manager.refreshCompatibleDevices()
        try await Task.sleep(for: .milliseconds(20))
        await manager.cleanup()

        try await Task.sleep(for: .milliseconds(400))
        #expect(manager.batteryInfoByUID.isEmpty)
        #expect(batteryProvider.cancelledCallCount >= 1)
    }

    @Test("IOBluetoothBatteryProvider skips syncFetcher for empty UIDs")
    func providerSkipsEmptyUIDs() async {
        final class Counter: @unchecked Sendable {
            private let lock = NSLock()
            private var value = 0
            func increment() { lock.withLock { value += 1 } }
            var count: Int { lock.withLock { value } }
        }
        let counter = Counter()
        let provider = IOBluetoothBatteryProvider(timeout: .seconds(1)) { _ in
            counter.increment()
            return [:]
        }

        let result = await provider.fetchBatteryLevels(forDeviceUIDs: [])
        #expect(result.isEmpty)
        #expect(counter.count == 0)
    }

    @Test("IOBluetoothBatteryProvider times out safely when syncFetcher stalls")
    func providerTimesOutSafely() async throws {
        let queue = DispatchQueue(label: "PairPodsTests.btTimeout.\(UUID().uuidString)")
        let provider = IOBluetoothBatteryProvider(timeout: .milliseconds(80), queue: queue) { uids in
            Thread.sleep(forTimeInterval: 0.35)
            return Dictionary(uniqueKeysWithValues: uids.map {
                ($0, BatteryInfo(left: 50, right: 50, case_: nil, single: nil))
            })
        }

        let clock = ContinuousClock()
        var result: [String: BatteryInfo] = ["placeholder": BatteryInfo(left: 1, right: 1, case_: nil, single: nil)]
        let elapsed = await clock.measure {
            result = await provider.fetchBatteryLevels(forDeviceUIDs: ["AA-BB-CC-DD-EE-FF:output"])
        }

        #expect(result.isEmpty)
        #expect(elapsed < .milliseconds(250))

        // Wait for background closure to finish to confirm single-resume ContinuationGate safety
        try await Task.sleep(for: .milliseconds(350))
    }

    @Test("A timed-out Bluetooth query skips queued hardware access")
    func providerSkipsExpiredQueuedQuery() async {
        let queue = DispatchQueue(label: "PairPodsTests.queuedBatteryQuery")
        queue.suspend()
        let provider = IOBluetoothBatteryProvider(timeout: .milliseconds(20), queue: queue) { _ in
            Issue.record("Expired query reached the Bluetooth hardware fetcher")
            return [:]
        }
        let result = await provider.fetchBatteryLevels(forDeviceUIDs: ["headphones"])
        queue.resume()
        // Drain the serial queue before the test finishes.
        await withCheckedContinuation { continuation in
            queue.async { continuation.resume() }
        }
        #expect(result.isEmpty)
    }

    @Test("IOBluetoothBatteryProvider handles task cancellation safely")
    func providerHandlesCancellationSafely() async throws {
        final class Signal: @unchecked Sendable {
            private let lock = NSLock()
            private var continuation: CheckedContinuation<Void, Never>?
            private var signaled = false

            func signal() {
                let cont: CheckedContinuation<Void, Never>? = lock.withLock {
                    if let continuation {
                        self.continuation = nil
                        return continuation
                    }
                    signaled = true
                    return nil
                }
                cont?.resume()
            }

            func wait() async {
                await withCheckedContinuation { continuation in
                    let resumeNow: Bool = lock.withLock {
                        if signaled {
                            return true
                        }
                        self.continuation = continuation
                        return false
                    }
                    if resumeNow {
                        continuation.resume()
                    }
                }
            }
        }

        let queue = DispatchQueue(label: "PairPodsTests.btCancel.\(UUID().uuidString)")
        let started = Signal()
        let provider = IOBluetoothBatteryProvider(timeout: .seconds(5), queue: queue) { uids in
            started.signal()
            Thread.sleep(forTimeInterval: 0.3)
            return Dictionary(uniqueKeysWithValues: uids.map {
                ($0, BatteryInfo(left: 50, right: 50, case_: nil, single: nil))
            })
        }

        let task = Task {
            await provider.fetchBatteryLevels(forDeviceUIDs: ["AA-BB-CC-DD-EE-FF:output"])
        }

        await started.wait()
        let clock = ContinuousClock()
        var result: [String: BatteryInfo] = ["placeholder": BatteryInfo(left: 1, right: 1, case_: nil, single: nil)]
        let elapsed = await clock.measure {
            task.cancel()
            result = await task.value
        }

        #expect(result.isEmpty)
        #expect(elapsed < .milliseconds(200))

        // Allow background block to finish cleanly
        try await Task.sleep(for: .milliseconds(350))
    }

    @Test("IOBluetoothBatteryProvider matches MAC case-insensitively and filters invalid values")
    func macMatchingAndBatteryParsingEdgeCases() {
        let uid1 = "20-f4-d4-49-c9-47:output"
        let uid2 = "11-22-33-44-55-66:output"
        let uid3 = "77-88-99-AA-BB-CC:output"
        let uid4 = "DD-EE-FF-00-11-22"

        let readings = [
            // Disconnected device with same MAC should be skipped
            IOBluetoothBatteryProvider.BluetoothBatteryReading(
                address: "20-F4-D4-49-C9-47",
                name: "Disconnected Pods",
                isConnected: false,
                left: 10,
                right: 10,
                case_: 10,
                single: nil
            ),
            // Connected device with case-insensitive MAC match and zero case/single filtered out
            IOBluetoothBatteryProvider.BluetoothBatteryReading(
                address: "20-F4-D4-49-C9-47",
                name: "AirPods Pro",
                isConnected: true,
                left: 85,
                right: 90,
                case_: 0,
                single: 0
            ),
            // Connected device reporting only case level -> displayLevel nil -> omitted
            IOBluetoothBatteryProvider.BluetoothBatteryReading(
                address: "11-22-33-44-55-66",
                name: "Case Only",
                isConnected: true,
                left: 0,
                right: 0,
                case_: 80,
                single: nil
            ),
            // Connected single-battery headphones without ":output" suffix
            IOBluetoothBatteryProvider.BluetoothBatteryReading(
                address: "dd-ee-ff-00-11-22",
                name: "Headphones",
                isConnected: true,
                left: nil,
                right: nil,
                case_: nil,
                single: 65
            ),
        ]

        let matched = IOBluetoothBatteryProvider.matchBatteryLevels(
            forDeviceUIDs: [uid1, uid2, uid3, uid4],
            readings: readings
        )

        #expect(matched[uid1] == BatteryInfo(left: 85, right: 90, case_: nil, single: nil))
        #expect(matched[uid1]?.displayLevel == 85)
        #expect(matched[uid2] == nil)
        #expect(matched[uid3] == nil)
        #expect(matched[uid4] == BatteryInfo(left: nil, right: nil, case_: nil, single: 65))
        #expect(matched[uid4]?.displayLevel == 65)
    }
}
