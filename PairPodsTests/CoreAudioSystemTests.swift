//
//  CoreAudioSystemTests.swift
//  PairPodsTests
//
//  Created by PairPods Tests on 2026-11-24.
//

import CoreAudio
@testable import PairPods
import Testing

@Suite("CoreAudioSystem")
struct CoreAudioSystemTests {
    @Test("fetchDeviceID returns nil for unknown device UID")
    func fetchDeviceIDReturnsNilForUnknownUID() async {
        let system = CoreAudioSystem()
        let deviceID = await system.fetchDeviceID(deviceUID: "com.wozniakpawel.PairPods.nonexistent.\(UUID().uuidString)")
        #expect(deviceID == nil)
    }

    @Test("fetchDeviceID round-trips with fetchAllAudioDevices")
    func fetchDeviceIDRoundTripsExistingDevices() async throws {
        let system = CoreAudioSystem()
        let devices = try await system.fetchAllAudioDevices()

        for device in devices {
            let resolvedID = await system.fetchDeviceID(deviceUID: device.uid)
            #expect(resolvedID == device.id)
            // CoreAudio discovery must not eagerly query Bluetooth battery
            #expect(device.batteryInfo == nil)
        }
    }
}
