// CoachView.swift — Full-Screen AI Chat
import SwiftUI

struct CoachView: View {

    @StateObject private var viewModel = CoachViewModel()
    @FocusState private var inputFocused: Bool

    var body: some View {
        ZStack {
            Color(hex: "070707").ignoresSafeArea()

            VStack(spacing: 0) {
                headerBar
                chatArea
                inputBar
            }
        }
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: 12) {
            // Coach avatar
            ZStack(alignment: .bottomTrailing) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(
                            colors: [Color(hex: "DA291C"), Color(hex: "7A0E08")],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ))
                        .frame(width: 44, height: 44)
                    Text("教")
                        .font(.system(size: 18, weight: .black))
                        .foregroundColor(.white)
                }
                .shadow(color: Color(hex: "DA291C").opacity(0.5), radius: 10)

                Circle()
                    .fill(Color(hex: "2ECC71"))
                    .frame(width: 12, height: 12)
                    .overlay(Circle().stroke(Color(hex: "070707"), lineWidth: 2.5))
                    .offset(x: 3, y: 3)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Coach Xiao")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                HStack(spacing: 4) {
                    Circle()
                        .fill(viewModel.isLoading ? Color(hex: "F1C40F") : Color(hex: "2ECC71"))
                        .frame(width: 6, height: 6)
                        .animation(.easeInOut, value: viewModel.isLoading)
                    Text(viewModel.isLoading ? "Thinking..." : "Online · AI Trainer")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(viewModel.isLoading ? Color(hex: "F1C40F") : .white.opacity(0.38))
                        .animation(.easeInOut, value: viewModel.isLoading)
                }
            }

            Spacer()

            circleButton("square.and.pencil") {
                withAnimation(.easeInOut(duration: 0.2)) { viewModel.clearChat() }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            Color(hex: "0D0D0D")
                .ignoresSafeArea(edges: .top)
                .overlay(Rectangle().fill(Color.white.opacity(0.05)).frame(height: 0.5), alignment: .bottom)
        )
    }

    private func circleButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.white.opacity(0.7))
                .frame(width: 36, height: 36)
                .background(Circle().fill(Color(hex: "191919"))
                    .overlay(Circle().stroke(Color.white.opacity(0.09), lineWidth: 0.5)))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Chat Area

    private var chatArea: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(spacing: 0) {
                    if viewModel.messages.count <= 1 {
                        quickPrompts
                            .padding(.bottom, 8)
                    }

                    ForEach(viewModel.messages) { msg in
                        ChatBubble(message: msg)
                            .padding(.horizontal, 12).padding(.vertical, 3)
                            .id(msg.id)
                    }

                    Color.clear.frame(height: 8).id("END")
                }
                .padding(.vertical, 4)
            }
            .background(Color(hex: "070707"))
            .onTapGesture { inputFocused = false }
            .onChange(of: viewModel.messages.count) { _ in
                withAnimation(.easeOut(duration: 0.25)) { proxy.scrollTo("END", anchor: .bottom) }
            }
            .onChange(of: viewModel.isLoading) { _ in
                withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo("END", anchor: .bottom) }
            }
        }
    }

    // MARK: - Quick Prompts

    private var quickPrompts: some View {
        VStack(spacing: 20) {
            VStack(spacing: 5) {
                Text("Coach Xiao")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.white)
                Text("Your personal AI fitness coach")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.38))
            }
            .padding(.top, 28)
            .frame(maxWidth: .infinity)

            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                spacing: 10
            ) {
                ForEach(viewModel.quickPrompts) { prompt in
                    Button { viewModel.sendQuickPrompt(prompt.text) } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            Image(systemName: prompt.icon)
                                .font(.system(size: 20, weight: .medium))
                                .foregroundColor(prompt.color)
                            Text(prompt.text)
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.72))
                                .multilineTextAlignment(.leading)
                                .lineLimit(3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(Color(hex: "141414"))
                                .overlay(RoundedRectangle(cornerRadius: 16)
                                    .stroke(Color.white.opacity(0.07), lineWidth: 0.5))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
        }
    }

    // MARK: - Input Bar

    private var inputBar: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Color.white.opacity(0.06)).frame(height: 0.5)

            HStack(alignment: .bottom, spacing: 9) {
                TextField("Message Coach Xiao…", text: $viewModel.inputText, axis: .vertical)
                    .font(.system(size: 14, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1...5)
                    .padding(.horizontal, 14).padding(.vertical, 11)
                    .background(
                        RoundedRectangle(cornerRadius: 20)
                            .fill(Color(hex: "151515"))
                            .overlay(RoundedRectangle(cornerRadius: 20)
                                .stroke(
                                    inputFocused ? Color(hex: "DA291C").opacity(0.45) : Color.white.opacity(0.07),
                                    lineWidth: inputFocused ? 1.0 : 0.5
                                ))
                    )
                    .tint(Color(hex: "DA291C"))
                    .focused($inputFocused)
                    .submitLabel(.send)
                    .onSubmit {
                        guard !viewModel.inputText.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                        Task { await viewModel.sendMessage() }
                    }

                Button {
                    inputFocused = false
                    Task { await viewModel.sendMessage() }
                } label: {
                    ZStack {
                        Circle()
                            .fill(canSend
                                ? LinearGradient(colors: [Color(hex: "FF4D2E"), Color(hex: "DA291C")],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing)
                                : LinearGradient(colors: [Color(hex: "1C1C1C"), Color(hex: "1C1C1C")],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing)
                            )
                            .frame(width: 40, height: 40)
                            .shadow(color: canSend ? Color(hex: "DA291C").opacity(0.4) : .clear, radius: 7, y: 3)
                            .animation(.easeInOut(duration: 0.15), value: canSend)

                        if viewModel.isLoading {
                            ProgressView().progressViewStyle(.circular).scaleEffect(0.6).tint(.white)
                        } else {
                            Image(systemName: "arrow.up")
                                .font(.system(size: 14, weight: .black))
                                .foregroundColor(canSend ? .white : .white.opacity(0.18))
                        }
                    }
                }
                .disabled(!canSend)
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .background(Color(hex: "0D0D0D"))
        }
    }

    private var canSend: Bool {
        !viewModel.inputText.trimmingCharacters(in: .whitespaces).isEmpty && !viewModel.isLoading
    }
}

// MARK: - Chat Bubble

struct ChatBubble: View {
    let message: ChatMessage
    private var isUser: Bool { message.role == .user }

    var body: some View {
        HStack(alignment: .bottom, spacing: 7) {
            if isUser { Spacer(minLength: 55) }

            if !isUser {
                ZStack {
                    Circle()
                        .fill(LinearGradient(
                            colors: [Color(hex: "DA291C"), Color(hex: "7A0E08")],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ))
                        .frame(width: 26, height: 26)
                    Text("教").font(.system(size: 10, weight: .black)).foregroundColor(.white)
                }
            }

            VStack(alignment: isUser ? .trailing : .leading, spacing: 3) {
                if message.isLoading {
                    BubbleTyping()
                        .padding(.horizontal, 15).padding(.vertical, 12)
                        .background(Color(hex: "141420"))
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                } else {
                    Text(message.content)
                        .font(.system(size: 14, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14).padding(.vertical, 11)
                        .background(
                            isUser
                                ? LinearGradient(colors: [Color(hex: "FF4D2E"), Color(hex: "DA291C")],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing)
                                : LinearGradient(colors: [Color(hex: "161624"), Color(hex: "11111E")],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                        .overlay(RoundedRectangle(cornerRadius: 18)
                            .stroke(isUser ? Color.clear : Color.white.opacity(0.07), lineWidth: 0.5))
                        .textSelection(.enabled)
                }

                Text(formatted(message.timestamp))
                    .font(.system(size: 9.5, design: .rounded))
                    .foregroundColor(.white.opacity(0.18))
                    .padding(.horizontal, 3)
            }

            if !isUser { Spacer(minLength: 55) }
        }
    }

    private func formatted(_ d: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "HH:mm"; return f.string(from: d)
    }
}

// MARK: - Typing Indicator

struct BubbleTyping: View {
    @State private var anim = false

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<3) { i in
                Circle()
                    .fill(Color.white.opacity(0.38))
                    .frame(width: 6, height: 6)
                    .offset(y: anim ? -3 : 3)
                    .animation(.easeInOut(duration: 0.52)
                        .repeatForever(autoreverses: true)
                        .delay(Double(i) * 0.17), value: anim)
            }
        }
        .onAppear { anim = true }
    }
}
