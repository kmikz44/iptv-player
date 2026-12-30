import SwiftUI
import AVFoundation

@main
struct IPTVPlayerApp: App {
    @StateObject private var store = PlaylistStore()
    init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        try? AVAudioSession.sharedInstance().setActive(true)
    }
    var body: some Scene {
        WindowGroup {
            ContentView().environmentObject(store)
        }
    }
}

struct Channel: Identifiable, Codable, Hashable {
    var id: String { url }
    let name: String
    let url: String
    let logo: String?
    let group: String?
    var tvgId: String? = nil
    var number: Int = 0
}

enum M3UParser {
    static func parse(_ text: String) -> [Channel] {
        var channels: [Channel] = []
        var name = "", logo: String? = nil, group: String? = nil, tvgId: String? = nil
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("#EXTINF") {
                name = line.components(separatedBy: ",").last?.trimmingCharacters(in: .whitespaces) ?? "Channel"
                logo = attribute("tvg-logo", in: line)
                group = attribute("group-title", in: line)
                tvgId = attribute("tvg-id", in: line)
            } else if line.hasPrefix("http"), !name.isEmpty {
                channels.append(Channel(name: name, url: line, logo: logo, group: group, tvgId: tvgId, number: channels.count + 1))
                name = ""; logo = nil; group = nil; tvgId = nil
            }
        }
        return channels
    }
    private static func attribute(_ key: String, in line: String) -> String? {
        guard let r = line.range(of: key + "=\"") else { return nil }
        let rest = line[r.upperBound...]
        guard let end = rest.firstIndex(of: "\"") else { return nil }
        let v = String(rest[..<end]); return v.isEmpty ? nil : v
    }
}

@MainActor
final class PlaylistStore: ObservableObject {
    @Published var channels: [Channel] = []
    @Published var favourites: Set<String> = []
    @Published var hiddenChannels: Set<String> = []
    @Published var hiddenCategories: Set<String> = []
    @Published var loading = false
    @Published var error: String?
    @AppStorage("playlistURL") var playlistURL = ""
    @AppStorage("xtreamServer") var xtreamServer = ""
    @AppStorage("xtreamUsername") var xtreamUsername = ""
    @AppStorage("xtreamPassword") var xtreamPassword = ""
    @AppStorage("externalEPGURL") var externalEPGURL = ""
    @AppStorage("streamFormat") var streamFormat = "m3u8"  // m3u8 (HLS) or ts

    var xtreamPlaylistURL: String {
        var server = xtreamServer.trimmingCharacters(in: .whitespaces)
        while server.hasSuffix("/") { server.removeLast() }
        if !server.hasPrefix("http") { server = "http://" + server }
        let u = xtreamUsername.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? xtreamUsername
        let pw = xtreamPassword.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? xtreamPassword
        return "\(server)/get.php?username=\(u)&password=\(pw)&type=m3u_plus&output=\(streamFormat)"
    }
    /// Convert a live Xtream URL between .ts and .m3u8 (HLS) per chosen format.
    func formattedURL(_ raw: String) -> URL? {
        var u = raw
        if u.contains("/live/") {
            if streamFormat == "m3u8", u.hasSuffix(".ts") {
                u = String(u.dropLast(3)) + ".m3u8"
            } else if streamFormat == "ts", u.hasSuffix(".m3u8") {
                u = String(u.dropLast(5)) + ".ts"
            }
        }
        return URL(string: u)
    }
    func loadXtream() async {
        guard !xtreamServer.isEmpty, !xtreamUsername.isEmpty else {
            error = "Enter your Xtream server and username."; return
        }
        playlistURL = xtreamPlaylistURL
        await load()
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: "favourites"),
           let favs = try? JSONDecoder().decode(Set<String>.self, from: data) { favourites = favs }
        if let data = UserDefaults.standard.data(forKey: "hiddenChannels"),
           let v = try? JSONDecoder().decode(Set<String>.self, from: data) { hiddenChannels = v }
        if let data = UserDefaults.standard.data(forKey: "hiddenCategories"),
           let v = try? JSONDecoder().decode(Set<String>.self, from: data) { hiddenCategories = v }
        if let data = UserDefaults.standard.data(forKey: "channelsCache"),
           let cached = try? JSONDecoder().decode([Channel].self, from: data) { channels = cached }
    }
    func toggleFavourite(_ c: Channel) {
        if favourites.contains(c.id) { favourites.remove(c.id) } else { favourites.insert(c.id) }
        if let data = try? JSONEncoder().encode(favourites) {
            UserDefaults.standard.set(data, forKey: "favourites")
        }
    }
    func hideChannel(_ c: Channel) {
        hiddenChannels.insert(c.id); saveHidden()
    }
    func hideCategory(_ g: String) {
        hiddenCategories.insert(g); saveHidden()
    }
    func restoreAllHidden() {
        hiddenChannels = []; hiddenCategories = []; saveHidden()
    }
    private func saveHidden() {
        if let d = try? JSONEncoder().encode(hiddenChannels) {
            UserDefaults.standard.set(d, forKey: "hiddenChannels")
        }
        if let d = try? JSONEncoder().encode(hiddenCategories) {
            UserDefaults.standard.set(d, forKey: "hiddenCategories")
        }
    }
    func load() async {
        guard let url = URL(string: playlistURL), url.scheme != nil else {
            error = "Enter a valid playlist URL (M3U/M3U8)."; return
        }
        loading = true; error = nil
        defer { loading = false }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let text = String(decoding: data, as: UTF8.self)
            let parsed = M3UParser.parse(text)
            if parsed.isEmpty { error = "No channels found in that playlist."; return }
            channels = parsed
            if let cache = try? JSONEncoder().encode(parsed) {
                UserDefaults.standard.set(cache, forKey: "channelsCache")
            }
        } catch { self.error = "Could not load playlist: \(error.localizedDescription)" }
    }
}
