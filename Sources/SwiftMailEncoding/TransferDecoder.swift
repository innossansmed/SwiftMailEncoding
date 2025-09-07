import Foundation

public enum ContentTransferEncoding: String, Sendable {
    case sevenBit = "7bit"
    case eightBit = "8bit"
    case binary = "binary"
    case base64 = "base64"
    case quotedPrintable = "quoted-printable"
    case uuencode = "x-uuencode"  // non-standard; treated like uuencode
    case other

    public init(rawHeaderValue: String?) {
        guard let v = rawHeaderValue?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        else {
            self = .other
            return
        }
        switch v {
        case "7bit": self = .sevenBit
        case "8bit": self = .eightBit
        case "binary": self = .binary
        case "base64": self = .base64
        case "quoted-printable": self = .quotedPrintable
        case "uuencode", "x-uuencode", "uue": self = .uuencode
        default: self = .other
        }
    }
}

public struct TransferDecoder: Sendable {
    public init() {}

    /// Decode content-transfer-encoded data.
    /// - Parameters:
    ///   - data: raw body bytes (as-is from MIME part)
    ///   - encoding: transfer encoding
    ///   - partial: if true, keep undecodable trailing remainder for streaming
    /// - Returns: tuple of decoded data and any remaining undecoded bytes
    public func decode(_ data: Data, encoding: ContentTransferEncoding, partial: Bool) -> (
        decoded: Data, remaining: Data?
    ) {
        switch encoding {
        case .base64:
            return decodeBase64(data, partial: partial)
        case .quotedPrintable:
            return (decodeQuotedPrintable(data), nil)
        case .uuencode:
            return (decodeUUEncode(data), nil)
        case .sevenBit, .eightBit, .binary, .other:
            return (data, nil)
        }
    }

    // MARK: - Base64

    private func decodeBase64(_ data: Data, partial: Bool) -> (Data, Data?) {
        guard !data.isEmpty else { return (Data(), nil) }

        // Normalize by stripping whitespace
        let cleaned = data.withUnsafeBytes { (ptr: UnsafeRawBufferPointer) -> String in
            let bytes = ptr.bindMemory(to: UInt8.self)
            var s = String(bytes: bytes, encoding: .ascii) ?? String(decoding: bytes, as: UTF8.self)
            s = s.replacingOccurrences(of: "\\s", with: "", options: .regularExpression)
            return s
        }

        // If partial, keep remainder (len % 4)
        let rem = cleaned.count % 4
        let (toDecode, remainder): (String, String?) =
            partial && rem != 0
            ? (String(cleaned.dropLast(rem)), String(cleaned.suffix(rem)))
            : (cleaned, nil)

        // Try direct decode; if fails, pad
        if let decoded = Data(base64Encoded: toDecode, options: [.ignoreUnknownCharacters]) {
            return (decoded, remainder.map { Data($0.utf8) })
        }

        // Pad to multiple of 4
        let paddedLen = ((toDecode.count + 3) / 4) * 4
        let padded = toDecode.padding(toLength: paddedLen, withPad: "=", startingAt: 0)
        let decoded = Data(base64Encoded: padded, options: [.ignoreUnknownCharacters]) ?? Data()
        return (decoded, remainder.map { Data($0.utf8) })
    }

    // MARK: - Quoted-Printable (body rules)

    private func decodeQuotedPrintable(_ data: Data) -> Data {
        guard !data.isEmpty else { return Data() }
        // Remove soft line breaks =CRLF or =LF
        var s = String(data: data, encoding: .ascii) ?? String(decoding: data, as: UTF8.self)
        s = s.replacingOccurrences(of: "=\r\n", with: "")
            .replacingOccurrences(of: "=\n", with: "")

        var out = Data()
        out.reserveCapacity(s.utf8.count)

        let scalars = Array(s.utf8)
        var i = 0
        while i < scalars.count {
            let c = scalars[i]
            if c == UInt8(ascii: "=") {
                if i + 2 < scalars.count {
                    let h1 = scalars[i + 1]
                    let h2 = scalars[i + 2]
                    if let b = hexByte(h1, h2) {
                        out.append(b)
                        i += 3
                        continue
                    }
                }
                // Invalid sequence: emit '=' and continue
                out.append(c)
                i += 1
            } else {
                out.append(c)
                i += 1
            }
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

    // MARK: - UUEncode (simple line-by-line)

    private func decodeUUEncode(_ data: Data) -> Data {
        guard let s = String(data: data, encoding: .ascii) ?? String(data: data, encoding: .utf8)
        else {
            return data
        }
        var out = Data()
        s.enumerateLines { line, _ in
            guard let first = line.first else { return }
            let count = Int((first.asciiValue ?? 0) & 0x7F) - 0x20
            guard count > 0 else { return }
            var idx = line.index(after: line.startIndex)
            var written = 0
            while written < count && idx < line.endIndex {
                var v = 0
                for _ in 0..<4 {
                    guard idx < line.endIndex else { break }
                    let c = line[idx].asciiValue ?? 0
                    v = (v << 6) | Int((c - 0x20) & 0x3F)
                    idx = line.index(after: idx)
                }
                let bytes: [UInt8] = [
                    UInt8((v >> 16) & 0xFF), UInt8((v >> 8) & 0xFF), UInt8(v & 0xFF),
                ]
                let toWrite = min(3, count - written)
                out.append(contentsOf: bytes.prefix(toWrite))
                written += toWrite
            }
        }
        return out
    }
}
