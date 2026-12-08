# 樂齡學堂 MVP (Senior Course Platform)

A lean course registration platform built for **Taiwan senior citizens (樂齡長輩)** and a **vendor admin portal**, powered by **Flutter** (`app/`), **Spring Boot 3 (Java 21)** (`backend/`), and **MySQL 8.0** (`database/`).

---

## Tech Stack & Architecture

| Layer | Technology | Folder | Role |
|---|---|---|---|
| **Frontend** | Flutter (Material 3, `Noto Sans TC`) | `app/` | Mobile-first Senior catalog (`/`), direct course links (`/#/courses/:id`), and Vendor Admin portal (`/#/admin`). Calls backend via [api_client.dart](app/lib/core/api/api_client.dart). |
| **Backend API** | Spring Boot 3.3 (Java 21, Maven) | `backend/` | REST API (`/api/v1/*`), JWT auth (`JwtAuthFilter`), OAuth verification (Google & LINE), course ranking engine, and `@Transactional` enrollment locks. |
| **Database** | MySQL 8.0 (`utf8mb4`, UTC) | `database/` | Persistent storage (Docker on N100 over Tailscale, or local Docker via `make db`). Accessed by Spring Boot over JDBC (`mysql-connector-j` + HikariCP). |
| **Production Edge *(future)*** | Nginx *(not used in local dev)* | — | Reverse proxy on `:80/:443` (HTTPS): serves compiled `flutter build web` on `/` and proxies `/api/*` to Spring Boot `:8080`. |

### Local Dev Architecture (Current)
```text
Dev Laptop (macOS)                               MySQL 8.0 (Docker — N100 Tailscale or Local)
┌────────────────────────────────────┐           ┌───────────────────────────┐
│ Flutter Web / Mobile (app/ :3000)  │           │ MySQL 8.0 Container       │
│  - Public Catalog: /               │           │  - Port 3306              │
│  - Course Link:    /#/courses/:id  │           │  - Volume: mysql_data     │
│  - Admin Portal:   /#/admin        │           │  - Auto-init schema/seed  │
│            │ HTTP REST API (JSON)  │           │                           │
│            ▼                       │ :3306     │                           │
│ Spring Boot 3 API (backend/ :8080) ├──────────>│ (JDBC over TLS)           │
└────────────────────────────────────┘           └───────────────────────────┘
```

### Target Production Architecture (With Nginx)
```text
Senior's Phone / Browser (https://yourdomain.com)
                     │
                     ▼
        [ Nginx (:80 / :443 HTTPS) ]
          ├── /        → static Flutter Web build (`flutter build web`)
          └── /api/*   → reverse proxy to Spring Boot (localhost:8080)
                                        │ (JDBC :3306)
                                        ▼
                                  [ MySQL 8.0 ]
```

### Backend REST API Endpoints (`/api/v1`)
| Controller | Endpoints |
|---|---|
| `HealthController` | `GET /api/v1/health` |
| `AuthController` | `POST /api/v1/auth/google`, `POST /api/v1/auth/line`, `POST /api/v1/auth/dev-login` |
| `MeController` | `POST /api/v1/me/complete-profile`, `GET /api/v1/me/enrollments`, `GET /api/v1/users/{userId}/enrollments` |
| `CourseController` | `GET/POST /api/v1/courses`, `GET/PUT/DELETE /api/v1/courses/{id}`, `POST /api/v1/courses/{id}/verify`, `GET /api/v1/courses/{id}/history`, `PUT /api/v1/courses/{id}/sessions/{sessionId}`, `POST /api/v1/courses/{id}/enroll`, `POST /api/v1/courses/{id}/unenroll`, `GET /api/v1/courses/{id}/roster`, `POST /api/v1/courses/{id}/enrollments/{enrollmentId}/attendance` |

---

## Quick Start (1-Command Local Launcher)

Once **Flutter**, **Java 21 + Maven**, **Tailscale** (connected to the shared N100 DB), and `backend/.env` are in place (or let `make doctor` install them on Mac):

```bash
git clone https://github.com/travislin5/moremore.git senior_course_platform
cd senior_course_platform
# Place the shared backend/.env file inside backend/
make doctor
make dev
```

### Available `make` Commands
| Command | What It Runs |
|---|---|
| `make app` | Start **Frontend only** (`app/`, Flutter Web on `http://localhost:3000`) |
| `make backend` | Start **Backend API only** (`backend/`, Spring Boot on `http://localhost:8080`) |
| `make db` | Start **Local MySQL 8.0** (`database/`, Docker on `:3306`) |
| `make db-stop` | Stop local Docker MySQL |
| `make dev` | Start **Spring Boot + Flutter** together (hot reload + clean exit) |
| `make doctor` | Check tools (and offer Homebrew installs on Mac), `.env` files, and DB connectivity |

---

## Git Branching Workflow

All 3 folders (`app/`, `backend/`, `database/`) live on every branch so anyone can run the full stack locally:

| Branch | Purpose |
|---|---|
| `main` | Integrated, always-working source of truth |
| `frontend` | `app/` UI/UX work — merge into `main` via PR when ready |
| `backend` | `backend/` API work — merge into `main` via PR when ready |
| `database` | `database/` schema & migration SQL — merge into `main` first |

> Tip: Before starting new work on your branch, sync the latest integrated code with `git pull origin main` (or `git merge main`).

---

## How to Clone & Run on Any Laptop (Manual Setup)

### Prerequisites
Install these tools on your laptop (or run `make doctor` on Mac):
1. **Git**
2. **Docker Desktop** *(only needed if running MySQL locally instead of connecting to a shared server)*
3. **Flutter SDK** (`>= 3.22.0`)
4. **Java 21 JDK & Maven** (`brew install --cask temurin@21 && brew install --ignore-dependencies maven`)

---

### Step 1: Clone the Repository
```bash
git clone <YOUR_GITHUB_REPO_URL>
cd senior_course_platform
```

---

### Step 2: Start MySQL 8.0
Choose **Option A** (standalone on your own laptop) or **Option B** (connect to a shared N100/server DB):

#### Option A — Run MySQL locally with Docker Desktop
```bash
cp .env.example database/.env
# Edit database/.env: set MYSQL_ROOT_PASSWORD and DB_PASSWORD
cd database
docker compose up -d
```
`database/schema.sql` and `database/seed.sql` automatically create all tables and sample courses on first boot.
*(To wipe and re-seed from scratch: `docker compose down -v && docker compose up -d`.)*

#### Option B — Connect to a shared remote/LAN MySQL (e.g. N100 via Tailscale)
Skip Docker on your laptop and simply put the shared server IP in `backend/.env` (`DB_HOST`) in Step 3.

---

### Step 3: Configure & Start the Backend (Terminal 1)
```bash
cp backend/.env.example backend/.env
```
Edit `backend/.env`:
- `DB_HOST`: `127.0.0.1` (for local Docker) or your shared MySQL server IP
- `DB_PASSWORD`: must match `database/.env`
- `JWT_SECRET`: any random 32+ character string
- `GOOGLE_CLIENT_ID`: Google OAuth 2.0 Web Client ID (optional if using 1-click Dev Login)
- `LINE_CHANNEL_ID` & `LINE_CHANNEL_SECRET`: from LINE Developers Console (optional)
- `ADMIN_EMAILS`: comma-separated Google emails granted `vendor_admin` access

Run the Spring Boot API:
```bash
cd backend
mvn spring-boot:run
```
Verify it's healthy:
```bash
curl http://localhost:8080/api/v1/health
```

---

### Step 4: Run the Flutter App (Terminal 2)
```bash
cd app
flutter pub get
flutter run -d chrome --web-port 3000
```
- **Why `--web-port 3000`?** Google OAuth (`http://localhost:3000`) and LINE Login (`http://localhost:3000/line-callback.html`) require a fixed callback port.
- **Public Senior Catalog**: `http://localhost:3000/`
- **Admin Dashboard**: `http://localhost:3000/#/admin`
- **Quick Local Testing (no Google/LINE setup needed)**: In debug mode, the Login screen includes a **「一鍵開發登入」** button for both Learners and Admins.

---

## Key Features
- **Public Learner Experience (`/` & `/#/courses/:id`)**: Guest browsing first, sticky search & category pills, smart course ranking (`為您推薦` / `近期開課` / `熱門課程` / `免費優先`), direct course links + **LINE Share**, visual font-size picker (`標準` / `較大` / `最大`), Taiwan `Noto Sans TC` typography, phone-first editorial course detail page, 1-tap enrollment, recurring schedules with start–end dates & holiday skip notices, and 2-tab 「我的課」 (`即將上課` / `歷史紀錄`).
- **Authentication & Taiwan PDPA**: LINE Login + Google Sign-In, strict Enterprise `user_identities` (no silent account merging), 1-time contact profile completion (First/Last Name, Email, Phone), and Taiwan PDPA 第 8 條 consent notice with recorded timestamp & version.
- **Vendor Admin Portal (`/#/admin`)**: Enterprise workflow tabs (`全部` / `待處理` / `進行中` / `草稿` / `已結束 / 封存`), sticky live search & attribute filters, 1-click **`⭐ 精選`** toggle & **`複製連結`**, course upload/edit (single & recurring + per-date holiday skip reasons), 3-way review workflow (`核准發布` / `退回修改` / `退件`), chronological revision history timeline, and numbered sign-up roster with attendance check-in.

---

## Security Hygiene
- **Never commit `.env` files** (`.gitignore` excludes `.env`, `backend/.env`, `database/.env`).
- `app/pubspec.lock` and `backend/pom.xml` are committed for reproducible builds across laptops.
