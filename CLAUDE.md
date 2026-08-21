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
