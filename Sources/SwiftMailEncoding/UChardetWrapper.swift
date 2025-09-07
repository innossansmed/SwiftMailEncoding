import Foundation
import Cuchardet

/// Minimal Swift wrapper around uchardet C library
public struct UChardetWrapper: Sendable {
    public init() {}

    /// Detect charset from data using uchardet
    /// - Parameter data: Raw bytes to analyze
    /// - Returns: IANA charset name if detected, nil otherwise
    public func detectCharset(from data: Data) -> String? {
        guard !data.isEmpty else { return nil }
        
        // Create detector
        guard let detector = uchardet_new() else { return nil }
        defer { uchardet_delete(detector) }
        
        // Feed data
        let result = data.withUnsafeBytes { bytes in
            uchardet_handle_data(detector, bytes.bindMemory(to: CChar.self).baseAddress, bytes.count)
        }

        guard result == 0 else { return nil }
        
        // Finish detection
        uchardet_data_end(detector)
        
        // Get result
        guard let cCharset = uchardet_get_charset(detector) else { return nil }
        let charset = String(cString: cCharset)
        
        // Return nil for empty/unknown results
        return charset.isEmpty ? nil : charset
    }
}
