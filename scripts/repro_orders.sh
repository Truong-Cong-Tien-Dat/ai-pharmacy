#!/usr/bin/env bash
#
# Tái hiện lỗi POST /api/v1/orders (bước 1 của danh sách lỗi).
#
# Chạy:  ./scripts/repro_orders.sh
#
# Script tự động: bật service, đăng nhập, đưa thuốc vào giỏ, tạo đơn,
# in ra phiên bản MySQL, câu SQL và log backend quanh thời điểm lỗi.

set -uo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

API="${API:-http://127.0.0.1:8081}"
MYSQL_DATABASE="${MYSQL_DATABASE:-}" python3 "$ROOT_DIR/scripts/assert_test_database.py" "$API" || exit 2
PW="$(grep '^MYSQL_PASSWORD=' backend/.env | cut -d= -f2-)"
export MYSQL_PWD="$PW"

echo "════ 1. Phiên bản MySQL"
mysql -u aipharmacy -h 127.0.0.1 -N -B -e \
  "SELECT CONCAT('  ', VERSION());" 2>/dev/null | grep -v Warning

echo "════ 2. Dùng backend test đang chạy"

if ! curl -s --max-time 10 "$API/health" >/dev/null; then
  echo "  Backend test không phản hồi tại $API"
  exit 1
fi
echo "  backend + AI service đang chạy"

echo "════ 3. Đăng nhập"
# Thử lại vài lần: request đầu tiên sau khi khởi động phải mở connection
# MySQL và băm bcrypt nên có thể chậm hơn giới hạn mặc định.
TOKEN=""
for _ in 1 2 3 4 5; do
  TOKEN="$(curl -s --max-time 60 -X POST "$API/api/v1/auth/login" \
    -H 'content-type: application/json' \
    -d '{"email":"user@aipharmacy.vn","password":"Password123"}' \
    | python3 -c \
      "import sys,json; d=json.load(sys.stdin); print(d.get('data',d).get('access_token',''))" 2>/dev/null)"
  [ -n "$TOKEN" ] && break
  sleep 3
done

if [ -z "$TOKEN" ]; then
  echo "  Đăng nhập thất bại"
  exit 1
fi
AUTH="Authorization: Bearer $TOKEN"
echo "  OK"

echo "════ 4. Làm mới giỏ hàng"
# Xoá qua API thay vì SQL: không cần biết user id và không lệ dữ liệu.
curl -s --max-time 30 -X DELETE "$API/api/v1/cart" -H "$AUTH" >/dev/null

curl -s --max-time 40 -X POST "$API/api/v1/cart/items" -H "$AUTH" \
  -H 'content-type: application/json' \
  -d '{"medicine_id":1,"quantity":2}' >/dev/null
curl -s --max-time 40 -X POST "$API/api/v1/cart/items" -H "$AUTH" \
  -H 'content-type: application/json' \
  -d '{"medicine_id":8,"quantity":1}' >/dev/null
echo "  đã thêm 2 mẫu vào giỏ"

echo "════ 5. Gọi POST /api/v1/orders"
LOG_BEFORE="$(wc -l <.logs/api.log 2>/dev/null || echo 0)"

RESULT="$(curl -s --max-time 90 -X POST "$API/api/v1/orders" -H "$AUTH" \
  -H 'content-type: application/json' -d '{}' \
  -w '\n__HTTP__%{http_code}__TIME__%{time_total}')"

echo "$RESULT" | sed -n '1p' | head -c 300
echo
echo "$RESULT" | tail -1 | sed 's/^/  /'

echo "════ 6. Log backend mới sinh (từ dòng $LOG_BEFORE)"
tail -n "+$((LOG_BEFORE + 1))" .logs/api.log 2>/dev/null | grep -v '^$' | head -20

echo "════ 7. Trạng thái đơn hàng trong DB"
mysql -u aipharmacy -h 127.0.0.1 -t ai_pharmacy_test \
  -e "SELECT id, status, total_amount FROM orders ORDER BY id DESC LIMIT 3;" 2>/dev/null

echo "════ 8. Hoàn tất (service test vẫn do người chạy quản lý)"
