# GEMINI.md — Senior Course Platform MVP

## 1. Project Overview & Lean Philosophy
This repository implements a lean MVP course platform for **senior citizens (樂齡長輩)** and a single **vendor admin portal** (us).

- **Database Host (Intel N100 Mini PC)**: Runs MySQL 8.0 in Docker with persistent volume `mysql_data`, exposed over LAN on port `3306`.
- **Development Laptop (macOS / Windows)**: Runs the **Dart Frog** REST API locally (`dart_frog dev`) pointing at the N100 LAN IP, and the **Flutter** multi-platform app (Mobile = Senior Learner, Web = Vendor Admin).
- **Keep It Lean**: No Nginx, no reverse proxies, no Kubernetes, no premature microservices or deployment pipelines. Favor clarity, reliability, and low operational overhead.

---

## 2. Repository Structure
- `database/` — N100 MySQL 8.0 Docker Compose, `schema.sql`, and Traditional Chinese `seed.sql`.
- `backend/` — Dart Frog REST API (`/api/v1/*`) using `mysql_client` and JWT auth.
- `app/` — Flutter app (Material 3) serving Seniors on `/` (Mobile & Web, guest-browsing first) and Vendor Admin on `/#/admin` (Web).

---

## 3. Database Rules (MySQL 8.0 on N100)
- **Charset**: Always use `utf8mb4` / `utf8mb4_unicode_ci` for full Traditional Chinese & emoji support.
- **Driver**: Use `mysql_client` (never `mysql1`, which is unmaintained and breaks on MySQL 8 `caching_sha2_password`).
- **Timestamps**: Store all `DATETIME` values in **UTC**. Convert to local timezone (`Asia/Taipei`) in the Flutter UI.
- **Transactional Enrollment Integrity**:
  - Enrollment and unenrollment MUST execute inside a single DB transaction using `SELECT ... FOR UPDATE` on the target `courses` row to prevent overbooking, updating `enrollments` (including `cancelled_at` and `attendance_status`) and appending an immutable record to `enrollment_events`.
  - **Attendance & Completion (Option A)**: `enrollments.attendance_status` (`pending` | `attended` | `no_show`) is managed strictly by Admin check-in (`POST /api/v1/courses/:id/enrollments/:enrollmentId/attendance`). Only `attended` classes show as **「已完成上課」** under 「我的課 → 歷史紀錄」; enrolling or cancelling is blocked after `end_time` or once checked in.
  - Because `enrollments` has `UNIQUE KEY uk_user_course (user_id, course_id)` and `status ENUM('confirmed', 'cancelled')`, **re-enrollment** after a prior cancellation must update the existing row back to `'confirmed'` (do not fail with a duplicate key error) and increment `enrolled_count` only when transitioning into `'confirmed'`.
  - Keep the DB-level `CHECK (enrolled_count >= 0 AND enrolled_count <= capacity)` intact.
- **Single & Seasonal Recurring Courses**:
  - `courses.schedule_type` (`single` | `recurring`), `recurrence_days` (ISO weekdays `1..7`), `series_end_date`, and `total_sessions` support both one-time workshops and seasonal weekly classes (e.g. Mar–May every Tuesday).
  - Creating or updating a course atomically generates individual rows in `course_sessions` (`session_number`, `start_time`, `end_time`, `status`) so detail views show exact dates and future per-week attendance/holiday skips require zero schema changes. Seniors enroll once at the `course` level for the whole season.
- **Course Upload & Verification Workflow**:
  - Newly uploaded courses (`POST /api/v1/courses`) default to `status = 'pending_review'` (hidden from public users) and record `created_by`.
  - Admin review (`POST /api/v1/courses/:id/verify`) supports 3 decisions (`approved` → `published`, `needs_revision` with required `notes`, and `rejected` with required `notes`), updates `review_notes`/`verified_by`/`verified_at`, and appends to `course_review_events`. Only `published` courses appear on the user-facing frontend.
- **Soft-Cancel Courses**: `DELETE /api/v1/courses/:id` sets `status = 'cancelled'` instead of hard-deleting rows, so enrolled seniors can clearly see 「課程已取消」 in 「我的課程」.

---

## 4. Backend Rules (Dart Frog)
- **CORS**: Keep CORS headers and `OPTIONS` preflight handling active in root `_middleware.dart` so Flutter Web (`localhost:<random>`) can call Dart Frog (`localhost:8080`).
- **Auth & Roles**:
  - Both `/api/v1/auth/google` and `/api/v1/auth/dev-login` issue a signed JWT containing `sub` (user ID), `role` (`user` | `vendor_admin`), and `email`.
  - Vendor-only mutations (`POST/PUT/DELETE /api/v1/courses`) and roster access (`GET /api/v1/courses/:id/roster`) MUST enforce `role == 'vendor_admin'`.
  - Prefer `GET /api/v1/me/enrollments` for authenticated learners (`GET /api/v1/users/:userId/enrollments` is also allowed only for self or `vendor_admin`).
- **Health Check**: Keep `GET /api/v1/health` running `SELECT 1` against MySQL for quick LAN troubleshooting.
- **Response Format**: Return consistent JSON (`{ "data": ... }` or `{ "error": "..." }`) with appropriate HTTP status codes (`200`, `201`, `400`, `401`, `403`, `404`, `409`, `500`).

---

## 5. Flutter & Senior Accessibility Non-Negotiables
All UI copy for the Senior Learner experience is in **Traditional Chinese (繁體中文)** with warm, reassuring language.

- **Typography**: Body text **18–20sp**, section/page headers **24–30sp**. Never use tiny captions (< 16sp) on senior-facing screens.
- **Touch Targets**: Minimum **56dp height** for all primary buttons, action controls, and interactive cards.
- **Contrast & Status Bands**: Soft Cornflower Blue (`#3B78B8`) + Soft Dusk Lavender (`#7D6BA8` on `#F3F0F9`, `3.5px` enrolled border) palette on crisp airy off-white (`#F7F9FC`) + `#FFFFFF` cards. Distinct soft-saturation category pills (`SeniorTheme.categoryStyle`), solid `#2E7D5B` green `免費` tag, and solid `#4B5563` dark-grey paid price tag.
- **System Font Scale Resilience**: Combine OS `MediaQuery.textScaler` with the in-app **標準 / 大字 / 特大** toggle, safely clamped to `1.0x–1.45x` so text stays huge without breaking into 1-char vertical columns. Never put fixed heights around text/chips, keep labels concise (e.g., 「找課程」/「我的課」), and **stack confirmation dialog buttons vertically at full width** (never side-by-side) to prevent overlap and accidental taps.
- **Interaction Safety**:
  - **Guest Browsing First (Mobile)**: Seniors do NOT need to log in to browse the course catalog or read course details. Prompt login only when they tap **「立即一鍵報名」** or visit **「我的課程」**.
  - Keep navigation minimal: **2 tabs** (「探索課程」 and 「我的課程」).
  - **Enrollment is 1-tap** -> show an immediate confirmation dialog with a large checkmark: 「報名成功！請準時出席」.
  - **Cancellation requires confirmation**: Always show a large, clear confirmation dialog before executing 「取消報名」 to prevent accidental drops.
- **Networking**: Configure API base URL via `--dart-define=API_BASE_URL=http://<LAN_IP>:8080` when testing on physical phones over Wi-Fi.

---

## 6. Git & Cross-Platform Hygiene
- **Never commit `.env` files** or credentials. Update `.env.example` whenever adding a new environment variable.
- **Commit `pubspec.lock`** in both `backend/` and `app/` for reproducible builds across macOS and Windows.
- Respect `.gitattributes` so `.sh`, `.sql`, and `.yml` files always keep `LF` line endings for the Linux N100 host.
