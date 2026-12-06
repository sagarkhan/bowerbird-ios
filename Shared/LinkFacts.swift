import Foundation

/// Facts about a link that both the app and the share extension need. Every
/// request goes to the site the link points to, never to a third party.
enum LinkFacts {
    struct Embed: Decodable, Sendable {
        var title: String
        var author: String
        var thumbnail: URL?
        enum CodingKeys: String, CodingKey { case title, author = "author_name", thumbnail = "thumbnail_url" }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            title = (try? c.decode(String.self, forKey: .title)) ?? ""
            author = (try? c.decode(String.self, forKey: .author)) ?? ""
            thumbnail = try? c.decode(URL.self, forKey: .thumbnail)
        }
    }

    /// What a page says about itself in its <meta> tags.
    struct Page: Sendable {
        var title = ""
        var description = ""
        var image: URL?
    }

    /// Everything the share window shows and the note drafter reads about a
    /// link, fetched once per link however many callers ask.
    struct Details: Sendable {
        var site = ""
        var page = Page()
        var embed: Embed?

        /// A video's real title, else the page's own.
        var title: String {
            if let embed, !embed.title.isEmpty { return embed.title }
            return page.title
        }
        var image: URL? { embed?.thumbnail ?? page.image }
    }

    private actor DetailsCache {
        private var tasks: [URL: Task<Details, Never>] = [:]
        func details(for url: URL) async -> Details {
            if let task = tasks[url] { return await task.value }
            let task = Task {
                async let embed = LinkFacts.oEmbed(for: url)
                async let page = LinkFacts.page(for: url)
                return Details(site: LinkFacts.siteName(for: url), page: await page, embed: await embed)
            }
            tasks[url] = task
            return await task.value
        }
    }
    private static let cache = DetailsCache()

    static func details(for url: URL) async -> Details { await cache.details(for: url) }

    /// Friendly names for the places people save from most.
    static func siteName(for url: URL) -> String {
        guard var host = url.host()?.lowercased() else { return "" }
        for prefix in ["www.", "m.", "mobile."] where host.hasPrefix(prefix) {
            host.removeFirst(prefix.count)
        }
        let known: [String: String] = [
            "youtube.com": "YouTube", "youtu.be": "YouTube", "instagram.com": "Instagram",
            "facebook.com": "Facebook", "fb.watch": "Facebook", "tiktok.com": "TikTok",
            "x.com": "X", "twitter.com": "X", "threads.net": "Threads", "reddit.com": "Reddit",
            "linkedin.com": "LinkedIn", "pinterest.com": "Pinterest", "apple.com": "Apple",
            "maps.apple.com": "Apple Maps", "maps.google.com": "Google Maps", "amazon.com": "Amazon",
            "github.com": "GitHub", "medium.com": "Medium", "substack.com": "Substack",
            "vimeo.com": "Vimeo",
        ]
        if let name = known[host] { return name }
        if let match = known.first(where: { host.hasSuffix("." + $0.key) }) { return match.value }
        return host
    }

    /// The video's real title and channel. LinkPresentation gives the channel
    /// name as a YouTube video's title.
    static func oEmbed(for url: URL) async -> Embed? {
        let endpoints = ["YouTube": "https://www.youtube.com/oembed", "Vimeo": "https://vimeo.com/api/oembed.json",
                         "TikTok": "https://www.tiktok.com/oembed"]
        guard let endpoint = endpoints[siteName(for: url)], var components = URLComponents(string: endpoint) else { return nil }
        components.queryItems = [URLQueryItem(name: "url", value: url.absoluteString), URLQueryItem(name: "format", value: "json")]
        guard let request = components.url,
              let (data, response) = try? await URLSession.shared.data(from: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? JSONDecoder().decode(Embed.self, from: data)
    }

    /// The page's own title, description and preview image from its <meta> tags.
    static func page(for url: URL) async -> Page {
        var request = URLRequest(url: url, timeoutInterval: 8)
        request.setValue("text/html", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return Page() }
        let html = String(decoding: data.prefix(400_000), as: UTF8.self)
        func meta(_ names: [String]) -> String {
            for name in names {
                let attribute = #"(?:name|property)=["']\#(name)["']"#
                let value = #"content=["'][^"']*["']"#
                for pattern in [#"<meta[^>]+\#(attribute)[^>]*\#(value)"#, #"<meta[^>]+\#(value)[^>]*\#(attribute)"#] {
                    guard let match = html.range(of: pattern, options: [.regularExpression, .caseInsensitive]) else { continue }
                    let tag = String(html[match])
                    if let content = tag.range(of: #"content=["']([^"']*)"#, options: .regularExpression) {
                        return decode(String(tag[content].dropFirst(9)))
                    }
                }
            }
            return ""
        }
        var page = Page(title: meta(["og:title", "twitter:title"]),
                        description: meta(["og:description", "description", "twitter:description"]))
        if page.title.isEmpty, let range = html.range(of: #"<title[^>]*>([^<]*)</title>"#, options: [.regularExpression, .caseInsensitive]) {
            page.title = decode(String(html[range]).replacingOccurrences(of: #"</?title[^>]*>"#, with: "", options: .regularExpression))
        }
        let image = meta(["og:image:secure_url", "og:image", "twitter:image", "twitter:image:src"])
        if !image.isEmpty, let resolved = URL(string: image, relativeTo: response.url ?? url)?.absoluteURL,
           resolved.scheme?.hasPrefix("http") == true {
            page.image = resolved
        }
        return page
    }

    private static func decode(_ text: String) -> String {
        var s = text
        // Numeric entities (&#064; &#x2022;) first, then the named ones.
        while let range = s.range(of: #"&#[xX]?[0-9a-fA-F]+;"#, options: .regularExpression) {
            let body = s[range].dropFirst(2).dropLast()
            let value = body.first == "x" || body.first == "X" ? UInt32(body.dropFirst(), radix: 16) : UInt32(body)
            s.replaceSubrange(range, with: value.flatMap(Unicode.Scalar.init).map { String(Character($0)) } ?? "")
        }
        for (entity, char) in [("&quot;", "\""), ("&apos;", "'"), ("&lt;", "<"), ("&gt;", ">"), ("&nbsp;", " "), ("&amp;", "&")] {
            s = s.replacingOccurrences(of: entity, with: char)
        }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
