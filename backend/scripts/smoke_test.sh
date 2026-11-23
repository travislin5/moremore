#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${1:-http://localhost:8080/api/v1}"

echo "==> 1. Health check"
curl -fsS "${BASE_URL}/health"
echo -e "\n"

echo "==> 2. Dev login as vendor_admin"
VENDOR_TOKEN=$(curl -fsS -X POST "${BASE_URL}/auth/dev-login" \
  -H "Content-Type: application/json" \
  -d '{"role":"vendor_admin"}' | python3 -c "import sys,json; print(json.load(sys.stdin)['data']['token'])")
echo "Vendor token acquired."

echo "==> 3. Dev login as senior"
SENIOR_TOKEN=$(curl -fsS -X POST "${BASE_URL}/auth/dev-login" \
  -H "Content-Type: application/json" \
  -d '{"role":"senior"}' | python3 -c "import sys,json; print(json.load(sys.stdin)['data']['token'])")
echo "Senior token acquired."

echo "==> 4. Vendor creates a smoke-test course"
COURSE_ID=$(curl -fsS -X POST "${BASE_URL}/courses" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${VENDOR_TOKEN}" \
  -d '{
    "title": "API 測試課程：樂齡伸展操",
    "description": "這是一堂自動化測試建立的課程。",
    "category": "運動保健",
    "instructorName": "測試老師",
    "locationOrLink": "社區教室 101",
    "isOnline": false,
    "startTime": "2027-01-15T02:00:00Z",
    "endTime": "2027-01-15T03:30:00Z",
    "capacity": 5,
    "status": "published"
  }' | python3 -c "import sys,json; print(json.load(sys.stdin)['data']['id'])")
echo "Created course ID: ${COURSE_ID}"

echo "==> 5. Senior enrolls in the course"
curl -fsS -X POST "${BASE_URL}/courses/${COURSE_ID}/enroll" \
  -H "Authorization: Bearer ${SENIOR_TOKEN}"
echo -e "\n"

echo "==> 6. Vendor views course roster"
curl -fsS "${BASE_URL}/courses/${COURSE_ID}/roster" \
  -H "Authorization: Bearer ${VENDOR_TOKEN}"
echo -e "\n"

echo "==> 7. Senior unenrolls and re-enrolls (verifying re-enrollment edge case)"
curl -fsS -X POST "${BASE_URL}/courses/${COURSE_ID}/unenroll" \
  -H "Authorization: Bearer ${SENIOR_TOKEN}"
echo -e "\n"
curl -fsS -X POST "${BASE_URL}/courses/${COURSE_ID}/enroll" \
  -H "Authorization: Bearer ${SENIOR_TOKEN}"
echo -e "\n"

echo "==> 8. Vendor soft-cancels the smoke-test course"
curl -fsS -X DELETE "${BASE_URL}/courses/${COURSE_ID}" \
  -H "Authorization: Bearer ${VENDOR_TOKEN}"
echo -e "\n"

echo "✅ Smoke test completed successfully!"
