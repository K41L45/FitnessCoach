# FitnessCoach

An iOS fitness coaching app that analyzes exercise form in real time and gives personalized feedback. Solo project.

## Features

- Real-time pose tracking with Apple Vision
- Squat form classification with a custom-trained ST-GCN model (Core ML, `MLCoach`)
- AI coach chat powered by an LLM
- Backend with FastAPI and crewAI agents for workout recommendations

## Tech Stack

- **iOS:** Swift, SwiftUI, Vision, Core ML, HealthKit
- **ML:** ST-GCN (Spatial-Temporal Graph Convolutional Network), trained by me
- **Backend:** Python, FastAPI, crewAI

## Project Structure

```text
FitnessCoach/            iOS app source (SwiftUI)
FitnessCoach.xcodeproj   Xcode project
backend/                 FastAPI + crewAI server
```

## Setup

### iOS app

1. Open `FitnessCoach.xcodeproj` in Xcode.
2. Copy `FitnessCoach/Resources/Secrets.xcconfig.example` to `Secrets.xcconfig` and fill in your own API keys.
3. In `FitnessCoach/Services/APIServices.swift` and `GroqService_v2.swift`, replace `YOUR_API_KEY_HERE` with your own keys.
4. Build and run on a device or simulator.

### Backend

```bash
cd backend
python -m venv venv
venv\Scripts\activate        # Windows (use: source venv/bin/activate on macOS/Linux)
pip install -r requirements.txt
cp .env.example .env         # then add your own API key
uvicorn main:app --host 127.0.0.1 --port 8000
```

## Notes

API keys are not included in this repository. Use your own keys.
