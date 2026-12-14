import SwiftUI

/// A photo in private storage.
struct PhotoRef: Hashable {
    enum Bucket: String { case avatars, checkIns = "check-ins" }
    let bucket: Bucket
    let path: String
}

/// Shows a private photo once it arrives; until then, and if it can't be loaded, the placeholder.
struct RemotePhoto<Placeholder: View>: View {
    let ref: PhotoRef
    @ViewBuilder let placeholder: Placeholder
    @EnvironmentObject private var account: Account
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                placeholder
            }
        }
        .task(id: ref) {
            image = nil
            image = await account.photo(ref)
        }
    }
}

extension UIImage {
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
