import Foundation
import NotchCommandCenterCore

/// A place to look lyrics up. Returns nil when it has no match for the song,
/// and throws when it could not be asked (offline, timeout, unexpected reply),
/// so a failed lookup is never remembered as "no lyrics".
protocol LyricsSource: Sendable {
    var id: LyricsSourceID { get }
    func lyrics(for query: LyricsQuery) async throws -> String?
}

enum LyricsSourceError: Error {
    case badStatus(Int)
    /// The service answered with an error code (rate limit, bot check):
    /// it could not be asked, which is not the same as "no such song".
    case refused(Int)
}

/// Only the song's name, artist and length leave the machine: no cookies,
/// no account, nothing about the device.
enum LyricsHTTP {
    static let timeout: TimeInterval = 6
    static let browserAgent = "Mozilla/5.0 (Macintosh)"

    static func data(
        for url: URL,
        method: String = "GET",
        body: Data? = nil,
        headers: [String: String] = [:],
        notFoundIsNil: Bool = false
    ) async throws -> Data? {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        request.httpMethod = method
        request.httpBody = body
        request.httpShouldHandleCookies = false
        for (field, value) in headers {
            request.setValue(value, forHTTPHeaderField: field)
        }

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 200
        if status == 404, notFoundIsNil { return nil }
        guard (200..<300).contains(status) else { throw LyricsSourceError.badStatus(status) }
        return data
    }

    static func url(_ base: String, _ items: [String: String]) -> URL? {
        var components = URLComponents(string: base)
        components?.queryItems = items.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        return components?.url
    }

    static func searchText(for query: LyricsQuery) -> String {
        [query.title, query.artist].filter { !$0.isEmpty }.joined(separator: " ")
    }
}

// MARK: NetEase

struct NetEaseLyricsSource: LyricsSource {
    let id = LyricsSourceID.netease

    private struct SearchResponse: Decodable {
        struct Result: Decodable { var songs: [Song]? }
        struct Song: Decodable {
            var id: Int
            var name: String
            var artists: [Artist]
            var duration: Double
        }
        struct Artist: Decodable { var name: String }
        var code: Int?
        var result: Result?
    }

    private struct LyricResponse: Decodable {
        struct Lrc: Decodable { var lyric: String? }
        var code: Int?
        var lrc: Lrc?
    }

    private static func check(_ code: Int?) throws {
        if let code, code != 200 { throw LyricsSourceError.refused(code) }
    }

    static func candidates(from data: Data) throws -> [LyricsCandidate] {
        let response = try JSONDecoder().decode(SearchResponse.self, from: data)
        try check(response.code)
        return (response.result?.songs ?? []).map {
            LyricsCandidate(id: String($0.id), title: $0.name, artists: $0.artists.map(\.name), duration: $0.duration / 1000)
        }
    }

    /// Nil when the song has no lyrics ("nolyric", "uncollected", pure
    /// music); throws when the reply is not a lyrics reply at all.
    static func lyricText(from data: Data) throws -> String? {
        let response = try JSONDecoder().decode(LyricResponse.self, from: data)
        try check(response.code)
        guard let text = response.lrc?.lyric, !text.isEmpty else { return nil }
        return text
    }

    func lyrics(for query: LyricsQuery) async throws -> String? {
        let headers = ["User-Agent": LyricsHTTP.browserAgent]
        guard let searchURL = LyricsHTTP.url("https://music.163.com/api/search/get", [
            "s": LyricsHTTP.searchText(for: query), "type": "1", "limit": "10",
        ]), let searchData = try await LyricsHTTP.data(for: searchURL, headers: headers) else { return nil }

        let candidates = try Self.candidates(from: searchData)
        guard let index = LyricsMatch.bestIndex(in: candidates, for: query),
              let lyricURL = LyricsHTTP.url("https://music.163.com/api/song/lyric", ["id": candidates[index].id, "lv": "1"]),
              let lyricData = try await LyricsHTTP.data(for: lyricURL, headers: headers)
        else { return nil }
        return try Self.lyricText(from: lyricData)
    }
}

// MARK: QQ Music

struct QQMusicLyricsSource: LyricsSource {
    let id = LyricsSourceID.qqMusic

    private struct SearchResponse: Decodable {
        struct Req: Decodable {
            var code: Int?
            var data: DataBody?
        }
        struct DataBody: Decodable { var body: Body? }
        struct Body: Decodable { var song: SongList? }
        struct SongList: Decodable { var list: [Song]? }
        struct Song: Decodable {
            var mid: String
            var name: String
            var singer: [Singer]
            var interval: Double
        }
        struct Singer: Decodable { var name: String }
        var code: Int?
        var req: Req?
    }

    private struct LyricResponse: Decodable {
        var code: Int?
        var lyric: String?
    }

    private static func check(_ code: Int?) throws {
        if let code, code != 0 { throw LyricsSourceError.refused(code) }
    }

    static func candidates(from data: Data) throws -> [LyricsCandidate] {
        let response = try JSONDecoder().decode(SearchResponse.self, from: data)
        try check(response.code)
        try check(response.req?.code)
        return (response.req?.data?.body?.song?.list ?? []).map {
            LyricsCandidate(id: $0.mid, title: $0.name, artists: $0.singer.map(\.name), duration: $0.interval)
        }
    }

    static func lyricText(from data: Data) throws -> String? {
        let response = try JSONDecoder().decode(LyricResponse.self, from: data)
        try check(response.code)
        guard let text = response.lyric, !text.isEmpty else { return nil }
        return decodeEntities(text)
    }

    /// QQ Music escapes apostrophes and the like as HTML entities.
    static func decodeEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        var result = text
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&nbsp;", with: " ")
        let numeric = try! NSRegularExpression(pattern: "&#(x?)([0-9A-Fa-f]+);")
        for match in numeric.matches(in: result, range: NSRange(result.startIndex..., in: result)).reversed() {
            guard
                let whole = Range(match.range, in: result),
                let hexMark = Range(match.range(at: 1), in: result),
                let digits = Range(match.range(at: 2), in: result),
                let value = UInt32(result[digits], radix: result[hexMark].isEmpty ? 10 : 16),
                let scalar = Unicode.Scalar(value)
            else { continue }
            result.replaceSubrange(whole, with: String(Character(scalar)))
        }
        // Last, so "&amp;#65;" stays as the text "&#65;".
        return result.replacingOccurrences(of: "&amp;", with: "&")
    }

    func lyrics(for query: LyricsQuery) async throws -> String? {
        let headers = [
            "User-Agent": LyricsHTTP.browserAgent,
            "Referer": "https://y.qq.com/",
            "Content-Type": "application/json",
        ]
        let body: [String: Any] = [
            "req": [
                "module": "music.search.SearchCgiService",
                "method": "DoSearchForQQMusicDesktop",
                "param": [
                    "query": LyricsHTTP.searchText(for: query),
                    "num_per_page": 10,
                    "page_num": 1,
                    "search_type": 0,
                ],
            ],
        ]
        guard
            let searchURL = URL(string: "https://u.y.qq.com/cgi-bin/musicu.fcg"),
            let searchData = try await LyricsHTTP.data(
                for: searchURL,
                method: "POST",
                body: try JSONSerialization.data(withJSONObject: body),
                headers: headers
            )
        else { return nil }

        let candidates = try Self.candidates(from: searchData)
        guard let index = LyricsMatch.bestIndex(in: candidates, for: query),
              let lyricURL = LyricsHTTP.url("https://c.y.qq.com/lyric/fcgi-bin/fcg_query_lyric_new.fcg", [
                  "songmid": candidates[index].id, "format": "json", "nobase64": "1", "g_tk": "5381",
              ]),
              let lyricData = try await LyricsHTTP.data(for: lyricURL, headers: headers)
        else { return nil }
        return try Self.lyricText(from: lyricData)
    }
}

// MARK: LRCLIB

struct LRCLIBLyricsSource: LyricsSource {
    let id = LyricsSourceID.lrclib

    private struct Response: Decodable {
        var instrumental: Bool?
        var syncedLyrics: String?
    }

    static func lyricText(from data: Data) throws -> String? {
        let response = try JSONDecoder().decode(Response.self, from: data)
        guard
            response.instrumental != true,
            let text = response.syncedLyrics,
            !text.isEmpty
        else { return nil }
        return text
    }

    func lyrics(for query: LyricsQuery) async throws -> String? {
        var items = ["track_name": query.title, "artist_name": query.artist]
        if query.duration > 0 {
            items["duration"] = String(Int(query.duration.rounded()))
        }
        guard
            !query.artist.isEmpty,
            let url = LyricsHTTP.url("https://lrclib.net/api/get", items),
            let data = try await LyricsHTTP.data(for: url, headers: ["User-Agent": "Eave"], notFoundIsNil: true)
        else { return nil }
        return try Self.lyricText(from: data)
    }
}
