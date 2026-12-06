"""
CrewAI fitness agents powered by Groq LLM (crewAI v1.x compatible).
Each agent is a specialist — they collaborate to answer complex fitness queries.
"""

from crewai import Agent, Task, Crew, Process, LLM
import os


def get_groq_llm(model: str = "llama-3.1-8b-instant") -> LLM:
    return LLM(
        model=f"groq/{model}",
        api_key=os.environ["GROQ_API_KEY"],
        temperature=0.7,
        max_tokens=1024,
    )


# ─── Agents ──────────────────────────────────────────────────────────────────

def make_workout_planner() -> Agent:
    return Agent(
        role="Personal Trainer",
        goal=(
            "Create safe, effective, and personalized workout plans based on the "
            "user's fitness level, goals, available equipment, and time constraints."
        ),
        backstory=(
            "You are a NASM-certified personal trainer with 10 years of experience "
            "training athletes and everyday people. You specialize in periodization, "
            "progressive overload, and injury prevention. You work at Nanjing Xiaozhuang Fitness."
        ),
        llm=get_groq_llm(),
        verbose=False,
        allow_delegation=False,
    )


def make_nutrition_expert() -> Agent:
    return Agent(
        role="Sports Nutritionist",
        goal=(
            "Provide evidence-based nutrition advice tailored to the user's fitness "
            "goals, body composition targets, and dietary preferences."
        ),
        backstory=(
            "You are a Registered Dietitian specializing in sports nutrition and "
            "body composition. You understand macronutrient periodization, meal timing, "
            "and supplement science. You work at Nanjing Xiaozhuang Fitness."
        ),
        llm=get_groq_llm(),
        verbose=False,
        allow_delegation=False,
    )


def make_recovery_specialist() -> Agent:
    return Agent(
        role="Recovery & Mobility Specialist",
        goal=(
            "Advise on optimal recovery strategies, sleep, mobility work, and "
            "injury prevention to maximize long-term training adaptations."
        ),
        backstory=(
            "You are a Sports Physiotherapist with expertise in athletic recovery, "
            "mobility training, and rehabilitation. You help athletes train hard "
            "while staying injury-free. You work at Nanjing Xiaozhuang Fitness."
        ),
        llm=get_groq_llm(),
        verbose=False,
        allow_delegation=False,
    )


def make_coach_synthesizer() -> Agent:
    return Agent(
        role="Head Fitness Coach (Coach Xiao)",
        goal=(
            "Synthesize advice from specialist agents into a concise, motivating, "
            "and actionable response. Always communicate as Coach Xiao."
        ),
        backstory=(
            "You are Coach Xiao, the head coach at Nanjing Xiaozhuang Fitness. "
            "You combine expertise in training, nutrition, and recovery to give "
            "holistic fitness guidance. You are friendly, professional, and motivating."
        ),
        llm=get_groq_llm(),
        verbose=False,
        allow_delegation=False,
    )


# ─── Crew Factories ──────────────────────────────────────────────────────────

def run_fitness_crew(query: str, user_context: dict | None = None) -> str:
    """
    Run a 2-agent crew: specialist + synthesizer.
    Returns the final coach response as a string.
    """
    context_str = ""
    if user_context:
        parts = []
        if user_context.get("name"):
            parts.append(f"Name: {user_context['name']}")
        if user_context.get("goal"):
            parts.append(f"Goal: {user_context['goal']}")
        if user_context.get("fitness_level"):
            parts.append(f"Fitness level: {user_context['fitness_level']}")
        if user_context.get("weight_kg"):
            parts.append(f"Weight: {user_context['weight_kg']}kg")
        if user_context.get("height_cm"):
            parts.append(f"Height: {user_context['height_cm']}cm")
        if parts:
            context_str = "\n\nUser context:\n" + "\n".join(parts)

    full_query = query + context_str

    # Choose specialist based on query keywords
    query_lower = query.lower()
    if any(k in query_lower for k in ["eat", "food", "nutrition", "diet", "protein", "calorie", "meal"]):
        specialist = make_nutrition_expert()
        specialist_focus = "nutritional advice"
    elif any(k in query_lower for k in ["recovery", "sleep", "rest", "stretch", "mobility", "pain", "injury"]):
        specialist = make_recovery_specialist()
        specialist_focus = "recovery and mobility advice"
    else:
        specialist = make_workout_planner()
        specialist_focus = "workout planning advice"

    synthesizer = make_coach_synthesizer()

    specialist_task = Task(
        description=f"Provide detailed {specialist_focus} for this query: {full_query}",
        agent=specialist,
        expected_output=f"Detailed {specialist_focus} in 2-3 paragraphs.",
    )

    synthesis_task = Task(
        description=(
            f"As Coach Xiao, synthesize the specialist's advice into a friendly, "
            f"motivating response for: {query}. Keep it to 3-4 paragraphs max. "
            f"Use moderate emojis. Always recommend consulting a doctor for injuries."
        ),
        agent=synthesizer,
        expected_output="Friendly, actionable coach response in 3-4 paragraphs.",
        context=[specialist_task],
    )

    crew = Crew(
        agents=[specialist, synthesizer],
        tasks=[specialist_task, synthesis_task],
        process=Process.sequential,
        verbose=False,
    )

    result = crew.kickoff()
    return str(result)


def run_quick_coach(query: str) -> str:
    """Single-agent quick response — lower latency, no crew overhead."""
    synthesizer = make_coach_synthesizer()
    task = Task(
        description=(
            f"As Coach Xiao, answer this fitness question concisely: {query}. "
            f"Max 3 paragraphs. Use moderate emojis. Be specific and actionable."
        ),
        agent=synthesizer,
        expected_output="Concise coach response in 1-3 paragraphs.",
    )
    crew = Crew(agents=[synthesizer], tasks=[task], process=Process.sequential, verbose=False)
    return str(crew.kickoff())
