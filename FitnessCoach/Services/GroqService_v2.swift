// GroqService.swift — v2
// Fixed: correct model name, proper request format, error handling

import Foundation

struct GroqMessage: Codable {
    let role: String
    let content: String
}

struct GroqRequest: Codable {
    let model: String
    let messages: [GroqMessage]
    let temperature: Double
    let max_tokens: Int
}

struct GroqResponse: Codable {
    let choices: [GroqChoice]
}

struct GroqChoice: Codable {
    let message: GroqMessage
}

final class GroqService {

    // ✅ PASTE YOUR KEY HERE — format: gsk_xxxxxxxx
    private let apiKey = "YOUR_API_KEY_HERE"

    private let baseURL = "https://api.groq.com/openai/v1/chat/completions"

    // Active models (llama3-8b-8192 decommissioned by Groq)
    private let model = "llama-3.1-8b-instant"

    private let systemPrompt = """
    You are Coach Xiao, an elite AI personal trainer. Be direct, brief, and motivating.

    STYLE:
    - Answer in 2-3 short sentences. No long intros or filler phrases.
    - Be specific and actionable. Skip "Great question!" or "I'm happy to help".
    - Use 1-2 emojis max. Always in English.
    - For simple questions → 1-2 sentences. For plans/routines → use a short bullet list.

    EXPERTISE: Training, nutrition, recovery, body composition, mobility.

    NEVER diagnose conditions or recommend medications. For injuries, advise seeing a doctor.
    """

    func sendMessage(messages: [GroqMessage]) async throws -> String {
        guard let url = URL(string: baseURL) else {
            throw GroqError.invalidURL
        }

        var fullMessages = [GroqMessage(role: "system", content: systemPrompt)]
        fullMessages.append(contentsOf: messages)

        let body = GroqRequest(
            model: model,
            messages: fullMessages,
            temperature: 0.65,
            max_tokens: 320
        )

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 30

        let encoder = JSONEncoder()
        request.httpBody = try encoder.encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw GroqError.invalidResponse
        }

        // ✅ Debug: print raw response for troubleshooting
        if let raw = String(data: data, encoding: .utf8) {
            print("🤖 Groq response [\(http.statusCode)]: \(raw)")
        }

        switch http.statusCode {
        case 200:
            break
        case 400:
            throw GroqError.badRequest
        case 401:
            throw GroqError.unauthorized
        case 429:
            throw GroqError.rateLimited
        default:
            throw GroqError.serverError(http.statusCode)
        }

        let decoded = try JSONDecoder().decode(GroqResponse.self, from: data)
        guard let content = decoded.choices.first?.message.content else {
            throw GroqError.emptyResponse
        }
        return content
    }
}

enum GroqError: LocalizedError {
    case invalidURL
    case invalidResponse
    case badRequest
    case unauthorized
    case rateLimited
    case serverError(Int)
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .invalidURL:      return "Invalid API URL"
        case .invalidResponse: return "Invalid server response"
        case .badRequest:      return "Bad request — check API key format (must start with gsk_)"
        case .unauthorized:    return "Unauthorized — invalid Groq API key"
        case .rateLimited:     return "Rate limited — please wait a moment and try again"
        case .serverError(let c): return "Server error \(c)"
        case .emptyResponse:   return "Empty response from AI"
        }
    }
}
