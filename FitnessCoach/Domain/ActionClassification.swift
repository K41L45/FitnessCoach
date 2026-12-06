// ActionClassification.swift
// Domain types for the squat Action Classifier pipeline.
// Label raw values MUST match the model's class strings exactly:
//   none · other · squat_correct · squat_too_shallow · squat_torso_lean

import Foundation
import SwiftUI

// MARK: - Squat Labels (matches MLCoach.mlmodel classes)
enum SquatLabel: String, CaseIterable {
    case squatCorrect    = "squat_correct"
    case squatTooShallow = "squat_too_shallow"
    case squatTorsoLean  = "squat_torso_lean"
    case other           = "other"
    case none            = "none"

    // PDF p.57 — short, specific, immediately actionable messages
    var voiceMessage: String {
        switch self {
        case .squatCorrect:    return "Good form. Keep the rhythm."
        case .squatTooShallow: return "Lower a little more while keeping your heels grounded."
        case .squatTorsoLean:  return "Lift your chest slightly and reduce forward lean."
        case .other:           return "Make sure to perform a complete squat movement."
        case .none:            return "Step back so your full body is visible."
        }
    }

    // Short label shown in the camera overlay badge
    var displayName: String {
        switch self {
        case .squatCorrect:    return "CORRECT FORM"
        case .squatTooShallow: return "TOO SHALLOW"
        case .squatTorsoLean:  return "TORSO LEAN"
        case .other:           return "NOT SQUATTING"
        case .none:            return "NO BODY"
        }
    }

    var isFormError: Bool {
        self == .squatTooShallow || self == .squatTorsoLean
    }

    var isNegativeClass: Bool {
        self == .none || self == .other
    }

    // Colour used in UI badge and skeleton overlay tint
    var badgeColor: Color {
        switch self {
        case .squatCorrect:    return Color(hex: "2ECC71")   // green
        case .squatTooShallow: return Color(hex: "F1C40F")   // yellow
        case .squatTorsoLean:  return Color(hex: "FF8C00")   // orange
        case .other:           return Color.gray
        case .none:            return Color(hex: "DA291C")   // red
        }
    }

    var sfSymbol: String {
        switch self {
        case .squatCorrect:    return "checkmark.circle.fill"
        case .squatTooShallow: return "arrow.down.circle.fill"
        case .squatTorsoLean:  return "exclamationmark.triangle.fill"
        case .other:           return "questionmark.circle.fill"
        case .none:            return "person.slash.fill"
        }
    }
}

// MARK: - Action Prediction Result
struct ActionPrediction {
    let label: SquatLabel
    let confidence: Double
    let allProbabilities: [String: Double]

    // PDF p.68: "Avoid strong judgments when confidence is low"
    func isReliable(threshold: Double = 0.60) -> Bool {
        confidence >= threshold
    }

    static let unknown = ActionPrediction(label: .none, confidence: 0, allProbabilities: [:])
}

// MARK: - Squat State Machine (PDF p.60)
// Counts reps via explicit phase transitions rather than frame-by-frame flags.
// Prevents double-counting and ignores flickering predictions.
//
//   Correct path:    standing → lowering → bottom → rising → standing (+1 rep)
//   Too-shallow path: standing → lowering → rising → standing (+0 reps, ML=too_shallow)
//
enum SquatPhase: String {
    case standing, lowering, bottom, rising

    // Returns true exactly once per completed rep (standing → ... → standing).
    mutating func transition(kneeAngle: Double) -> Bool {
        switch self {
        case .standing where kneeAngle < 148: self = .lowering;  return false
        case .lowering where kneeAngle < 118: self = .bottom;    return false
        // Too-shallow path: person rose back above entry threshold without reaching bottom.
        // This lets the rep COMPLETE so the ML label (squat_too_shallow) can be surfaced.
        case .lowering where kneeAngle > 148: self = .rising;    return false
        case .bottom   where kneeAngle > 128: self = .rising;    return false
        case .rising   where kneeAngle > 158: self = .standing;  return true   // ← rep done
        default:                                                  return false
        }
    }
}
