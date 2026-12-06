import LinkPresentation
import UIKit

/// Fetches a link's title and preview image, the way Messages does.
@MainActor
enum LinkInspector {
    struct Result {
        var title: String = ""
        var siteName: String = ""
        /// Channel or account that posted it, when the site says.
        var author: String = ""
        var thumbnail: Data?
    }

    static func inspect(_ url: URL) async -> Result {
        var result = Result(siteName: siteName(for: url))
        let provider = LPMetadataProvider()
        provider.timeout = 12
        async let embed = LinkFacts.oEmbed(for: url)
        if let metadata = try? await provider.startFetchingMetadata(for: url) {
            result.title = metadata.title ?? ""
            if let imageProvider = metadata.imageProvider ?? metadata.iconProvider {
                result.thumbnail = await loadImage(imageProvider)
            }
        }
        // LinkPresentation gives the channel name as a YouTube video's title;
        // the site's own oEmbed answer has the real title.
        if let embed = await embed {
            if !embed.title.isEmpty { result.title = embed.title }
            result.author = embed.author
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

    static func siteName(for url: URL) -> String { LinkFacts.siteName(for: url) }
}
