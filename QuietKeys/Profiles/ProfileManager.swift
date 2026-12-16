import Foundation

/// A switch profile: one folder of samples described by a manifest.json.
/// Adding a new profile is drop-in — new folder + manifest, no code changes.
struct Profile: Identifiable, Hashable {
    struct KeyEntry: Codable, Hashable {
        let down: [String]
        let up: [String]
    }

    let id: String
    let name: String
    let brand: String
    let type: String
    let gain: Float
    let keys: [String: KeyEntry]
    let directory: URL

    private struct Manifest: Codable {
        let id: String
        let name: String
        let brand: String
        let type: String
        let gain: Float?
        let keys: [String: KeyEntry]
    }

    init?(directory: URL) {
        let manifestURL = directory.appendingPathComponent("manifest.json")
        guard let data = try? Data(contentsOf: manifestURL),
              let m = try? JSONDecoder().decode(Manifest.self, from: data)
        else { return nil }
        id = m.id
        name = m.name
        brand = m.brand
        type = m.type
        gain = m.gain ?? 1.0
        keys = m.keys
        self.directory = directory
    }
}

/// A selectable mouse pack. Legacy `_mouse` manifests need no new fields.
struct MouseManifest: Identifiable {
    static let defaultID = "_mouse"
    let id: String
    let name: String
    let brand: String
    let gain: Float
    let buttons: [MouseButton: Profile.KeyEntry]
    let directory: URL

    private struct Manifest: Codable {
        let id: String?
        let name: String?
        let brand: String?
        let gain: Float?
        let buttons: [String: Profile.KeyEntry]
    }

    init?(directory: URL) {
        let manifestURL = directory.appendingPathComponent("manifest.json")
        guard let data = try? Data(contentsOf: manifestURL),
              let m = try? JSONDecoder().decode(Manifest.self, from: data)
        else { return nil }
        var mapped: [MouseButton: Profile.KeyEntry] = [:]
        for (key, entry) in m.buttons {
            if let button = MouseButton(rawValue: key) { mapped[button] = entry }
        }
        guard mapped.values.contains(where: { !$0.down.isEmpty || !$0.up.isEmpty })
        else { return nil }
        id = m.id ?? directory.lastPathComponent
        name = m.name ?? (id == Self.defaultID ? "Default mouse clicks" : directory.lastPathComponent)
        brand = m.brand ?? "Quiet Keys"
        gain = m.gain ?? 0.9
        buttons = mapped
        self.directory = directory
    }
}

/// Discovers profiles in the app bundle and in the user's Application Support
/// directory (`~/Library/Application Support/Quiet Keys/Profiles`), so users
/// can add their own sample sets without rebuilding the app.
final class ProfileManager {
    private(set) var profiles: [Profile] = []
    private(set) var mouseProfiles: [MouseManifest] = []
    private let profileRoots: [URL]
    private let mouseProfileRoots: [URL]

    var mouseBrands: [String] {
        Array(Set(mouseProfiles.map(\.brand))).sorted()
    }

    func mouseProfiles(for brand: String) -> [MouseManifest] {
        mouseProfiles.filter { $0.brand == brand }
    }

    func mouseProfile(id: String) -> MouseManifest? {
        mouseProfiles.first { $0.id == id }
    }

    func resolvedMouseProfileID(_ requested: String) -> String {
        if mouseProfile(id: requested) != nil { return requested }
        return mouseProfile(id: MouseManifest.defaultID)?.id
            ?? mouseProfiles.first?.id ?? MouseManifest.defaultID
    }

    var brands: [String] {
        var seen = Set<String>()
        return profiles.map(\.brand).filter { seen.insert($0).inserted }
    }

    func profiles(for brand: String) -> [Profile] {
        profiles.filter { $0.brand == brand }
    }

    func profile(id: String) -> Profile? {
        profiles.first { $0.id == id }
    }

    init(profileRoots: [URL]? = nil, mouseProfileRoots: [URL]? = nil) {
        self.profileRoots = profileRoots ?? Self.searchRoots(folder: "Profiles")
        self.mouseProfileRoots = mouseProfileRoots ?? Self.searchRoots(folder: "MouseProfiles")
        reload()
    }

    func reload() {
        var found: [Profile] = []
        var mice: [MouseManifest] = []
        for root in profileRoots {
            guard let entries = try? FileManager.default.contentsOfDirectory(
                at: root, includingPropertiesForKeys: [.isDirectoryKey],
                options: .skipsHiddenFiles)
            else { continue }
            for dir in entries.sorted(by: { $0.path < $1.path }) {
                if dir.lastPathComponent == "_mouse" {
                    if let mouse = MouseManifest(directory: dir),
                       !mice.contains(where: { $0.id == mouse.id }) {
                        mice.append(mouse)
                    }
                    continue
                }
                if let profile = Profile(directory: dir),
                   !found.contains(where: { $0.id == profile.id }) {
                    found.append(profile)
                }
            }
        }
        for root in mouseProfileRoots {
            guard let entries = try? FileManager.default.contentsOfDirectory(
                at: root, includingPropertiesForKeys: [.isDirectoryKey],
                options: .skipsHiddenFiles) else { continue }
            for dir in entries.sorted(by: { $0.path < $1.path }) {
                if let mouse = MouseManifest(directory: dir),
                   !mice.contains(where: { $0.id == mouse.id }) {
                    mice.append(mouse)
                }
            }
        }
        profiles = found.sorted { ($0.brand, $0.name) < ($1.brand, $1.name) }
        mouseProfiles = mice.sorted { ($0.brand, $0.name) < ($1.brand, $1.name) }
    }

    private static func searchRoots(folder: String) -> [URL] {
        var roots: [URL] = []
        if let bundled = Bundle.main.resourceURL?.appendingPathComponent(folder) {
            roots.append(bundled)
        }
        if let support = FileManager.default.urls(for: .applicationSupportDirectory,
                                                  in: .userDomainMask).first {
            roots.append(support.appendingPathComponent("Quiet Keys/\(folder)"))
        }
        return roots
    }
}
