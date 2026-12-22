import Foundation

/// The link friends tap to join. With allin installed iOS opens the app; without it, the page at
/// the same address explains how to get it. The code goes after "#" so it never reaches the web server.
struct InviteLink: Identifiable, Hashable {
    /// Must match the associated domain in GymSwift.entitlements and the site that serves
    /// /.well-known/apple-app-site-association.
    static let host = "allingym.github.io"
    static let codeLength = 8

    let code: String
    var id: String { code }
    var url: URL { URL(string: "https://\(Self.host)/join/#\(code)")! }

    init?(code: String) {
        let clean = Self.clean(code)
        guard clean == code.uppercased(), clean.count == Self.codeLength else { return nil }
        self.code = clean
    }

    init?(url: URL) {
        guard url.scheme?.lowercased() == "https", url.host()?.lowercased() == Self.host,
              url.pathComponents == ["/", "join"], let code = url.fragment() else { return nil }
        self.init(code: code)
    }

    /// Capital letters and numbers only, as codes are written.
    static func clean(_ text: String) -> String {
        text.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
    }
}
