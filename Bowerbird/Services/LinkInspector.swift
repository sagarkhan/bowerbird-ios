import LinkPresentation
import UIKit

/// Fetches a link's title and preview image, the way Messages does.
@MainActor
enum LinkInspector {
    struct Result {
        var title: String = ""
        var siteName: String = ""
        var thumbnail: Data?
    }

    static func inspect(_ url: URL) async -> Result {
        var result = Result(siteName: siteName(for: url))
        let provider = LPMetadataProvider()
        provider.timeout = 12
        guard let metadata = try? await provider.startFetchingMetadata(for: url) else { return result }
        result.title = metadata.title ?? ""
        if let imageProvider = metadata.imageProvider ?? metadata.iconProvider {
            result.thumbnail = await loadImage(imageProvider)
        }
        return result
    }

    private static func loadImage(_ provider: NSItemProvider) async -> Data? {
        await withCheckedContinuation { continuation in
            provider.loadObject(ofClass: UIImage.self) { object, _ in
                let data = (object as? UIImage)?.jpegData(compressionQuality: 0.8)
                continuation.resume(returning: data.flatMap { TextReader.thumbnail(fromImage: $0) })
            }
        }
    }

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
        ]
        if let name = known[host] { return name }
        if let match = known.first(where: { host.hasSuffix("." + $0.key) }) { return match.value }
        return host
    }
}
