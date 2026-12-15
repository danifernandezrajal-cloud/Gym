import ImageIO
import SwiftUI

/// A photo in private storage.
struct PhotoRef: Hashable {
    enum Bucket: String { case avatars, checkIns = "check-ins", challengePhotos = "challenge-photos" }
    let bucket: Bucket
    let path: String
}

/// Shows a private photo once it arrives; until then, and if it can't be loaded, the placeholder.
struct RemotePhoto<Placeholder: View>: View {
    let ref: PhotoRef
    @ViewBuilder let placeholder: Placeholder
    @EnvironmentObject private var account: Account
    @State private var image: UIImage?
    @State private var shown: PhotoRef?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                placeholder
            }
        }
        .task(id: ref) {
            // Coming back to the screen keeps the photo instead of blinking.
            if shown == ref { return }
            image = nil
            guard let loaded = await account.photo(ref), !Task.isCancelled else { return }
            image = loaded
            shown = ref
        }
    }
}

extension UIImage {
    /// Decodes only the pixels needed: a chat full of whole photos would run out of memory.
    static func downsampled(_ data: Data, maxPixels: CGFloat) -> UIImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }

    /// JPEG with its longest side at most `maxPixels`. Redrawing also drops metadata such as location.
    func jpeg(maxPixels: CGFloat) -> Data? {
        let ratio = min(1, maxPixels / max(size.width * scale, size.height * scale))
        let target = CGSize(width: size.width * scale * ratio, height: size.height * scale * ratio)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: target, format: format)
            .jpegData(withCompressionQuality: 0.8) { _ in draw(in: CGRect(origin: .zero, size: target)) }
    }
}
