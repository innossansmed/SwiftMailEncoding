# SwiftMailEncoding

Production-grade email encoding utilities for Swift with official uchardet integration.

## Features

- **Content-Transfer-Encoding decoding** (Base64, Quoted-Printable, UUEncode) with streaming remainders
- **RFC 2047 MIME header encoded-word decoding** (B/Q)
- **Charset detection pipeline**: header → HTML meta → **uchardet** → fallbacks (iso-8859-1 → windows-1252 → utf-8)
- **Built-in uchardet**: Uses the official Mozilla charset detection library directly

## API

```swift
let api = SwiftMailEncodingAPI()

// Decode transfer encoding with streaming support
let (decoded, remaining) = api.decodeTransfer(bodyData,
                                              encodingHeader: headers["Content-Transfer-Encoding"],
                                              partial: true)

// Decode MIME encoded headers
let subject = api.decodeMIMEHeader(headers["Subject"] ?? "")

// Convert to text using charset detection
let text = api.decodeText(decoded, contentType: headers["Content-Type"], isHTML: true)
```

## Architecture

- **Pure Swift API** with embedded C library integration
- **No external dependencies** - uchardet is built-in
- **mailcore2-compatible** detection and fallback behavior
- Always render as UTF-8 in WebView with `<meta charset="utf-8">`

## Integration

Add to your Swift Package Manager dependencies:

```swift
dependencies: [
    .package(path: "../SwiftMailEncoding")
]
```

Perfect for use with SwiftMail/SwiftMailRenderer for robust email parsing.
