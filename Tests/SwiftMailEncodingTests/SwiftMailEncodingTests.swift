import XCTest

@testable import SwiftMailEncoding

final class SwiftMailEncodingTests: XCTestCase {

    // MARK: - Charset Detection Tests (Following mailcore2 pattern)

    func testCharsetDetection_MatchingMailcore2Pattern() {
        let api = SwiftMailEncodingAPI()

        // Test files copied from mailcore2/unittest/data/charset-detection/input/
        let charsetTestCases = [
            ("utf-8", "utf-8"),
            ("big5", "big5"),
            ("shift_jis", "shift_jis"),
            ("gb18030", "gb18030"),
        ]

        for (filename, _) in charsetTestCases {
            guard
                let url = Bundle.module.url(
                    forResource: filename, withExtension: "txt", subdirectory: "TestData"),
                let data = try? Data(contentsOf: url)
            else {
                XCTFail("Could not load test file: \(filename).txt")
                continue
            }

            // Use our detector like mailcore2's charsetWithFilteredHTML(false)
            let detectedText = api.decodeText(data, contentType: nil, isHTML: false)

            // Verify we got valid text (not empty, not just replacement chars)
            XCTAssertFalse(detectedText.isEmpty, "Failed to detect charset for \(filename)")
            XCTAssertFalse(
                detectedText.contains("�") || detectedText.allSatisfy { $0.isASCII },
                "Charset detection failed for \(filename) - got replacement chars or ASCII-only")
        }
    }

    // MARK: - MIME Header Decoding Tests

    func testMIMEHeaderDecoding_UTF8_Base64() {
        let api = SwiftMailEncodingAPI()

        // =?UTF-8?B?8J+YgCBIZWxsbyE=?= -> "😀 Hello!"
        let header = "=?UTF-8?B?8J+YgCBIZWxsbyE=?="
        let decoded = api.decodeMIMEHeader(header)
        XCTAssertTrue(decoded.contains("Hello"), "Should decode to contain 'Hello'")
        XCTAssertTrue(decoded.contains("😀"), "Should decode emoji correctly")
    }

    func testMIMEHeaderDecoding_KOI8R_Base64() {
        let api = SwiftMailEncodingAPI()

        // KOI8-R encoded header from mailcore2 test data
        let header = "=?koi8-r?B?1dPM1cfJINDF0sXXz8TBINcg9NXSw8nJ?="
        let decoded = api.decodeMIMEHeader(header)
        XCTAssertFalse(decoded.isEmpty, "Should decode KOI8-R header")
        XCTAssertFalse(decoded.contains("=?"), "Should not contain encoded markers")
    }

    func testMIMEHeaderDecoding_QuotedPrintable() {
        let api = SwiftMailEncodingAPI()

        // =?ISO-8859-1?Q?Fran=E7ois?= -> "François"
        let header = "=?ISO-8859-1?Q?Fran=E7ois?="
        let decoded = api.decodeMIMEHeader(header)
        XCTAssertEqual(decoded, "François", "Should decode ISO-8859-1 Q-encoding correctly")
    }

    func testMIMEHeaderDecoding_MultipleEncodedWords() {
        let api = SwiftMailEncodingAPI()

        // Multiple encoded words in one header
        let header = "=?UTF-8?B?SGVsbG8=?= =?UTF-8?B?V29ybGQ=?="
        let decoded = api.decodeMIMEHeader(header)
        XCTAssertEqual(decoded, "Hello World", "Should decode multiple encoded words")
    }

    // MARK: - Transfer Encoding Tests

    func testQuotedPrintableDecoding() {
        let api = SwiftMailEncodingAPI()

        // Basic QP test
        let qp = "=48=65=6C=6C=6F=2C=20=57=6F=72=6C=64=21"  // Hello, World!
        let (decoded, _) = api.decodeTransfer(Data(qp.utf8), encodingHeader: "quoted-printable")
        XCTAssertEqual(String(data: decoded, encoding: .utf8), "Hello, World!")
    }

    func testQuotedPrintableDecoding_SoftLineBreaks() {
        let api = SwiftMailEncodingAPI()

        // QP with soft line breaks (=CRLF)
        let qp = "This is a long line that gets broken with a=\r\nsoft line break."
        let (decoded, _) = api.decodeTransfer(Data(qp.utf8), encodingHeader: "quoted-printable")
        XCTAssertEqual(
            String(data: decoded, encoding: .utf8),
            "This is a long line that gets broken with asoft line break.")
    }

    func testBase64StreamingWithRemainder() {
        let api = SwiftMailEncodingAPI()

        // Test streaming base64 decoding like mailcore2
        let fullBase64 = "SGVsbG8gV29ybGQh"  // Hello World!
        let part1 = String(fullBase64.prefix(5))  // "SGVsb"
        let part2 = String(fullBase64.dropFirst(5))  // "G8gV29ybGQh"

        // Decode first part with partial=true
        let (decoded1, remainder) = api.decodeTransfer(
            Data(part1.utf8), encodingHeader: "base64", partial: true)

        // Combine remainder with second part
        var combinedData = Data()
        if let rem = remainder {
            combinedData.append(rem)
        }
        combinedData.append(Data(part2.utf8))

        // Decode combined data
        let (decoded2, _) = api.decodeTransfer(
            combinedData, encodingHeader: "base64", partial: false)

        // Combine all decoded data
        var finalResult = Data()
        finalResult.append(decoded1)
        finalResult.append(decoded2)

        XCTAssertEqual(String(data: finalResult, encoding: .utf8), "Hello World!")
    }

    func testUUEncodeDecoding() {
        let api = SwiftMailEncodingAPI()

        // Simple UUEncode test
        let uuencoded = "%2&5L;&\\@9VEN9R!R97-T('1E<W0`"
        let (decoded, _) = api.decodeTransfer(Data(uuencoded.utf8), encodingHeader: "x-uuencode")
        let result = String(data: decoded, encoding: .utf8) ?? ""
        XCTAssertFalse(result.isEmpty, "UUEncode should decode something")
    }

    // MARK: - Charset Mapping Tests

    func testCharsetMapping_WindowsCP1252() {
        let api = SwiftMailEncodingAPI()

        // Windows-1252 smart quotes and special chars
        let bytes: [UInt8] = [0x93, 0x48, 0x65, 0x6C, 0x6C, 0x6F, 0x94]  // "Hello" with smart quotes
        let text = api.decodeText(
            Data(bytes), contentType: "text/plain; charset=windows-1252", isHTML: false)
        XCTAssertTrue(text.contains("Hello"), "Should decode Windows-1252 correctly")
    }

    func testCharsetMapping_Big5_HKSCS() {
        let api = SwiftMailEncodingAPI()

        // Test Big5 -> HKSCS variant mapping (mailcore2 special case)
        guard
            let testData = Bundle.module.url(
                forResource: "big5", withExtension: "txt", subdirectory: "TestData"),
            let data = try? Data(contentsOf: testData)
        else {
            XCTFail("Could not load big5.txt test file")
            return
        }

        let text = api.decodeText(data, contentType: "text/plain; charset=big5", isHTML: false)
        XCTAssertFalse(text.isEmpty, "Should decode Big5 text")
        XCTAssertFalse(
            text.allSatisfy { $0.isASCII }, "Should contain non-ASCII Chinese characters")
    }

    func testCharsetMapping_GB18030() {
        let api = SwiftMailEncodingAPI()

        // Test GB2312/GBK -> GB18030 mapping (mailcore2 special case)
        guard
            let testData = Bundle.module.url(
                forResource: "gb18030", withExtension: "txt", subdirectory: "TestData"),
            let data = try? Data(contentsOf: testData)
        else {
            XCTFail("Could not load gb18030.txt test file")
            return
        }

        let text = api.decodeText(data, contentType: "text/plain; charset=gb2312", isHTML: false)
        XCTAssertFalse(text.isEmpty, "Should decode GB2312 text using GB18030")
    }

    // MARK: - HTML Meta Charset Tests

    func testHTMLMetaCharsetDetection() {
        let api = SwiftMailEncodingAPI()

        // HTML with meta charset
        let html = """
            <html>
            <head>
                <meta charset="UTF-8">
                <title>Test</title>
            </head>
            <body>Hello 世界</body>
            </html>
            """.data(using: .utf8)!

        let text = api.decodeText(html, contentType: nil, isHTML: true)
        XCTAssertTrue(text.contains("Hello"), "Should decode HTML correctly")
        XCTAssertTrue(text.contains("世界"), "Should preserve Unicode characters")
    }

    func testHTMLMetaCharsetDetection_HttpEquiv() {
        let api = SwiftMailEncodingAPI()

        // HTML with http-equiv meta tag
        let html = """
            <html>
            <head>
                <meta http-equiv="content-type" content="text/html; charset=ISO-8859-1">
            </head>
            <body>Caf&eacute;</body>
            </html>
            """.data(using: .isoLatin1)!

        let text = api.decodeText(html, contentType: nil, isHTML: true)
        XCTAssertTrue(text.contains("Caf"), "Should decode ISO-8859-1 HTML")
    }

    // MARK: - Fallback Chain Tests

    func testCharsetDetectionFallbackChain() {
        let api = SwiftMailEncodingAPI()

        // Test fallback chain: header -> meta -> uchardet -> iso-8859-1 -> windows-1252 -> utf-8
        let unknownBytes: [UInt8] = [0xFF, 0xFE, 0x00, 0x00]  // Invalid for most charsets
        let result = api.decodeText(Data(unknownBytes), contentType: nil, isHTML: false)

        // Should not crash and should return some result (even if empty)
        XCTAssertNotNil(result, "Fallback chain should always return a result")
    }

    func testCharsetDetection_NoCharsetSpecified() {
        let api = SwiftMailEncodingAPI()

        // Pure ASCII should be detected and decoded correctly
        let ascii = "Hello World! This is plain ASCII text."
        let text = api.decodeText(Data(ascii.utf8), contentType: nil, isHTML: false)
        XCTAssertEqual(text, ascii, "ASCII text should decode correctly without charset hint")
    }

    // MARK: - Real-world Email Scenarios

    func testRealWorldEmailScenario() {
        let api = SwiftMailEncodingAPI()

        // Simulate real email with encoded subject and body
        let subjectHeader = "=?UTF-8?B?UmU6IENvZGluZyBDaGFsbGVuZ2Ug8J+agA==?="  // "Re: Coding Challenge 🚀"
        let body = "This is a test email with UTF-8 content: こんにちは 世界! 🌟"

        let decodedSubject = api.decodeMIMEHeader(subjectHeader)
        let decodedBody = api.decodeText(
            Data(body.utf8), contentType: "text/plain; charset=UTF-8", isHTML: false)

        XCTAssertTrue(
            decodedSubject.contains("Re: Coding Challenge"), "Subject should decode correctly")
        XCTAssertTrue(decodedSubject.contains("🚀"), "Subject should contain rocket emoji")
        XCTAssertEqual(decodedBody, body, "Body should decode correctly")
    }
}

// Bundle.module is auto-generated by Swift Package Manager
