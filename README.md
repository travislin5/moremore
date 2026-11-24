# 樂齡課程平台 MVP (Senior Course Platform)

A lean MVP course registration platform designed for **senior citizens** (Mobile) and a **vendor admin portal** (Web), backed by **Dart Frog** on your dev laptop and **MySQL 8.0** running in Docker on an **Intel N100 Mini PC** over LAN.

---

## Architecture

```
Dev Laptop (macOS / Windows)                     Intel N100 Mini PC (Docker)
┌────────────────────────────────────┐           ┌───────────────────────────┐
│ Flutter Client (app/)              │           │ MySQL 8.0 Container       │
│  - Mobile: Senior Learner (繁體中文) │           │  - Port 3306:3306         │
│  - Web: Vendor Admin + Preview     │           │  - Volume: mysql_data     │
│            │ HTTP REST (:8080)     │           │  - Auto-init schema/seed  │
│            v                       │  LAN:3306 │                           │
│ Dart Frog API (backend/)           ├──────────>│                           │
└────────────────────────────────────┘           └───────────────────────────┘
```

---

## 1. Setup Database on the Intel N100 (Docker)

1. Copy the `database/` folder to your N100 (or clone this repo on the N100).
2. Create `database/.env` from the root template:
   ```bash
   cp .env.example database/.env
   # Edit database/.env and set strong MYSQL_ROOT_PASSWORD and DB_PASSWORD
   ```
3. Start MySQL 8.0:
   ```bash
   cd database
   docker compose up -d
   ```
4. Verify container health and seeded tables:
   ```bash
   docker compose ps
   docker exec -it senior_course_mysql mysql -u"$DB_USER" -p"$DB_PASSWORD" "$DB_NAME" -e "SELECT id, title, enrolled_count, capacity FROM courses;"
   ```
5. Make sure port `3306` is allowed from your local LAN in the N100 firewall (e.g. `sudo ufw allow from 192.168.0.0/16 to any port 3306`).

> **Note**: `schema.sql` and `seed.sql` only run automatically on the **first** startup when `mysql_data` is empty. To reset completely during dev: `docker compose down -v && docker compose up -d`.

---

## 2. Run the Dart Frog Backend (Dev Laptop)

**Prerequisites**: Dart SDK (`>=3.3.0`) and Dart Frog CLI (`dart pub global activate dart_frog_cli`).

1. Configure backend environment:
   ```bash
   cp .env.example backend/.env
   # Edit backend/.env: set DB_HOST to your N100 LAN IP (e.g. 192.168.1.100)
   # and match DB_USER / DB_PASSWORD / DB_NAME with database/.env
   ```
2. Install dependencies and start the server:
   ```bash
   cd backend
   dart pub get
   dart_frog dev
   ```
3. Verify connectivity to N100 MySQL:
   ```bash
   curl http://localhost:8080/api/v1/health
   ```
4. Optional end-to-end API smoke test:
   ```bash
   bash backend/scripts/smoke_test.sh
   ```

---

## 3. Run the Flutter App (Dev Laptop)

**Prerequisites**: Flutter SDK (`>=3.22.0`).

1. On first setup, generate platform runner folders (`ios/`, `android/`, `web/`) without overwriting `lib/` or `pubspec.yaml`:
   ```bash
   cd app
   flutter create . --platforms=ios,android,web --org com.seniorcourse
   flutter pub get
   ```
2. **Run on Chrome Web (Public Senior Catalog `/` & Vendor Admin `/#/admin`)**:
   ```bash
   flutter run -d chrome
   ```
   - Uses `http://localhost:8080` by default.
   - Public Senior Catalog (no login required): `http://localhost:<port>/`
   - Vendor Admin Portal: `http://localhost:<port>/#/admin`
3. **Run Senior Learner App (Android Emulator / iOS Simulator / Physical Phone)**:
   - **Android Emulator** (automatically defaults to `http://10.0.2.2:8080`):
     ```bash
     flutter run
     ```
   - **Physical Phone on Wi-Fi** (pass your dev laptop's LAN IP):
     ```bash
     flutter run --dart-define=API_BASE_URL=http://<YOUR_LAPTOP_LAN_IP>:8080
     ```

---

## 4. API Overview (`/api/v1`)

| Method | Path | Auth | Description |
| --- | --- | --- | --- |
| `GET` | `/api/v1/health` | Public | Verify backend & MySQL connectivity |
| `POST` | `/api/v1/auth/dev-login` | Public | 1-click dev login (`{"role": "user" \| "vendor_admin"}`) |
| `POST` | `/api/v1/auth/google` | Public | Google ID token login |
| `GET` | `/api/v1/courses` | Optional | List courses (`?category=...&includeAll=true`) |
| `GET` | `/api/v1/courses/:id` | Optional | Course detail + quota + caller enrollment status |
| `POST` | `/api/v1/courses` | Vendor | Upload a new course (starts as `pending_review`) |
| `POST` | `/api/v1/courses/:id/verify` | Vendor | Verify & publish a course to the user frontend |
| `PUT` | `/api/v1/courses/:id` | Vendor | Update an existing course |
| `DELETE` | `/api/v1/courses/:id` | Vendor | Soft-cancel a course (`status = 'cancelled'`) |
| `POST` | `/api/v1/courses/:id/enroll` | Auth | Transactional enrollment with row lock |
| `POST` | `/api/v1/courses/:id/unenroll` | Auth | Transactional unenrollment |
| `GET` | `/api/v1/courses/:id/roster` | Vendor | List confirmed enrolled students |
| `GET` | `/api/v1/me/enrollments` | Auth | Current user's enrollments |
| `GET` | `/api/v1/users/:userId/enrollments` | Self/Vendor | Specific user's enrollments |
