# 樂齡學堂 MVP (Senior Course Platform)

A lean course registration platform built for **Taiwan senior citizens (樂齡長輩)** and a **vendor admin portal**, powered by **Flutter** (`app/`), **Dart Frog** (`backend/`), and **MySQL 8.0** (`database/`).

---

## Architecture

```text
Dev Laptop (macOS / Windows)                     MySQL 8.0 (Docker — Local or N100)
┌────────────────────────────────────┐           ┌───────────────────────────┐
│ Flutter Web / Mobile (app/)        │           │ MySQL 8.0 Container       │
│  - Public Catalog: /               │           │  - Port 3306              │
│  - Admin Portal:   /#/admin        │           │  - Volume: mysql_data     │
│            │ HTTP REST (:8080)     │           │  - Auto-init schema/seed  │
│            v                       │ :3306     │                           │
│ Dart Frog API (backend/)           ├──────────>│                           │
└────────────────────────────────────┘           └───────────────────────────┘
```

---

## Quick Start (1-Command Local Launcher)

Once **Flutter**, **Tailscale** (connected to the shared N100 DB), and `backend/.env` are in place:

```bash
git clone https://github.com/travislin5/moremore.git senior_course_platform
cd senior_course_platform
# Place the shared backend/.env file inside backend/
make dev
```

### Available `make` Commands
| Command | What It Runs |
|---|---|
| `make app` | Start **Frontend only** (`app/`, Flutter Web on `http://localhost:3000`) |
| `make backend` | Start **Backend API only** (`backend/`, Dart Frog on `http://localhost:8080`) |
| `make db` | Start **Local MySQL 8.0** (`database/`, Docker on `:3306`) |
| `make db-stop` | Stop local Docker MySQL |
| `make dev` | Start **Backend + Frontend** together (hot reload + clean exit) |
| `make doctor` | Check tools, `.env` files, and database connectivity |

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
Install these 4 tools on your laptop:
1. **Git**
2. **Docker Desktop** *(only needed if running MySQL locally instead of connecting to a shared server)*
3. **Flutter SDK** (`>= 3.22.0`, includes Dart SDK `>= 3.3.0`)
4. **Dart Frog CLI**:
   ```bash
   dart pub global activate dart_frog_cli
   ```
   *(Make sure `~/.pub-cache/bin` is in your `PATH`.)*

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

Install dependencies and run:
```bash
cd backend
dart pub get
dart_frog dev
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
- **Public Learner Experience (`/`)**: Guest browsing first, distinct category tags, visual font-size picker (`標準` / `較大` / `最大`), 1-tap enrollment, recurring seasonal schedules with holiday/skip notices, and 2-tab 「我的課」 (`即將上課` / `歷史紀錄`).
- **Authentication & Taiwan PDPA**: LINE Login + Google Sign-In, strict Enterprise `user_identities` (no silent account merging), 1-time contact profile completion (First/Last Name, Email, Phone), and Taiwan PDPA 第 8 條 consent notice with recorded timestamp & version.
- **Vendor Admin Portal (`/#/admin`)**: Course upload/edit (single & weekly recurring schedules + per-date holiday/skip reasons), 3-way review workflow (`核准發布` / `退回修改` / `退件`), chronological revision history timeline, and numbered sign-up roster with attendance check-in.

---

## Security Hygiene
- **Never commit `.env` files** (`.gitignore` excludes `.env`, `backend/.env`, `database/.env`).
- `pubspec.lock` is committed in both `backend/` and `app/` for reproducible builds across macOS and Windows.
