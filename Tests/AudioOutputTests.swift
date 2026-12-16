import AVFoundation
import CoreAudio
import Foundation

@main
enum AudioOutputTests {
    static func main() {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var expected = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        precondition(AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject),
                                                &address, 0, nil, &size, &expected) == noErr
                     && expected != kAudioObjectUnknown,
                     "This integration test needs access to the actual default output device")

        let audio = AudioEngine()
        // Inspect the actual AVAudioEngine rather than trusting app-level flags.
        let underlying = Mirror(reflecting: audio).children.first { $0.label == "engine" }!.value
            as! AVAudioEngine
        var notifications = 0
        let token = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: underlying,
            queue: .main) { _ in notifications += 1 }
        defer { NotificationCenter.default.removeObserver(token); audio.stop() }

        func runLoop(_ seconds: TimeInterval) {
            RunLoop.main.run(until: Date().addingTimeInterval(seconds))
        }
        audio.start()
        runLoop(0.8)
        precondition(underlying.isRunning, "Audio must start on the system output")
        for _ in 0..<6 { audio.restartAfterInterruption() }
        runLoop(1.2)
        precondition(underlying.isRunning, "A burst of route notifications must recover playback")
        var actual = AudioDeviceID(kAudioObjectUnknown)
        var actualSize = UInt32(MemoryLayout<AudioDeviceID>.size)
        precondition(AudioUnitGetProperty(underlying.outputNode.audioUnit!,
                                          kAudioOutputUnitProperty_CurrentDevice,
                                          kAudioUnitScope_Global, 0, &actual, &actualSize) == noErr)
        precondition(actual == expected, "Engine must bind to the current default output")
        precondition(notifications < 12, "Recovery must not cause a configuration-notification loop")

        audio.restartAfterInterruption()
        audio.stop()
        runLoop(0.6)
        precondition(!underlying.isRunning, "A pending recovery must not restart disabled audio")
        audio.start()
        runLoop(0.6)
        precondition(underlying.isRunning, "Audio can be enabled again after cancelled recovery")
        print("Passed: actual output startup/binding, coalesced recovery, stop cancellation, and re-enable. No samples played.")
    }
}
