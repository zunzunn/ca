import AppKit
import Security

enum Credentials {
    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "local.computerassistant.prototype",
        kSecAttrAccount as String: "NVIDIA_API_KEY"
    ]
    static func read() -> String? {
        var result: CFTypeRef?
        var lookup = query
        lookup[kSecReturnData as String] = true
        if SecItemCopyMatching(lookup as CFDictionary, &result) == errSecSuccess,
           let data = result as? Data { return String(data: data, encoding: .utf8) }
        return ProcessInfo.processInfo.environment["NVIDIA_API_KEY"]
    }
    static func save(_ key: String?) -> Bool {
        guard let key else {
            let result = SecItemDelete(query as CFDictionary)
            return result == errSecSuccess || result == errSecItemNotFound
        }
        let fields = [kSecValueData as String: Data(key.utf8)]
        let result = SecItemUpdate(query as CFDictionary, fields as CFDictionary)
        if result == errSecItemNotFound {
            return SecItemAdd(query.merging(fields){_, new in new} as CFDictionary, nil) == errSecSuccess
        }
        return result == errSecSuccess
    }
}

enum NIM {
    static let model = "nvidia/nemotron-3.5-super-vl-120b-a12b"
    static let session = URLSession(configuration: .ephemeral)
    static func request(key: String, model: String, prompt: String, context: String, image: Data) throws -> URLRequest {
        var request = URLRequest(url: URL(string: "https://integrate.api.nvidia.com/v1/chat/completions")!, timeoutInterval: 45)
        request.httpMethod = "POST"
        request.setValue("Bearer " + key, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // Keep the full PNG locally for the stale-frame check. Compress only the upload.
        let jpeg = NSBitmapImageRep(data: image)?.representation(using: .jpeg, properties: [.compressionFactor: 0.78])
        let uri = "data:image/" + (jpeg == nil ? "png" : "jpeg") + ";base64," + (jpeg ?? image).base64EncodedString()
        let content: [[String: Any]] = [["type":"text","text":context], ["type":"image_url","image_url":["url":uri]]]
        let messages: [[String: Any]] = [["role":"system","content":prompt],["role":"user","content":content]]
        var payload: [String: Any] = ["model":model,"messages":messages,"temperature":0.1,"max_tokens":768,"stream":false]
        if model == Self.model { payload["chat_template_kwargs"] = ["enable_thinking":false] }
        request.httpBody = try JSONSerialization.data(withJSONObject:payload)
        return request
    }
    struct Reply: Decodable {
        struct Choice: Decodable {
            struct Message: Decodable { let content: String }
            let message: Message
        }
        let choices: [Choice]
    }
    static func parse(_ data: Data) throws -> Proposal {
        let reply = try JSONDecoder().decode(Reply.self, from:data)
        var raw = reply.choices.first?.message.content.trimmingCharacters(in:.whitespacesAndNewlines) ?? ""
        if raw.hasPrefix("```"), raw.hasSuffix("```"), let newline = raw.firstIndex(of:"\n") {
            raw = String(raw[newline...].dropLast(3))
        }
        return try JSONDecoder().decode(Proposal.self, from:Data(raw.utf8))
    }
    static func failure(_ code: Int) -> String {
        switch code {
        case 401,403: return "NVIDIA denied access. Check the key and model access."
        case 429: return "NVIDIA rate limit reached. Try again later."
        case 413: return "The screenshot is too large. Reduce display resolution."
        default: return "NVIDIA request failed (HTTP \(code)). Check the vision model and service availability."
        }
    }
}
