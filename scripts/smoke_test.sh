#!/usr/bin/env bash
#
# Kiểm thử tích hợp luồng chính (mục 13 của danh sách lỗi).
#
# Chạy:  ./scripts/smoke_test.sh
#
# Bao phủ: đăng nhập, xem thuốc, giỏ hàng, tạo đơn, thanh toán, chống thanh
# toán hai lần, thiếu kho, token không hợp lệ, và AI service.

set -uo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

API="${API:-http://127.0.0.1:8080}"
EMAIL="${EMAIL:-user@aipharmacy.vn}"
PASSWORD="${PASSWORD:-Password123}"

# Fail before login/cart/order writes if the backend or SQL client targets the
# main database. The backend reports SELECT DATABASE(), not just its env file.
if ! MYSQL_DATABASE="${MYSQL_DATABASE:-}" python3 "$ROOT_DIR/scripts/assert_test_database.py" "$API"; then
  echo "  Smoke test bị chặn: chỉ chạy trên ai_pharmacy_test." >&2
  exit 2
fi

PASS=0
FAIL=0

ok() { printf '  \033[32mĐẠT\033[0m  %s\n' "$1"; PASS=$((PASS + 1)); }
no() { printf '  \033[31mLỖI\033[0m  %s\n' "$1"; FAIL=$((FAIL + 1)); }

check() { # check <mô tả> <điều kiện đúng> <thực tế>
  if [ "$2" = "$3" ]; then ok "$1"; else no "$1 (cần '$2', thực tế '$3')"; fi
}

# Đọc một trường theo đường dẫn chấm, ví dụ "data.total_items" hoặc
# "meta.total".
#
# Không tự bóc "data": `meta` nằm cạnh `data` trong envelope chứ không nằm
# trong nó, nên đường dẫn phải ghi rõ từ đầu.
jget() {
  python3 -c '
import sys, json
try:
    data = json.load(sys.stdin)
except Exception:
    print("")
    sys.exit()
for key in sys.argv[1].split("."):
    if data is None:
        break
    data = data[int(key)] if isinstance(data, list) else data.get(key)
print("" if data is None else data)
' "$1" 2>/dev/null
}

# Đọc mã lỗi trong envelope lỗi.
jerr() {
  python3 -c '
import sys, json
try:
    print(json.load(sys.stdin).get("error", {}).get("code", ""))
except Exception:
    print("")
' 2>/dev/null
}

echo "════ Kiểm tra dịch vụ"
if ! curl -s --max-time 10 "$API/health" >/dev/null; then
  echo "  Không gọi được $API/health. Hãy chạy ./scripts/dev.sh trước."
  exit 1
fi
HEALTH="$(curl -s --max-time 20 "$API/health")"
check "health = ok" "ok" "$(echo "$HEALTH" | jget data.status)"
check "mysql = up" "up" "$(echo "$HEALTH" | jget data.dependencies.mysql.status)"

echo "════ Đăng nhập"
LOGIN="$(curl -s --max-time 60 -X POST "$API/api/v1/auth/login" \
  -H 'content-type: application/json' \
  -d "{\"email\":\"$EMAIL\",\"password\":\"$PASSWORD\"}")"
TOKEN="$(echo "$LOGIN" | python3 -c \
  "import sys,json;d=json.load(sys.stdin);print(d.get('data',d).get('access_token',''))" 2>/dev/null)"

if [ -z "$TOKEN" ]; then
  no "đăng nhập thành công"
  echo "$LOGIN" | head -c 200
  exit 1
fi
ok "đăng nhập, nhận được access token"
AUTH="Authorization: Bearer $TOKEN"

echo "════ Danh mục và thuốc"
MEDS="$(curl -s --max-time 30 "$API/api/v1/medicines?limit=5")"
check "danh sách thuốc trả về dữ liệu" "5" "$(echo "$MEDS" | jget meta.limit)"
TOTAL="$(echo "$MEDS" | jget meta.total)"
[ "${TOTAL:-0}" -gt 0 ] && ok "còn hàng trong kho ($TOTAL thuốc)" || no "danh sách thuốc rỗng"

SEARCH="$(curl -s --max-time 30 "$API/api/v1/medicines?search=paracetamol")"
FOUND="$(echo "$SEARCH" | jget meta.total)"
[ "${FOUND:-0}" -gt 0 ] && ok "tìm kiếm 'paracetamol' ra $FOUND kết quả" \
  || no "tìm kiếm không ra kết quả"

# image_url NULL phải ra null, không phải chuỗi rỗng hay lỗi kiểu.
NULLURL="$(curl -s --max-time 30 "$API/api/v1/medicines?limit=30" \
  | python3 -c "
import sys,json
d=json.load(sys.stdin)['data']
bad=[m for m in d if not isinstance(m.get('image_url'),(str,type(None)))]
print('ok' if not bad else f'{len(bad)} dong sai kieu')" 2>/dev/null)"
check "cột NULL đúng kiểu" "ok" "$NULLURL"

echo "════ Giỏ hàng"
CART="$(curl -s --max-time 30 -X DELETE "$API/api/v1/cart" -H "$AUTH")"
QTY_MED="$(curl -s --max-time 30 "$API/api/v1/medicines?search=paracetamol" | jget data.0.id)"
STOCK_BEFORE="$(curl -s --max-time 30 "$API/api/v1/medicines/$QTY_MED" | jget data.stock)"
ADD="$(curl -s --max-time 30 -X POST "$API/api/v1/cart/items" -H "$AUTH" \
  -H 'content-type: application/json' -d "{\"medicine_id\":$QTY_MED,\"quantity\":2}")"
ITEMS="$(echo "$ADD" | jget data.total_items)"
check "thêm vào giỏ" "2" "$ITEMS"

echo "════ Tạo đơn"
ORDER="$(curl -s --max-time 60 -X POST "$API/api/v1/orders" -H "$AUTH" \
  -H 'content-type: application/json' -d '{}')"
OID="$(echo "$ORDER" | jget data.id)"
ONO="$(echo "$ORDER" | jget data.order_no)"
if [ -n "$OID" ]; then ok "tạo đơn $ONO"; else no "tạo đơn: $(echo "$ORDER" | head -c 160)"; fi

STATUS="$(echo "$ORDER" | jget data.status)"
check "đơn chờ thanh toán" "PENDING_PAYMENT" "$STATUS"

# Giỏ phải được xoá sau khi tạo đơn.
CART2="$(curl -s --max-time 30 "$API/api/v1/cart" -H "$AUTH")"
check "giỏ đã trống sau khi đặt đơn" "0" "$(echo "$CART2" | jget data.total_items)"

echo "════ Thanh toán"
PAY="$(curl -s --max-time 60 -X POST "$API/api/v1/orders/$OID/pay" -H "$AUTH" \
  -H 'content-type: application/json' -d '{}')"
check "thanh toán thành công" "PAID" "$(echo "$PAY" | jget data.order.status)"
TXCODE="$(echo "$PAY" | jget data.payment.transaction_code)"
[ -n "$TXCODE" ] && ok "có mã giao dịch $TXCODE" || no "thiếu mã giao dịch"

echo "════ Chống thanh toán hai lần (mục 5)"
for attempt in 2 3; do
  CODE="$(curl -s --max-time 60 -X POST "$API/api/v1/orders/$OID/pay" -H "$AUTH" \
    -H 'content-type: application/json' -d '{}' | jerr)"
  check "lần thanh toán $attempt bị từ chối" "ALREADY_PAID" "$CODE"
done

# Kho phải trừ đúng một lần (2 sản phẩm), dù đã thử thanh toán 3 lần.
STOCK_NOW="$(curl -s --max-time 30 "$API/api/v1/medicines/$QTY_MED" | jget data.stock)"
check "tồn kho giảm đúng 2 (không trừ trùng)" \
  "$((STOCK_BEFORE - 2))" "$STOCK_NOW"
check "đơn vẫn ở trạng thái PAID" "PAID" \
  "$(curl -s --max-time 30 "$API/api/v1/orders/$OID" -H "$AUTH" | jget data.status)"

echo "════ Xác thực"
CODE="$(curl -s --max-time 30 "$API/api/v1/cart" \
  -H 'Authorization: Bearer token-sai' | jerr)"
check "token sai bị từ chối" "INVALID_TOKEN" "$CODE"

echo "════ Thiếu kho (mục 49)"
# Chọn thuốc tồn kho thấp nhất rồi đặt nhiều hơn số còn lại.
# Không dùng số lượng cực lớn vì API chặn quantity > 999 ở tầng validate.
LOW="$(curl -s --max-time 30 "$API/api/v1/medicines?limit=100" | python3 -c '
import sys, json
low = min(json.load(sys.stdin)["data"], key=lambda m: m["stock"])
print(low["id"], low["stock"], low["name"])
' 2>/dev/null)"
LOW_ID="${LOW%% *}"
REST="${LOW#* }"
LOW_STOCK="${REST%% *}"

# Giỏ phải trả đúng mã lỗi kèm số lượng yêu cầu / số lượng còn lại.
OVER="$(curl -s --max-time 30 -X POST "$API/api/v1/cart/items" -H "$AUTH" \
  -H 'content-type: application/json' \
  -d "{\"medicine_id\":$LOW_ID,\"quantity\":$((LOW_STOCK + 2))}")"
check "thêm quá tồn kho bị chặn (cần $((LOW_STOCK + 2)), có $LOW_STOCK)" \
  "INSUFFICIENT_STOCK" "$(echo "$OVER" | jerr)"
check "lỗi kèm số liệu yêu cầu/còn lại" \
  "$LOW_STOCK" "$(echo "$OVER" | jget error.details.available)"
check "số lượng yêu cầu đúng" \
  "$((LOW_STOCK + 2))" "$(echo "$OVER" | jget error.details.requested)"

# Giỏ phải giữ nguyên: mục bị từ chối không được nhét vào.
CART_AFTER="$(curl -s --max-time 30 "$API/api/v1/cart" -H "$AUTH" | jget data.total_items)"
check "mục bị từ chối không vào giỏ" "0" "$CART_AFTER"

# Trường hợp thiếu kho LÚC TẠO ĐƠN là lớp phòng thủ thứ hai, chỉ xảy ra khi
# kho bị giảm giữa lúc thêm giỏ và lúc đặt. API hiện chưa có endpoint sửa kho
# nên smoke test không mô phỏng được tình huống này.

echo "════ AI service"
AISTATUS="$(curl -s --max-time 20 http://127.0.0.1:8000/health \
  | python3 -c "import sys,json;print(json.load(sys.stdin).get('status',''))" 2>/dev/null)"
[ -n "$AISTATUS" ] && ok "AI service phản hồi (status=$AISTATUS)" \
  || no "AI service không phản hồi"

echo
echo "════════════════════════════════"
printf '  ĐẠT: %d   LỖI: %d\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ] || exit 1
