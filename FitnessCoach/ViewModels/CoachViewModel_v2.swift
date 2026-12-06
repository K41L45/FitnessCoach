// CoachViewModel.swift — v3
// Supports dual AI mode: direct Groq (fast) or crewAI backend (multi-agent)

import Foundation
import SwiftUI

struct ChatMessage: Identifiable, Equatable {
    let id = UUID()
    let role: MessageRole
    let content: String
    let timestamp: Date = Date()
    var isLoading: Bool = false
    var agentType: String = "groq-direct"

    enum MessageRole { case user, assistant }
}

enum AIMode: String, CaseIterable {
    case groqDirect = "Groq Direct"     // fast, single model
    case crewAI     = "CrewAI Agents"   // multi-agent, richer response
}

@MainActor
final class CoachViewModel: ObservableObject {

    private let groqService  = GroqService()
    private let crewAIService = CrewAIService()

    @Published var messages: [ChatMessage] = []
    @Published var inputText: String = ""
    @Published var isLoading: Bool = false
    @Published var aiMode: AIMode = .groqDirect
    @Published var isBackendAvailable: Bool = false

    let quickPrompts: [QuickPrompt] = [
        QuickPrompt(icon: "dumbbell.fill",
                    color: Color(hex: "DA291C"),
                    text: "Build me a beginner workout plan"),
        QuickPrompt(icon: "fork.knife",
                    color: Color(hex: "2ECC71"),
                    text: "Best foods for muscle gain"),
        QuickPrompt(icon: "figure.run",
                    color: Color(hex: "5AC8FA"),
                    text: "How to improve running endurance"),
        QuickPrompt(icon: "heart.fill",
                    color: Color(hex: "F1C40F"),
                    text: "Recovery tips after heavy training")
    ]

    init() {
        messages.append(ChatMessage(
            role: .assistant,
            content: "Hi, I'm Coach Xiao — your personal AI fitness coach.\n\nHow can I help you today?"
        ))
        Task { await checkBackendAvailability() }
    }

    // MARK: - Backend Status

    func checkBackendAvailability() async {
        isBackendAvailable = await crewAIService.checkHealth()
        if isBackendAvailable && aiMode == .groqDirect {
            // Auto-switch to CrewAI if backend comes online
            aiMode = .crewAI
        }
    }

    // MARK: - Send Message

    func sendMessage() async {
        let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isLoading else { return }

        inputText = ""
        isLoading = true

        messages.append(ChatMessage(role: .user, content: text))
        messages.append(ChatMessage(role: .assistant, content: "", isLoading: true))

        do {
            let reply: String
            let agentType: String

            if aiMode == .crewAI && isBackendAvailable {
                reply = try await crewAIService.sendMessage(query: text)
                agentType = "crewai-multi"
            } else {
                let history = messages
                    .filter { !$0.isLoading }
                    .suffix(10)
                    .map { GroqMessage(
                        role: $0.role == .user ? "user" : "assistant",
                        content: $0.content
                    )}
                reply = try await groqService.sendMessage(messages: Array(history))
                agentType = "groq-direct"
            }

            messages.removeAll { $0.isLoading }
            messages.append(ChatMessage(role: .assistant, content: reply, agentType: agentType))

        } catch {
            messages.removeAll { $0.isLoading }

            // If crewAI backend failed, fall back to direct Groq
            if aiMode == .crewAI {
                isBackendAvailable = false
                do {
                    let history = messages.filter { !$0.isLoading }.suffix(10)
                        .map { GroqMessage(role: $0.role == .user ? "user" : "assistant", content: $0.content) }
                    let fallbackReply = try await groqService.sendMessage(messages: Array(history))
                    messages.append(ChatMessage(role: .assistant, content: fallbackReply, agentType: "groq-fallback"))
                    isLoading = false
                    return
                } catch {}
            }

            let desc = (error as? GroqError)?.errorDescription
                    ?? (error as? CrewAIError)?.errorDescription
                    ?? error.localizedDescription
            messages.append(ChatMessage(
                role: .assistant,
                content: "Sorry, I couldn't get a response: \(desc). Please try again! 🙏",
                agentType: "error"
            ))
        }
        isLoading = false
    }

    func sendQuickPrompt(_ text: String) {
        inputText = text
        Task { await sendMessage() }
    }

    func clearChat() {
        messages.removeAll()
        messages.append(ChatMessage(
            role: .assistant,
            content: "Hi, I'm Coach Xiao — your personal AI fitness coach.\n\nHow can I help you today?"
        ))
    }

    func toggleAIMode() {
        aiMode = aiMode == .groqDirect ? .crewAI : .groqDirect
        if aiMode == .crewAI {
            Task { await checkBackendAvailability() }
        }
    }
}

struct QuickPrompt: Identifiable {
    let id = UUID()
    let icon: String
    let color: Color
    let text: String
}
