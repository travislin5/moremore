.PHONY: help app backend db db-stop dev doctor

help:
	@echo ""
	@echo "樂齡學堂 (Senior Course Platform) - 1-Command Launcher"
	@echo "======================================================"
	@echo "  make app      Start Flutter Web frontend (http://localhost:3000)"
	@echo "  make backend  Start Dart Frog API server (http://localhost:8080)"
	@echo "  make db       Start local MySQL 8.0 via Docker (:3306)"
	@echo "  make db-stop  Stop local Docker MySQL"
	@echo "  make dev      Start backend + frontend together (hot reload + clean exit)"
	@echo "  make doctor   Check Flutter, Dart, dart_frog, Docker, .env & DB reachability"
	@echo ""

app:
	@./scripts/run_app.sh

backend:
	@./scripts/run_backend.sh

db:
	@./scripts/run_db.sh

db-stop:
	@cd database && docker compose down

dev:
	@./scripts/run_dev.sh

doctor:
	@./scripts/doctor.sh
