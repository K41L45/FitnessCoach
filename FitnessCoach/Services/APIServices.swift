import Foundation

// MARK: - API Key

private let apiNinjasKey = "YOUR_API_KEY_HERE" // Replace at api-ninjas.com

// MARK: - Protocols

protocol ExerciseCatalogProviding {
    func fetchCandidates(muscle: String, difficulty: String) async throws -> [ExerciseTemplate]
}

protocol CalorieEstimating {
    func estimateCalories(activityName: String, weightPounds: Double?, durationMinutes: Int) async throws -> Double
}

// MARK: - Exercises API

final class APINinjasExerciseService: ExerciseCatalogProviding {

    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func fetchCandidates(muscle: String, difficulty: String) async throws -> [ExerciseTemplate] {
        var components = URLComponents(string: "https://api.api-ninjas.com/v1/exercises")!
        components.queryItems = [
            URLQueryItem(name: "muscle",     value: muscle),
            URLQueryItem(name: "difficulty", value: difficulty)
        ]

        var request = URLRequest(url: components.url!)
        request.setValue(apiNinjasKey, forHTTPHeaderField: "X-Api-Key")

        let (data, response) = try await session.data(for: request)

        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw APIError.badStatus((response as? HTTPURLResponse)?.statusCode ?? -1)
        }

        let raw = try JSONDecoder().decode([APIExerciseResponse].self, from: data)
        return raw.map { $0.toTemplate() }
    }
}

// MARK: - Calories Burned API

final class APINinjasCalorieService: CalorieEstimating {

    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    // Privacy: only sends activity name, duration, and optional weight — never HealthKit data.
    func estimateCalories(activityName: String, weightPounds: Double?, durationMinutes: Int) async throws -> Double {
        var components = URLComponents(string: "https://api.api-ninjas.com/v1/caloriesburned")!
        var items: [URLQueryItem] = [
            URLQueryItem(name: "activity",  value: activityName),
            URLQueryItem(name: "duration",  value: String(durationMinutes))
        ]
        if let w = weightPounds {
            items.append(URLQueryItem(name: "weight", value: String(format: "%.1f", w)))
        }
        components.queryItems = items

        var request = URLRequest(url: components.url!)
        request.setValue(apiNinjasKey, forHTTPHeaderField: "X-Api-Key")

        let (data, response) = try await session.data(for: request)

        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw APIError.badStatus((response as? HTTPURLResponse)?.statusCode ?? -1)
        }

        let results = try JSONDecoder().decode([APICalorieResponse].self, from: data)
        return results.first?.total_calories ?? 0
    }
}

// MARK: - Response Models (private, not exposed outside Services)

private struct APIExerciseResponse: Codable {
    let name: String
    let muscle: String?
    let difficulty: String
    let instructions: String
    let equipment: String?

    func toTemplate() -> ExerciseTemplate {
        let intensity: WorkoutIntensity
        switch difficulty.lowercased() {
        case "intermediate": intensity = .moderate
        case "expert":       intensity = .high
        default:             intensity = .low
        }
        return ExerciseTemplate(
            id: name.lowercased().replacingOccurrences(of: " ", with: "_"),
            name: name,
            difficulty: intensity,
            primaryMuscle: muscle,
            instructions: instructions,
            safetyInfo: nil
        )
    }
}

private struct APICalorieResponse: Codable {
    let name: String
    let calories_per_hour: Double
    let duration_minutes: Double
    let total_calories: Double
}

// MARK: - Errors

enum APIError: Error, LocalizedError {
    case badStatus(Int)
    case noResults

    var errorDescription: String? {
        switch self {
        case .badStatus(let code): return "API returned status \(code)"
        case .noResults:           return "No results from API"
        }
    }
}
