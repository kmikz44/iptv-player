import Foundation

struct XtreamCategory: Identifiable, Decodable {
    let category_id: String
    let category_name: String
    var id: String { category_id }
}
struct VodItem: Identifiable, Decodable {
    let stream_id: Int
    let name: String
    let stream_icon: String?
    let category_id: String?
    let container_extension: String?
    var id: Int { stream_id }
}
struct SeriesItem: Identifiable, Decodable {
    let series_id: Int
    let name: String
    let cover: String?
    let category_id: String?
    var id: Int { series_id }
}
struct Episode: Identifiable, Decodable {
    let id: String
    let title: String
    let container_extension: String?
    let episode_num: Int?
}
private struct SeriesInfo: Decodable {
    let episodes: [String: [Episode]]?
}

enum XtreamAPI {
    static func base(server: String) -> String {
        var s = server.trimmingCharacters(in: .whitespaces)
        while s.hasSuffix("/") { s.removeLast() }
        if !s.hasPrefix("http") { s = "http://" + s }
        return s
    }
    private static func get<T: Decodable>(_ type: T.Type, server: String, user: String,
                                          pass: String, action: String,
                                          extra: String = "") async throws -> T {
        let urlString = "\(base(server: server))/player_api.php?username=\(user)&password=\(pass)&action=\(action)\(extra)"
        guard let url = URL(string: urlString) else { throw URLError(.badURL) }
        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode(T.self, from: data)
    }
    static func vodCategories(server: String, user: String, pass: String) async throws -> [XtreamCategory] {
        try await get([XtreamCategory].self, server: server, user: user, pass: pass, action: "get_vod_categories")
    }
    static func vodStreams(server: String, user: String, pass: String, category: String?) async throws -> [VodItem] {
        let extra = category.map { "&category_id=\($0)" } ?? ""
        return try await get([VodItem].self, server: server, user: user, pass: pass, action: "get_vod_streams", extra: extra)
    }
    static func seriesCategories(server: String, user: String, pass: String) async throws -> [XtreamCategory] {
        try await get([XtreamCategory].self, server: server, user: user, pass: pass, action: "get_series_categories")
    }
    static func series(server: String, user: String, pass: String, category: String?) async throws -> [SeriesItem] {
        let extra = category.map { "&category_id=\($0)" } ?? ""
        return try await get([SeriesItem].self, server: server, user: user, pass: pass, action: "get_series", extra: extra)
    }
    static func episodes(server: String, user: String, pass: String, seriesId: Int) async throws -> [Episode] {
        let info = try await get(SeriesInfo.self, server: server, user: user, pass: pass,
                                 action: "get_series_info", extra: "&series_id=\(seriesId)")
        let all = (info.episodes ?? [:]).values.flatMap { $0 }
        return all.sorted { ($0.episode_num ?? 0) < ($1.episode_num ?? 0) }
    }
    static func movieURL(server: String, user: String, pass: String, item: VodItem) -> URL? {
        URL(string: "\(base(server: server))/movie/\(user)/\(pass)/\(item.stream_id).\(item.container_extension ?? "mp4")")
    }
    static func episodeURL(server: String, user: String, pass: String, episode: Episode) -> URL? {
        URL(string: "\(base(server: server))/series/\(user)/\(pass)/\(episode.id).\(episode.container_extension ?? "mp4")")
    }
}
