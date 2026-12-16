import Foundation

@main
enum MouseProfilesTests {
    static func main() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        let keyboards = root.appendingPathComponent("Profiles")
        let mice = root.appendingPathComponent("MouseProfiles")
        let source = URL(fileURLWithPath: CommandLine.arguments[1])
        let sound = source.appendingPathComponent("QuietKeys/Resources/Profiles/_mouse/mouse_left_1.wav")

        func pack(_ directory: URL, _ manifest: [String: Any]) throws {
            try fm.createDirectory(at: directory, withIntermediateDirectories: true)
            try JSONSerialization.data(withJSONObject: manifest).write(
                to: directory.appendingPathComponent("manifest.json"))
            for name in ["press.wav", "release.wav"] {
                try fm.copyItem(at: sound, to: directory.appendingPathComponent(name))
            }
        }
        let buttons: [String: Any] = [
            "mouse_left": ["down": ["press.wav"], "up": ["release.wav"]],
            "unknown_button": ["down": ["press.wav"], "up": []],
        ]
        try pack(keyboards.appendingPathComponent("_mouse"), ["buttons": buttons])
        try pack(keyboards.appendingPathComponent("keyboard"), [
            "id": "keyboard", "name": "Keyboard", "brand": "Test", "type": "linear",
            "keys": ["default": ["down": ["press.wav"], "up": []]],
        ])
        let custom = mice.appendingPathComponent("custom")
        try pack(custom, ["id": "custom", "name": "Custom mouse", "brand": "Test",
                          "gain": 0.5, "buttons": buttons])
        try pack(mice.appendingPathComponent("duplicate"), [
            "id": "_mouse", "name": "Duplicate", "buttons": buttons,
        ])
        try pack(mice.appendingPathComponent("empty"), ["id": "empty", "buttons": [:]])
        try pack(mice.appendingPathComponent("unknown"), [
            "buttons": ["unknown": ["down": ["press.wav"], "up": []]],
        ])
        let malformed = mice.appendingPathComponent("malformed")
        try fm.createDirectory(at: malformed, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: malformed.appendingPathComponent("manifest.json"))

        let manager = ProfileManager(profileRoots: [keyboards], mouseProfileRoots: [mice])
        precondition(manager.profiles.map(\.id) == ["keyboard"], "Mouse packs must stay out of keyboards")
        precondition(Set(manager.mouseProfiles.map(\.id)) == Set(["_mouse", "custom"]))
        precondition(manager.mouseProfile(id: "_mouse")?.name == "Default mouse clicks")
        precondition(manager.mouseProfile(id: "_mouse")?.gain == 0.9)
        precondition(manager.resolvedMouseProfileID("custom") == "custom")
        precondition(manager.resolvedMouseProfileID("removed") == "_mouse")
        let profile = manager.profile(id: "keyboard")!
        let mouse = manager.mouseProfile(id: "custom")!
        precondition(mouse.buttons.count == 1, "Unknown buttons must be ignored")
        let bank = SampleBank(profile: profile, mouseManifest: mouse, sampleRate: 48_000)
        precondition(bank.mouseGain == 0.5)
        precondition(bank.nextBuffer(for: .default, isDown: true) != nil)
        precondition(bank.nextMouseBuffer(for: .mouse_left, isDown: true) != nil)
        precondition(bank.nextMouseBuffer(for: .mouse_left, isDown: false) != nil)
        precondition(bank.nextMouseBuffer(for: .mouse_right, isDown: true) == nil)
        let silentBank = SampleBank(profile: profile, mouseManifest: nil, sampleRate: 48_000)
        precondition(silentBank.nextMouseBuffer(for: .mouse_left, isDown: true) == nil)
        precondition(silentBank.nextBuffer(for: .default, isDown: true) != nil)

        try fm.removeItem(at: custom)
        manager.reload()
        precondition(manager.mouseProfile(id: "custom") == nil, "Reload must discard removed packs")
        precondition(manager.resolvedMouseProfileID("custom") == "_mouse")
        try fm.removeItem(at: keyboards.appendingPathComponent("_mouse"))
        try fm.removeItem(at: mice.appendingPathComponent("duplicate"))
        manager.reload()
        precondition(manager.mouseProfiles.isEmpty, "Reload must discard the legacy pack too")
        precondition(manager.resolvedMouseProfileID("missing") == "_mouse")
        print("Passed: legacy/custom discovery, duplicate/invalid packs, fallback, reload, and press/release audio loading.")
    }
}
