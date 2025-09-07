import Foundation

public struct SwiftMailEncodingAPI: Sendable {
    private let transfer = TransferDecoder()
    private let header = MIMEHeaderDecoder()
    private let charset = CharsetDetector()

    public init() {}

    public func decodeTransfer(_ data: Data, encodingHeader: String?, partial: Bool = false) -> (
        decoded: Data, remaining: Data?
    ) {
        let enc = ContentTransferEncoding(rawHeaderValue: encodingHeader)
        return transfer.decode(data, encoding: enc, partial: partial)
    }

    public func decodeMIMEHeader(_ value: String) -> String {
        header.decode(value)
    }

    public func decodeText(_ data: Data, contentType: String?, isHTML: Bool) -> String {
        charset.decodeText(data, contentType: contentType, isHTML: isHTML)
    }
}
