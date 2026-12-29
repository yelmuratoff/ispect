import Flutter
import Foundation

struct BodyCopy {
    private let limit: Int
    private var keeping: Bool
    private var data = Data()
    private(set) var length = 0
    private(set) var overflowed = false

    init(type: String?, limit: Int) {
        self.limit = limit
        keeping = limit > 0 && BodyCopy.isReadable(type)
    }

    var bytes: FlutterStandardTypedData? {
        keeping ? FlutterStandardTypedData(bytes: data) : nil
    }

    mutating func add(_ chunk: Data) {
        length += chunk.count
        guard keeping else { return }
        if length > limit {
            overflowed = true
            keeping = false
            data = Data()
        } else {
            data.append(chunk)
        }
    }

    private static func isReadable(_ contentType: String?) -> Bool {
        guard let mime = contentType?.split(separator: ";").first else { return false }
        let parts = mime.trimmingCharacters(in: .whitespaces).lowercased()
            .split(separator: "/")
        guard parts.count == 2 else { return false }
        let type = parts[0]
        let subtype = parts[1]
        return type == "text"
            || subtype == "json" || subtype.hasSuffix("+json")
            || subtype == "xml" || subtype.hasSuffix("+xml")
            || (type == "application" && subtype == "x-www-form-urlencoded")
    }
}
