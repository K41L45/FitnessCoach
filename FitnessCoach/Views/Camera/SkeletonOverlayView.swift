import SwiftUI

struct SkeletonOverlayView: View {
    let landmarks: [PoseLandmark]
    var isBodyDetected: Bool = false
    var formFeedback: [FormFeedback] = []

    private enum Segment { case upper, torso, lower }

    private let connections: [(String, String, Segment)] = [
        ("nose",          "leftEye",       .upper),
        ("nose",          "rightEye",      .upper),
        ("leftEye",       "leftEar",       .upper),
        ("rightEye",      "rightEar",      .upper),
        ("nose",          "leftShoulder",  .upper),
        ("nose",          "rightShoulder", .upper),
        ("leftShoulder",  "rightShoulder", .upper),
        ("leftShoulder",  "leftElbow",     .upper),
        ("leftElbow",     "leftWrist",     .upper),
        ("rightShoulder", "rightElbow",    .upper),
        ("rightElbow",    "rightWrist",    .upper),
        ("leftShoulder",  "leftHip",       .torso),
        ("rightShoulder", "rightHip",      .torso),
        ("leftHip",       "rightHip",      .lower),
        ("leftHip",       "leftKnee",      .lower),
        ("leftKnee",      "leftAnkle",     .lower),
        ("rightHip",      "rightKnee",     .lower),
        ("rightKnee",     "rightAnkle",    .lower),
    ]

    private let lowerJoints: Set<String> = [
        "leftHip", "rightHip", "leftKnee", "rightKnee", "leftAnkle", "rightAnkle"
    ]

    var body: some View {
        GeometryReader { geo in
            // No body detected → draw nothing (prevents ghost skeleton on objects)
            if isBodyDetected {
                ZStack {
                    Canvas { ctx, size in
                        for (a, b, seg) in connections {
                            guard let from = find(a), let to = find(b),
                                  from.confidence >= 0.3, to.confidence >= 0.3 else { continue }
                            var path = Path()
                            path.move(to:    point(from, in: size))
                            path.addLine(to: point(to,   in: size))
                            ctx.stroke(path,
                                       with: .color(lineColor(seg)),
                                       style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        }
                    }

                    ForEach(landmarks.filter { $0.confidence >= 0.3 }) { lm in
                        let dotColor = lowerJoints.contains(lm.name)
                            ? scoreColor(lowerScore)
                            : scoreColor(upperScore)
                        Circle()
                            .fill(dotColor)
                            .frame(width: 9, height: 9)
                            .shadow(color: dotColor.opacity(0.85), radius: 4)
                            .position(point(lm, in: geo.size))
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: - Score aggregation per body region

    private var upperScore: Double { feedbackScore("Torso Upright") }

    private var torsoScore: Double {
        (feedbackScore("Torso Upright") + feedbackScore("Torso Lean")) / 2
    }

    private var lowerScore: Double {
        let values = [feedbackScore("Squat Depth"),
                      feedbackScore("Knee Tracking"),
                      feedbackScore("Too Shallow")].filter { $0 > 0 }
        return values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
    }

    // MARK: - Colour helpers

    private func lineColor(_ seg: Segment) -> Color {
        switch seg {
        case .upper: return scoreColor(upperScore)
        case .torso: return scoreColor(torsoScore)
        case .lower: return scoreColor(lowerScore)
        }
    }

    private func scoreColor(_ score: Double) -> Color {
        if score <= 0  { return Color(hex: "ADFF2F") }  // lime  = no data (neutral)
        if score >= 80 { return Color(hex: "2ECC71") }  // green = good
        if score >= 55 { return Color(hex: "F1C40F") }  // yellow = warning
        return           Color(hex: "DA291C")            // red   = error
    }

    private func feedbackScore(_ bodyPart: String) -> Double {
        formFeedback.first(where: { $0.bodyPart == bodyPart })?.accuracy ?? 0
    }

    // MARK: - Geometry helpers

    private func find(_ name: String) -> PoseLandmark? {
        landmarks.first { $0.name == name }
    }

    private func point(_ lm: PoseLandmark, in size: CGSize) -> CGPoint {
        CGPoint(x: lm.normalizedPoint.x * size.width,
                y: lm.normalizedPoint.y * size.height)
    }
}
