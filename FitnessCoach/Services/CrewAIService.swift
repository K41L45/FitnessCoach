// CrewAIService.swift
// Connects FitnessCoach iOS app to the Python crewAI backend (backend/main.py).
// Start backend: cd backend && python3 main.py

import Foundation

struct CrewAIRequest: Codable {
    let query: String
    let user_context: CrewAIUserContext?
    let use_crew: Bool

    init(query: String, userContext: CrewAIUserContext? = nil, useCrew: Bool = true) {
        self.query = query
        self.user_context = userContext
        self.use_crew = useCrew
    }
}

struct CrewAIUserContext: Codable {
    let name: String?
    let goal: String?
    let fitness_level: String?
    let weight_kg: Double?
    let height_cm: Double?
    let age_years: Int?
}

struct CrewAIResponse: Codable {
    let message: String
    let agent_type: String
    let success: Bool
}

final class CrewAIService {

    // URL is resolved at runtime from BackendDiscovery (Bonjour on device, 127.0.0.1 in Simulator)
    private var baseURL: String {
        get async { await MainActor.run { BackendDiscovery.shared.resolvedURL } }
    }

    // Timeout: crewAI multi-agent calls take 15-30s on Groq
    private let timeoutInterval: TimeInterval = 60

    var isBackendAvailable: Bool = false

    // MARK: - Health Check

    func checkHealth() async -> Bool {
        let baseURL = await self.baseURL
        guard let url = URL(string: "\(baseURL)/health") else { return false }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return false }
            let health = try JSONDecoder().decode(HealthResponse.self, from: data)
            isBackendAvailable = health.status == "ok"
            return isBackendAvailable
        } catch {
            isBackendAvailable = false
            return false
        }
    }

    // MARK: - Send Message (multi-agent crew)

    func sendMessage(
        query: String,
        userContext: CrewAIUserContext? = nil,
        useCrew: Bool = true
    ) async throws -> String {
        let baseURL = await self.baseURL
        guard let url = URL(string: "\(baseURL)/coach/message") else {
            throw CrewAIError.invalidURL
        }

        let body = CrewAIRequest(query: query, userContext: userContext, useCrew: useCrew)

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = timeoutInterval
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw CrewAIError.invalidResponse
        }

        if let raw = String(data: data, encoding: .utf8) {
            print("🤖 CrewAI [\(http.statusCode)]: \(raw.prefix(200))")
        }

        switch http.statusCode {
        case 200:
            break
        case 400:
            throw CrewAIError.badRequest
        case 500:
            throw CrewAIError.serverError
        default:
            throw CrewAIError.httpError(http.statusCode)
        }

        let decoded = try JSONDecoder().decode(CrewAIResponse.self, from: data)
        guard decoded.success else { throw CrewAIError.agentFailed }
        return decoded.message
    }

    // MARK: - Quick Single-Agent (lower latency)

    func sendQuickMessage(query: String) async throws -> String {
        try await sendMessage(query: query, useCrew: false)
    }
}

// MARK: - Supporting Types

private struct HealthResponse: Codable {
    let status: String
    let version: String
    let groq_key_configured: Bool
}

enum CrewAIError: LocalizedError {
    case invalidURL
    case invalidResponse
    case badRequest
    case serverError
    case agentFailed
    case httpError(Int)
    case backendUnavailable

    var errorDescription: String? {
        switch self {
        case .invalidURL:          return "Invalid backend URL"
        case .invalidResponse:     return "Invalid response from backend"
        case .badRequest:          return "Bad request to CrewAI backend"
        case .serverError:         return "CrewAI backend server error"
        case .agentFailed:         return "AI agent failed to generate response"
        case .httpError(let c):    return "HTTP error \(c)"
        case .backendUnavailable:  return "Backend offline — make sure 'python3 main.py' is running in backend/"
        }
    }
}
