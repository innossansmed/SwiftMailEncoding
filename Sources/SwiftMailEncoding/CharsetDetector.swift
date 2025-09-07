import Foundation

public enum CharsetDetectorError: Error, Sendable {
    case empty
}

public struct CharsetDetector: Sendable {
    public init() {}

    /// Decode text data to Swift String using header/meta hints, detection and fallbacks.
    /// - Parameters:
    ///   - data: raw bytes
    ///   - contentType: optional Content-Type header value
    ///   - isHTML: set true if body is HTML to enable meta charset parsing
    public func decodeText(_ data: Data, contentType: String?, isHTML: Bool) -> String {
        if data.isEmpty { return "" }

        // 1) charset from header
        if let charset = extractCharset(fromContentType: contentType) {
            if let s = String(data: data, encoding: CharsetMapper.encoding(from: charset)) {
                return s
            }
        }

        // 2) charset from HTML meta
        if isHTML {
            let html = String(data: data, encoding: .ascii) ?? String(decoding: data, as: UTF8.self)
            if let metaCharset = extractCharsetFromHTML(html) {
                if let s = String(data: data, encoding: CharsetMapper.encoding(from: metaCharset)) {
                    return s
                }
            }
        }

        // 3) Detection using uchardet C library
        if let detected = detectCharsetUsingUCHARDET(data, isHTML: isHTML) {
            if let s = String(data: data, encoding: CharsetMapper.encoding(from: detected)) {
                return s
            }
        }

        // 4) Fallback chain (mailcore2-compatible)
        if let s = String(data: data, encoding: .isoLatin1) { return s }
        if let s = String(data: data, encoding: .windowsCP1252) { return s }
        if let s = String(data: data, encoding: .utf8) { return s }
        return ""
    }

    private func extractCharset(fromContentType contentType: String?) -> String? {
        guard let contentType = contentType?.lowercased() else { return nil }
        for token in contentType.components(separatedBy: ";") {
            let t = token.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("charset=") {
                var v = String(t.dropFirst(8))
                if v.hasPrefix("\"") && v.hasSuffix("\"") { v = String(v.dropFirst().dropLast()) }
                return v
            }
        }
        return nil
    }

    private func extractCharsetFromHTML(_ html: String) -> String? {
        // Try <meta charset="utf-8">
        if let r = try? NSRegularExpression(
            pattern: "<meta[^>]*charset=\\s*\\\"?([a-zA-Z0-9_\\-]+)", options: [.caseInsensitive])
        {
            if let m = r.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
                let range = Range(m.range(at: 1), in: html)
            {
                return String(html[range])
            }
        }
        // Try http-equiv variant
        if let r = try? NSRegularExpression(
            pattern:
                "<meta[^>]*http-equiv=\\\"content-type\\\"[^>]*content=\\\"[^>]*charset=([a-zA-Z0-9_\\-]+)",
            options: [.caseInsensitive])
        {
            if let m = r.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
                let range = Range(m.range(at: 1), in: html)
            {
                return String(html[range])
            }
        }
        return nil
    }

    private func detectCharsetUsingUCHARDET(_ data: Data, isHTML: Bool) -> String? {
        // Optionally limit sample size for large documents
        let sample = data.count > 1_000_000 ? data.prefix(1_000_000) : data
        let detector = UChardetWrapper()
        return detector.detectCharset(from: sample)
    }
}

public enum CharsetMapper {
    /// Map IANA charset name to Foundation String.Encoding, with special cases like mailcore2
    public static func encoding(from iana: String) -> String.Encoding {
        let name = iana.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        // Special cases mirroring mailcore2
        if name == "mutf-7" {  // IMAP modified UTF-7
            return .utf7  // best-effort; consider a dedicated decoder if needed
        }
        if name == "big5" {  // Prefer HKSCS variant
            return String.Encoding(
                rawValue: CFStringConvertEncodingToNSStringEncoding(
                    CFStringEncoding(CFStringEncodings.big5_HKSCS_1999.rawValue)))
        }
        if name == "gbk" || name == "gb_2312_80" || name == "gb2312" {
            return String.Encoding(
                rawValue: CFStringConvertEncodingToNSStringEncoding(
                    CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))
        }
        if name == "gb18030" {
            return String.Encoding(
                rawValue: CFStringConvertEncodingToNSStringEncoding(
                    CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))
        }
        if name == "iso-2022-jp" || name == "iso-2022-jp-2" {
            return .iso2022JP
        }

        // Generic mapping via CF
        let cf = CFStringConvertIANACharSetNameToEncoding(name as CFString)
        if cf != kCFStringEncodingInvalidId {
            let ns = CFStringConvertEncodingToNSStringEncoding(cf)
            return String.Encoding(rawValue: ns)
        }

        switch name {
        case "utf-8": return .utf8
        case "us-ascii", "ascii": return .ascii
        case "windows-1252", "cp1252":
            return .windowsCP1252
        case "iso-8859-1": return .isoLatin1
        default: return .utf8
        }
    }
}

// Minimal UTF-7 support flag; for real IMAP mUTF-7, bring a decoder
extension String.Encoding {
    static let utf7 = String.Encoding(rawValue: 0x0005_0000)  // kCFStringEncodingUTF7
}
