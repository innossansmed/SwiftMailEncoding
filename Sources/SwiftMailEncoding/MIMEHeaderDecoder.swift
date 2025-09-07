import Foundation

public struct MIMEHeaderDecoder: Sendable {
    public init() {}

    // RFC 2047 encoded-word: =?charset?B?...?= or =?charset?Q?...?=
    private static let pattern = "=\\?([^?]+)\\?([bBqQ])\\?([^?]*)\\?="

    public func decode(_ header: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: Self.pattern, options: []) else {
            return header
        }

        var result = header
        let matches = regex.matches(in: header, range: NSRange(header.startIndex..., in: header))

        for match in matches.reversed() {
            guard let full = Range(match.range, in: header),
                  let charsetRange = Range(match.range(at: 1), in: header),
                  let encRange = Range(match.range(at: 2), in: header),
                  let dataRange = Range(match.range(at: 3), in: header) else { continue }

            let charset = String(header[charsetRange])
            let enc = String(header[encRange]).uppercased()
            var encoded = String(header[dataRange])

            // Header QP rule: underscore represents space
            if enc == "Q" { encoded = encoded.replacingOccurrences(of: "_", with: " ") }

            let stringEncoding = CharsetMapper.encoding(from: charset)
            var decoded: String?

            if enc == "B" {
                if let data = Data(base64Encoded: encoded, options: .ignoreUnknownCharacters) {
                    decoded = String(data: data, encoding: stringEncoding) ?? String(data: data, encoding: .utf8)
                }
            } else { // Q
                if let data = decodeQuotedPrintableHeader(encoded) {
                    decoded = String(data: data, encoding: stringEncoding) ?? String(data: data, encoding: .utf8)
                }
            }

            if let decoded = decoded, !decoded.isEmpty {
                result.replaceSubrange(full, with: decoded)
            }
        }

        return result
    }

    private func decodeQuotedPrintableHeader(_ s: String) -> Data? {
        // Header QP doesn’t use soft line breaks normally; handle hex =XX
        var out = Data()
        let bytes = Array(s.utf8)
        var i = 0
        while i < bytes.count {
            let c = bytes[i]
            if c == UInt8(ascii: "=") {
                if i + 2 < bytes.count, let b = hexByte(bytes[i+1], bytes[i+2]) {
                    out.append(b)
                    i += 3
                } else {
                    out.append(c); i += 1
                }
            } else { out.append(c); i += 1 }
        }
        return out
    }

    private func hexByte(_ h1: UInt8, _ h2: UInt8) -> UInt8? {
        func val(_ h: UInt8) -> UInt8? {
            switch h {
            case UInt8(ascii: "0")...UInt8(ascii: "9"): return h - UInt8(ascii: "0")
            case UInt8(ascii: "A")...UInt8(ascii: "F"): return h - UInt8(ascii: "A") + 10
            case UInt8(ascii: "a")...UInt8(ascii: "f"): return h - UInt8(ascii: "a") + 10
            default: return nil
            }
        }
        guard let v1 = val(h1), let v2 = val(h2) else { return nil }
        return v1 * 16 + v2
    }
}
