//
//  MockBluetoothBatteryProvider.swift
//  PairPodsTests
//
//  Created by PairPods Tests on 2026-11-24.
//

import Foundation
@testable import PairPods

final class MockBluetoothBatteryProvider: BluetoothBatteryQuerying, @unchecked Sendable {
    private let lock = NSLock()
    private var _resultByUID: [String: BatteryInfo] = [:]
    private var _fetchCalls: [[String]] = []
    private var _cancelledCallCount = 0
    private var _delay: Duration?
    private var _customHandler: (@Sendable ([String]) async -> [String: BatteryInfo])?

    var resultByUID: [String: BatteryInfo] {
        get { lock.withLock { _resultByUID } }
        set { lock.withLock { _resultByUID = newValue } }
    }

    var fetchCalls: [[String]] {
        lock.withLock { _fetchCalls }
    }

    var cancelledCallCount: Int {
        lock.withLock { _cancelledCallCount }
    }

    var delay: Duration? {
        get { lock.withLock { _delay } }
        set { lock.withLock { _delay = newValue } }
    }

    var customHandler: (@Sendable ([String]) async -> [String: BatteryInfo])? {
        get { lock.withLock { _customHandler } }
        set { lock.withLock { _customHandler = newValue } }
    }

    func fetchBatteryLevels(forDeviceUIDs uids: [String]) async -> [String: BatteryInfo] {
        let (delay, customHandler, fallbackResult) = lock.withLock {
            _fetchCalls.append(uids)
            return (_delay, _customHandler, _resultByUID)
        }

        if let customHandler {
            return await customHandler(uids)
        }

        if let delay {
            do {
                try await Task.sleep(for: delay)
            } catch {
                lock.withLock { _cancelledCallCount += 1 }
                return [:]
            }
        }

        if Task.isCancelled {
            lock.withLock { _cancelledCallCount += 1 }
            return [:]
        }

        return lock.withLock {
            let result = _resultByUID.isEmpty ? fallbackResult : _resultByUID
            return result.filter { uids.contains($0.key) }
        }
    }
}
