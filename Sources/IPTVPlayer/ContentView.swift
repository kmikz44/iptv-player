import SwiftUI
import AVKit

struct Theme: Identifiable {
    let id: String; let name: String
    let bg: Color; let panel: Color; let accent: Color; let border: Color
    static let all: [Theme] = [
        Theme(id: "darkBlue", name: "Dark Blue",
              bg: Color(red: 0.04, green: 0.07, blue: 0.12),
              panel: Color(red: 0.05, green: 0.08, blue: 0.13),
              accent: .orange, border: .gray),
        Theme(id: "black", name: "Black",
              bg: .black, panel: Color(white: 0.07),
              accent: .orange, border: Color(white: 0.35)),
        Theme(id: "metallicSilver", name: "Metallic Silver",
              bg: Color(red: 0.16, green: 0.18, blue: 0.21),
              panel: Color(red: 0.23, green: 0.26, blue: 0.30),
              accent: Color(red: 0.75, green: 0.85, blue: 1.0), border: Color(white: 0.65)),
        Theme(id: "metallicGold", name: "Metallic Gold",
              bg: Color(red: 0.13, green: 0.10, blue: 0.04),
              panel: Color(red: 0.20, green: 0.15, blue: 0.06),
              accent: Color(red: 1.0, green: 0.78, blue: 0.25), border: Color(red: 0.72, green: 0.55, blue: 0.22)),
        Theme(id: "metallicBlackChrome", name: "Black Chrome",
              bg: Color(red: 0.05, green: 0.05, blue: 0.07),
              panel: Color(red: 0.12, green: 0.12, blue: 0.15),
              accent: Color(red: 0.65, green: 0.75, blue: 0.9), border: Color(white: 0.5)),
        Theme(id: "emerald", name: "Emerald",
              bg: Color(red: 0.02, green: 0.10, blue: 0.07),
              panel: Color(red: 0.03, green: 0.14, blue: 0.10),
              accent: Color(red: 0.35, green: 0.95, blue: 0.65), border: Color(red: 0.2, green: 0.5, blue: 0.38)),
        Theme(id: "burgundy", name: "Burgundy",
              bg: Color(red: 0.11, green: 0.03, blue: 0.06),
              panel: Color(red: 0.16, green: 0.04, blue: 0.09),
              accent: Color(red: 1.0, green: 0.55, blue: 0.45), border: Color(red: 0.5, green: 0.22, blue: 0.3)),
    ]
    static func named(_ id: String) -> Theme { all.first { $0.id == id } ?? all[0] }
}

struct ContentView: View {
    @EnvironmentObject var store: PlaylistStore
    @AppStorage("theme") private var themeId = "metallicSilver"
    @Environment(\.horizontalSizeClass) private var sizeClass
    private var categoryWidth: CGFloat { sizeClass == .regular ? 240 : 118 }
    private var theme: Theme { Theme.named(themeId) }
    private var bg: Color { theme.bg }
    private var panel: Color { theme.panel }
    private var starColor: Color { theme.accent }
    @State private var search = ""
    enum Pane { case categories, channels, favourites, settings, epg, vod, series }
    @State private var pane: Pane = .categories
    @State private var current: Channel?
    @State private var player: AVPlayer?
    @State private var fullscreen = false
    @State private var sortAZ = false
    @State private var groupFilter: String?

    var filtered: [Channel] {
        var list = store.channels.filter {
            !store.hiddenChannels.contains($0.id) &&
            !store.hiddenCategories.contains($0.group ?? "") &&
            (pane != .favourites || store.favourites.contains($0.id)) &&
            (groupFilter == nil || $0.group == groupFilter) &&
            (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search))
        }
        if sortAZ { list.sort { $0.name < $1.name } }
        return list
    }
    var groups: [String] {
        Array(Set(store.channels.compactMap { $0.group }))
            .filter { !store.hiddenCategories.contains($0) }.sorted()
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [theme.panel, bg, theme.panel],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            Screws().ignoresSafeArea()
            VStack(spacing: 10) {
                topBar
                preview
                lowerPane
                bottomBar
            }
            .padding(.horizontal, 12)
            .padding(.top, 4)
            if store.loading { ProgressView().tint(.white) }
        }
        .preferredColorScheme(.dark)
        .fullScreenCover(isPresented: $fullscreen) {
            if let current { PlayerView(channel: current) }
        }
        .onAppear { if current == nil { current = store.channels.first } }
    }

    var topBar: some View {
        HStack {
            topButton(pane == .favourites ? "star.fill" : "star", "FAV", tint: starColor) {
                pane = pane == .favourites ? .categories : .favourites
            }
            Spacer()
            topButton("clock", "SET") { pane = pane == .settings ? .categories : .settings }
            Spacer()
            topButton("list.bullet.rectangle", "EPG") { pane = pane == .epg ? .categories : .epg }
            Spacer()
            topButton("xmark", "EXIT") {
                player?.pause(); player = nil; current = nil
            }
        }
        .padding(.horizontal, 8)
    }
    func topButton(_ icon: String, _ label: String, tint: Color = .gray,
                   action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon).foregroundStyle(tint)
                Text(label).foregroundStyle(.gray)
            }.font(.system(size: 17, weight: .medium))
        }
    }

    var preview: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14).fill(Color.black)
            if let player {
                PlayerControllerView(player: player, inline: true)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "tv").font(.largeTitle).foregroundStyle(.gray)
                    Text(store.channels.isEmpty ? "Add your Xtream login in SET below" : "Select a channel")
                        .foregroundStyle(.gray)
                }
            }
        }
        .aspectRatio(16/9, contentMode: .fit)
        .overlay(RoundedRectangle(cornerRadius: 14)
            .stroke(LinearGradient(colors: [.white.opacity(0.85), theme.border, .black.opacity(0.6)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 3))
        .onTapGesture { if current != nil { fullscreen = true } }
    }

    @ViewBuilder var lowerPane: some View {
        switch pane {
        case .settings:
            SettingsView()
        case .epg:
            EPGView(channel: current)
        case .categories, .channels, .favourites:
            VStack(spacing: 10) { breadcrumb; searchRow; twoColumns }
        case .vod:
            VodView { url, title in playURL(url, title: title) }
        case .series:
            SeriesView { url, title in playURL(url, title: title) }
        }
    }

    var categoryList: some View {
        ScrollView {
            LazyVStack(spacing: 8) {
                ForEach(groups, id: \.self) { g in
                    HStack {
                        Image(systemName: "folder").foregroundStyle(.gray)
                        Text(g).foregroundStyle(.white).lineLimit(1)
                        Spacer()
                        Text("\(store.channels.filter { $0.group == g }.count)")
                            .foregroundStyle(.gray)
                        Image(systemName: "chevron.right").foregroundStyle(.gray)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 14)
                    .background(panel)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(theme.border.opacity(0.5)))
                    .contentShape(Rectangle())
                    .onTapGesture { groupFilter = groupFilter == g ? nil : g; pane = .channels }
                    .contextMenu {
                        Button(role: .destructive) { store.hideCategory(g) } label: {
                            Label("Remove category", systemImage: "eye.slash")
                        }
                    }
                }
            }.padding(.bottom, 12)
        }
    }

    var twoColumns: some View {
        HStack(alignment: .top, spacing: 8) {
            categoryList.frame(width: categoryWidth)
            channelList
        }
    }

    var bottomBar: some View {
        HStack(spacing: 8) {
            bottomButton("TV", "tv", active: [.categories, .channels, .favourites].contains(pane)) { pane = .channels }
            bottomButton("VOD", "film", active: pane == .vod) { pane = .vod }
            bottomButton("SERIES", "rectangle.stack", active: pane == .series) { pane = .series }
            bottomButton("INFO", "info.circle", active: pane == .settings) { pane = .settings }
        }
        .padding(.bottom, 6)
    }
    func bottomButton(_ label: String, _ icon: String, active: Bool,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon)
                Text(label).font(.system(size: 12, weight: .bold))
            }
            .foregroundStyle(active ? theme.accent : .white.opacity(0.85))
            .frame(maxWidth: .infinity).padding(.vertical, 9)
            .background(LinearGradient(colors: [theme.panel, bg],
                                       startPoint: .top, endPoint: .bottom))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10)
                .stroke(active ? theme.accent : theme.border.opacity(0.7), lineWidth: active ? 1.6 : 1))
        }
    }

    func playURL(_ url: URL, title: String) {
        player?.pause()
        let p = AVPlayer(url: url); player = p; p.play()
        current = Channel(name: title, url: url.absoluteString, logo: nil, group: nil)
    }

    var breadcrumb: some View {
        HStack {
            Text("TV / \(groupFilter ?? current?.group ?? "ALL") / \(filtered.count) RECORDS")
                .foregroundStyle(.white).font(.system(size: 16, weight: .medium)).lineLimit(1)
            Spacer()
            Button { sortAZ.toggle() } label: {
                Image(systemName: "arrow.up.arrow.down").foregroundStyle(.gray)
            }
        }
    }

    var searchRow: some View {
        HStack(spacing: 12) {
            Button {
                if pane == .channels { pane = .categories; groupFilter = nil }
            } label: {
                Image(systemName: "chevron.left").foregroundStyle(.white)
                    .frame(width: 52, height: 44)
                    .background(Color.white.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.gray)
                TextField("Search", text: $search).foregroundStyle(.white)
            }
            .padding(.horizontal, 10).frame(height: 44)
        }
    }

    var channelList: some View {
        ScrollView {
            LazyVStack(spacing: 8) {
                ForEach(filtered) { ch in row(ch) }
            }.padding(.bottom, 12)
        }
    }

    func row(_ ch: Channel) -> some View {
        HStack(spacing: 12) {
            if let logo = ch.logo, let url = URL(string: logo) {
                AsyncImage(url: url) { img in img.resizable().scaledToFit() }
                    placeholder: { Image(systemName: "tv").foregroundStyle(.gray) }
                    .frame(width: 56, height: 36)
            } else {
                Image(systemName: "tv").foregroundStyle(.gray).frame(width: 56, height: 36)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(ch.name).foregroundStyle(.white)
                    .font(.system(size: 17)).lineLimit(1)
                HStack(spacing: 8) {
                    Text("\(ch.number)")
                        .font(.system(size: 13)).foregroundStyle(.black)
                        .padding(.horizontal, 7).padding(.vertical, 2)
                        .background(Color.gray.opacity(0.85))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    if current?.id == ch.id {
                        Text("Now Playing…").foregroundStyle(.gray).font(.system(size: 14))
                    } else {
                        Text("-").foregroundStyle(.gray)
                    }
                }
            }
            Spacer()
            Button { store.toggleFavourite(ch) } label: {
                Image(systemName: store.favourites.contains(ch.id) ? "star.fill" : "star")
                    .foregroundStyle(starColor).font(.system(size: 22))
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(current?.id == ch.id ? Color.black : panel)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10)
            .stroke(current?.id == ch.id ? theme.accent : theme.border.opacity(0.5)))
        .contentShape(Rectangle())
        .onTapGesture { play(ch) }
        .contextMenu {
            Button(role: .destructive) { store.hideChannel(ch) } label: {
                Label("Remove channel", systemImage: "eye.slash")
            }
            if let g = ch.group {
                Button(role: .destructive) { store.hideCategory(g) } label: {
                    Label("Remove category", systemImage: "folder.badge.minus")
                }
            }
        }
    }

    func play(_ ch: Channel) {
        current = ch
        player?.pause()
        if let url = store.formattedURL(ch.url) {
            let p = AVPlayer(url: url); player = p; p.play()
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject var store: PlaylistStore
    @AppStorage("theme") private var themeId = "darkBlue"
    @Environment(\.dismiss) var dismiss
    var body: some View {
            Form {
                Section("Theme") {
                    Picker("Theme", selection: $themeId) {
                        ForEach(Theme.all) { t in
                            HStack {
                                Circle().fill(t.panel).frame(width: 18, height: 18)
                                    .overlay(Circle().stroke(t.accent))
                                Text(t.name)
                            }.tag(t.id)
                        }
                    }.pickerStyle(.inline)
                }
                Section("Xtream Codes") {
                    TextField("Server (e.g. http://example.com:8080)", text: $store.xtreamServer)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                    TextField("Username", text: $store.xtreamUsername)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    SecureField("Password", text: $store.xtreamPassword)
                    Button("Connect") { Task { await store.loadXtream() } }
                }
                Section("Stream format") {
                    Picker("Format", selection: $store.streamFormat) {
                        Text("HLS (.m3u8) — recommended").tag("m3u8")
                        Text("TS (.ts)").tag("ts")
                    }.pickerStyle(.inline)
                    Text("HLS plays best on iPhone/iPad. Switch to TS only if your provider requires it, then reconnect.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("External EPG (XMLTV)") {
                    TextField("EPG URL (.xml or .xml.gz)", text: $store.externalEPGURL)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                    Text("Leave empty to use your Xtream provider's guide.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("Or M3U playlist") {
                    TextField("M3U playlist URL", text: $store.playlistURL)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                    Button("Load playlist") { Task { await store.load() } }
                    if store.loading { ProgressView() }
                    if let e = store.error { Text(e).foregroundStyle(.red) }
                    if !store.channels.isEmpty {
                        Text("\(store.channels.count) channels loaded").foregroundStyle(.secondary)
                    }
                }
                Section("Removed categories & channels") {
                    Text("\(store.hiddenCategories.count) categories, \(store.hiddenChannels.count) channels removed")
                        .foregroundStyle(.secondary)
                    Text("Long-press a category or channel to remove it.")
                        .font(.footnote).foregroundStyle(.secondary)
                    if !store.hiddenCategories.isEmpty || !store.hiddenChannels.isEmpty {
                        Button("Restore all") { store.restoreAllHidden() }
                    }
                }
                Section {
                    Text("Use a service you have the rights to watch. This app contains no channels or content of its own.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .scrollContentBackground(.hidden)
    }
}

struct EPGView: View {
    let channel: Channel?
    @EnvironmentObject var store: PlaylistStore
    @Environment(\.dismiss) var dismiss
    @State private var programmes: [(String, String)] = []
    @State private var status = "Loading guide…"
    var body: some View {
            List {
                if programmes.isEmpty { Text(status).foregroundStyle(.secondary) }
                ForEach(Array(programmes.enumerated()), id: \.offset) { _, p in
                    VStack(alignment: .leading) {
                        Text(p.0).font(.caption).foregroundStyle(.secondary)
                        Text(p.1)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .task { await load() }
    }
    func load() async {
        guard let channel, let tvg = channel.tvgId, !tvg.isEmpty else {
            status = "No guide data for this channel."; return
        }
        let urlString: String
        if !store.externalEPGURL.trimmingCharacters(in: .whitespaces).isEmpty {
            urlString = store.externalEPGURL.trimmingCharacters(in: .whitespaces)
        } else {
            guard !store.xtreamServer.isEmpty else {
                status = "No guide data for this channel."; return
            }
            var server = store.xtreamServer
            while server.hasSuffix("/") { server.removeLast() }
            if !server.hasPrefix("http") { server = "http://" + server }
            urlString = "\(server)/xmltv.php?username=\(store.xtreamUsername)&password=\(store.xtreamPassword)"
        }
        guard let url = URL(string: urlString) else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let xml = String(decoding: data, as: UTF8.self)
            programmes = EPGParser.programmes(in: xml, channelId: tvg)
            if programmes.isEmpty { status = "No guide data for this channel." }
        } catch { status = "Could not load guide." }
    }
}

enum EPGParser {
    static func programmes(in xml: String, channelId: String) -> [(String, String)] {
        var out: [(String, String)] = []
        let pattern = "<programme start=\"([^\"]+)\" stop=\"([^\"]+)\" channel=\"\(NSRegularExpression.escapedPattern(for: channelId))\">.*?<title[^>]*>([^<]+)</title>"
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) else { return [] }
        let ns = xml as NSString
        for m in re.matches(in: xml, range: NSRange(location: 0, length: ns.length)).prefix(50) {
            let start = ns.substring(with: m.range(at: 1))
            let title = ns.substring(with: m.range(at: 3))
            out.append((format(start), title))
        }
        return out
    }
    static func format(_ s: String) -> String {
        // XMLTV: yyyyMMddHHmmss +zzzz
        let f = DateFormatter(); f.dateFormat = "yyyyMMddHHmmss Z"
        guard let d = f.date(from: s) else { return s }
        let o = DateFormatter(); o.dateFormat = "EEE HH:mm"
        return o.string(from: d)
    }
}

struct PlayerView: View {
    let channel: Channel
    @Environment(\.dismiss) var dismiss
    @State private var player: AVPlayer?
    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black.ignoresSafeArea()
            if let player { PlayerControllerView(player: player, inline: false).ignoresSafeArea() }
            Button { dismiss() } label: {
                Image(systemName: "xmark.circle.fill").font(.title)
                    .foregroundStyle(.white.opacity(0.85))
            }.padding()
        }
        .onAppear {
            if let url = URL(string: channel.url) {
                let p = AVPlayer(url: url); player = p; p.play()
            }
        }
        .onDisappear { player?.pause(); player = nil }
    }
}


struct Screws: View {
    var body: some View {
        GeometryReader { geo in
            ForEach([(14.0, 54.0), (geo.size.width - 14, 54.0),
                     (14.0, geo.size.height - 14), (geo.size.width - 14, geo.size.height - 14)],
                    id: \.0) { pos in
                ZStack {
                    Circle().fill(LinearGradient(colors: [.white.opacity(0.9), .gray, .black.opacity(0.7)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                    Rectangle().fill(Color.black.opacity(0.55))
                        .frame(width: 9, height: 1.6).rotationEffect(.degrees(38))
                }
                .frame(width: 13, height: 13)
                .position(x: pos.0, y: pos.1)
            }
        }
        .allowsHitTesting(false)
    }
}

struct VodView: View {
    @EnvironmentObject var store: PlaylistStore
    let play: (URL, String) -> Void
    @State private var categories: [XtreamCategory] = []
    @State private var items: [VodItem] = []
    @State private var selectedCategory: String?
    @State private var status = "Loading movies…"
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(categories) { c in
                        Text(c.category_name).foregroundStyle(.white).font(.system(size: 13))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                            .background(selectedCategory == c.category_id ? Color.orange.opacity(0.35) : Color.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .onTapGesture { Task { await loadItems(c.category_id) } }
                    }
                }
            }.frame(width: 200)
            ScrollView {
                if items.isEmpty { Text(status).foregroundStyle(.gray).padding(.top, 30) }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 10)], spacing: 12) {
                    ForEach(items) { item in
                        VStack(spacing: 5) {
                            if let icon = item.stream_icon, let url = URL(string: icon) {
                                AsyncImage(url: url) { img in img.resizable().scaledToFill() }
                                    placeholder: { Color.white.opacity(0.1) }
                                    .frame(width: 92, height: 132).clipped()
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            } else {
                                RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.1))
                                    .frame(width: 92, height: 132)
                                    .overlay(Image(systemName: "film").foregroundStyle(.gray))
                            }
                            Text(item.name).foregroundStyle(.white).font(.system(size: 12))
                                .lineLimit(2).multilineTextAlignment(.center)
                        }
                        .onTapGesture {
                            if let url = XtreamAPI.movieURL(server: store.xtreamServer,
                                user: store.xtreamUsername, pass: store.xtreamPassword, item: item) {
                                play(url, item.name)
                            }
                        }
                    }
                }.padding(.bottom, 12)
            }
        }
        .task { await loadCategories() }
    }
    func loadCategories() async {
        do {
            categories = try await XtreamAPI.vodCategories(server: store.xtreamServer,
                user: store.xtreamUsername, pass: store.xtreamPassword)
            if let first = categories.first { await loadItems(first.category_id) }
            else { status = "No movie categories. Check Xtream login in INFO." }
        } catch { status = "Could not load movies. Check Xtream login in INFO." }
    }
    func loadItems(_ category: String) async {
        selectedCategory = category; status = "Loading…"
        do {
            items = try await XtreamAPI.vodStreams(server: store.xtreamServer,
                user: store.xtreamUsername, pass: store.xtreamPassword, category: category)
            if items.isEmpty { status = "No movies in this category." }
        } catch { status = "Could not load movies." }
    }
}

struct SeriesView: View {
    @EnvironmentObject var store: PlaylistStore
    let play: (URL, String) -> Void
    @State private var categories: [XtreamCategory] = []
    @State private var items: [SeriesItem] = []
    @State private var episodes: [Episode] = []
    @State private var selectedCategory: String?
    @State private var status = "Loading series…"
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(categories) { c in
                        Text(c.category_name).foregroundStyle(.white).font(.system(size: 13))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                            .background(selectedCategory == c.category_id ? Color.orange.opacity(0.35) : Color.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .onTapGesture { Task { await loadItems(c.category_id) } }
                    }
                }
            }.frame(width: 200)
            ScrollView {
                if !episodes.isEmpty {
                    Button("‹ Back to series") { episodes = [] }
                        .foregroundStyle(.orange).padding(.vertical, 6)
                    LazyVStack(spacing: 6) {
                        ForEach(episodes) { ep in
                            HStack {
                                Image(systemName: "play.circle").foregroundStyle(.orange)
                                Text(ep.title).foregroundStyle(.white).lineLimit(1)
                                Spacer()
                            }
                            .padding(10).background(Color.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .onTapGesture {
                                if let url = XtreamAPI.episodeURL(server: store.xtreamServer,
                                    user: store.xtreamUsername, pass: store.xtreamPassword, episode: ep) {
                                    play(url, ep.title)
                                }
                            }
                        }
                    }
                } else {
                    if items.isEmpty { Text(status).foregroundStyle(.gray).padding(.top, 30) }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 10)], spacing: 12) {
                        ForEach(items) { item in
                            VStack(spacing: 5) {
                                if let cover = item.cover, let url = URL(string: cover) {
                                    AsyncImage(url: url) { img in img.resizable().scaledToFill() }
                                        placeholder: { Color.white.opacity(0.1) }
                                        .frame(width: 92, height: 132).clipped()
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                } else {
                                    RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.1))
                                        .frame(width: 92, height: 132)
                                        .overlay(Image(systemName: "rectangle.stack").foregroundStyle(.gray))
                                }
                                Text(item.name).foregroundStyle(.white).font(.system(size: 12))
                                    .lineLimit(2).multilineTextAlignment(.center)
                            }
                            .onTapGesture { Task { await loadEpisodes(item) } }
                        }
                    }.padding(.bottom, 12)
                }
            }
        }
        .task { await loadCategories() }
    }
    func loadCategories() async {
        do {
            categories = try await XtreamAPI.seriesCategories(server: store.xtreamServer,
                user: store.xtreamUsername, pass: store.xtreamPassword)
            if let first = categories.first { await loadItems(first.category_id) }
            else { status = "No series categories. Check Xtream login in INFO." }
        } catch { status = "Could not load series. Check Xtream login in INFO." }
    }
    func loadItems(_ category: String) async {
        selectedCategory = category; episodes = []; status = "Loading…"
        do {
            items = try await XtreamAPI.series(server: store.xtreamServer,
                user: store.xtreamUsername, pass: store.xtreamPassword, category: category)
            if items.isEmpty { status = "No series in this category." }
        } catch { status = "Could not load series." }
    }
    func loadEpisodes(_ item: SeriesItem) async {
        do {
            episodes = try await XtreamAPI.episodes(server: store.xtreamServer,
                user: store.xtreamUsername, pass: store.xtreamPassword, seriesId: item.series_id)
        } catch { status = "Could not load episodes." }
    }
}


struct PlayerControllerView: UIViewControllerRepresentable {
    let player: AVPlayer
    let inline: Bool
    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let vc = AVPlayerViewController()
        vc.player = player
        vc.showsPlaybackControls = !inline
        vc.allowsPictureInPicturePlayback = true
        vc.canStartPictureInPictureAutomaticallyFromInline = true
        vc.videoGravity = .resizeAspect
        return vc
    }
    func updateUIViewController(_ vc: AVPlayerViewController, context: Context) {
        if vc.player !== player { vc.player = player }
    }
}
