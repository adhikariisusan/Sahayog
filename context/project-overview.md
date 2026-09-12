# Sahayog: Technical Specification & MVP Blueprint

## 1. Product Overview
Sahayog is a two-sided, high-trust marketplace connecting Seekers (businesses, event hosts, and individuals needing planned, one-off services) with Providers (general side-hustlers and specialized workers). It emphasizes scheduled, reliable service over on-demand emergency response, utilizing a cash/QR-based settlement system to reduce platform friction.

## 2. Core Gig State Machine
The lifecycle of a single gig in the database operates on strict, immutable states:
*   **`DRAFT`:** Seeker is filling out the form.
*   **`PUBLISHED`:** Job is live in the feed. A child table `Bids` tracks incoming offers (`OFFERED`, `REJECTED`, `WITHDRAWN`, `ACCEPTED`).
*   **`ASSIGNED`:** Seeker accepts exactly one bid. The transaction automatically updates the winning bid to `ACCEPTED`, updates the gig to `ASSIGNED`, and bulk-updates all other bids to `REJECTED`.
*   **`COMPLETED`:** The dual-handshake was successful on site.
*   **`DISPUTED`:** Disagreement raised regarding completion or payment; halts rating changes and alerts human admin.
*   **`CANCELLED`:** Seeker cancels before accepting a bid.
*   **`EXPIRED`:** The gig date passes without an accepted bid.

## 3. The Offline Payment & Handshake Protocol
Money does not move through the platform natively. The app relies on a "Dual-Handshake" system to lock in ratings and enforce trust:
1.  **The Execution:** Once the worker finishes the task, they receive cash or a direct QR-code payment.
2.  **The Verification:** The Seeker taps **"Job Done"** and the Provider taps **"Payment Received."** Both actions must be logged to successfully move the gig to `COMPLETED`. 
3.  **Evidence Collection (Optional):** The Provider can upload a screenshot of the QR transaction receipt. 
4.  **Dispute Resolution:** If states mismatch, a human admin panel steps in to review in-app chat logs and uploaded screenshots.

## 4. Authentication, Roles, & Trust
*   **Sign-Up:** Low-friction, single-role accounts authenticated via WhatsApp or Email OTP. 
*   **The Trust Badge:** An optional secondary verification layer where Providers upload a government ID. Seekers will naturally prioritize these verified workers, creating an organic incentive for self-verification.

## 5. Technical Architecture & Stack
*   **Backend Framework:** **FastAPI** (Python) – Lightweight, asynchronous, and handles real-time state changes during the bidding phase.
*   **Database:** **PostgreSQL** – Required for ACID-compliant transactions to prevent race conditions during bid acceptance.
*   **Mobile Client:** **Flutter** – Single codebase for iOS and Android. 
*   **Mapping:** **OpenStreetMap (OSM)** data via packages like `flutter_nominatim` or `flutter_map`. Provides geocoding and static map pins with zero API costs.
*   **Storage Strategy:** Client-side image compression before uploading to an object storage bucket (e.g., Cloudflare R2 or AWS S3). A strict **30-day lifecycle expiration rule** is applied to gig photos and QR screenshots to keep storage costs near zero.

## 6. Analytics & Telemetry Pipeline
Analytics prioritize measuring funnel friction, supply/demand gaps, and time-to-liquidity rather than superficial "time-spent" metrics. The pipeline utilizes a hybrid **PostHog** implementation:
*   **Frontend (Direct SDK):** The Flutter app integrates the PostHog SDK exclusively for non-transactional UI events (e.g., `form_abandoned`, `search_zero_results`). This leverages the SDK's built-in offline caching without requiring custom background sync queues.
*   **Backend (FastAPI Proxy):** All critical state changes (e.g., `bid_accepted`, `gig_completed`) are fired directly from the backend to PostHog *only after* the PostgreSQL transaction successfully commits. This ensures absolute data truth and provides a clean pipeline for future data engineering workflows.

## 7. Explicitly Out of Scope for MVP
To prevent scope creep, the following features are actively excluded from Version 1:
*   **Live GPS Tracking:** Replaced by static map pins and address reveals.
*   **In-App VoIP/Calling:** Replaced by a button that reveals the user's phone number and triggers the phone's native dialer (`tel:` URI) only *after* a bid is accepted.
*   **Nested Category Trees:** Replaced by a flat list of 6 to 8 broad categories (e.g., Event Help, Heavy Lifting, Repairs, Tech, Errands) paired with a free-text description box.
*   **Multi-Seat Complex Logic:** A gig is strictly a 1-to-1 match. If a Seeker needs three workers, they simply utilize a "Duplicate Post" button on the client side.
*   **AI/NLP Parsing:** Replaced by standard structured input forms.
*   **In-App Payment Gateways:** Replaced entirely by the Cash/QR Dual-Handshake system.
