import Foundation
import Security

enum DictationHandoff {
    private struct Result: Codable {
        let request: UUID
        let text: String
        let expires: Date
    }

    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrAccessGroup as String: "B3XP47R33Y.com.sinafasih.numberrow.dictation",
        kSecAttrService as String: "com.sinafasih.numberrow.dictation",
        kSecAttrAccount as String: "pending-result"
    ]

    static func write(_ text: String, request: UUID) throws {
        let data = try JSONEncoder().encode(Result(request: request, text: text, expires: Date().addingTimeInterval(120)))
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        var status = SecItemAdd(item as CFDictionary, nil)
        if status == errSecDuplicateItem {
            status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        }
        guard status == errSecSuccess else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status), userInfo: [
                NSLocalizedDescriptionKey: "The transcription is ready, but KeySatr could not hand it to the keyboard (\(status))."
            ])
        }
    }

    static func text(for request: UUID) -> String? {
        var lookup = query
        lookup[kSecReturnData as String] = true
        lookup[kSecMatchLimit as String] = kSecMatchLimitOne
        var value: CFTypeRef?
        guard SecItemCopyMatching(lookup as CFDictionary, &value) == errSecSuccess,
              let data = value as? Data,
              let result = try? JSONDecoder().decode(Result.self, from: data) else { return nil }
        guard result.expires > Date() else {
            clear()
            return nil
        }
        return result.request == request ? result.text : nil
    }

    static func clear() {
        SecItemDelete(query as CFDictionary)
    }
}
