# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

# Architecture Overview
Two-sided marketplace mobile app.
Backend: Python/FastAPI, PostgreSQL + PostGIS, SQLAlchemy.
Frontend: Flutter (Clean Architecture: Presentation, Domain, Data).

# Strict Rules
- Backend: All business logic and state machine rules live here. Do NOT put business logic in the UI.
- Frontend: State management via Riverpod. API calls ONLY happen in the Data layer.
- Tests: Before completing any feature, write tests, run them, and fix any failures.
- Types: Enforce strict typing (Pydantic in Python, strong types in Dart).

## Application Building Context

Read the following files in order before implementing
or making any architectural decision:

1. `context/project-overview.md` — product definition,
   goals, features, and scope
2. `context/architecture.md` — system structure,
   boundaries, storage model, and invariants
3. `context/ui-context.md` — theme, colors, typography,
   and component conventions
4. `context/code-standards.md` — implementation rules
   and conventions
5. `context/ai-workflow-rules.md` — development workflow,
   scoping rules, and delivery approach
6. `context/progress-tracker.md` — current phase,
   completed work, open questions, and next steps

Update `context/progress-tracker.md` after each
meaningful implementation change.

If implementation changes the architecture, scope, or
standards documented in the context files, update the
relevant file before continuing.
