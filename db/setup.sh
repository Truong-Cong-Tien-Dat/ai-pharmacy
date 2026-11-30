#!/usr/bin/env bash
#
# Thiết lập database AI Pharmacy từ đầu (mục 58 – Phase 1).
#
# Chạy:
#   sudo ./db/setup.sh                 # dùng user root qua sudo
#   MYSQL_USER=root MYSQL_PASSWORD=xxx ./db/setup.sh
#
# Script này:
#   1. Tạo database + bảng theo db/schema.sql
#   2. Tạo user ứng dụng riêng (không dùng root cho app — mục 52)
#   3. Nạp dữ liệu mẫu theo db/seed.sql
#   4. Sinh hash mật khẩu thật cho các tài khoản seed
#
# Lưu ý: script này CẦN quyền root MySQL vì tạo database và user mới.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"

# --- Cấu hình ---------------------------------------------------------------
MYSQL_ROOT_USER="${MYSQL_ROOT_USER:-root}"
MYSQL_ROOT_PASSWORD="${MYSQL_ROOT_PASSWORD:-}"

# User ứng dụng mà backend sẽ dùng.
APP_DB_USER="${APP_DB_USER:-aipharmacy}"
APP_DB_NAME="${APP_DB_NAME:-ai_pharmacy}"

# Mật khẩu cho user ứng dụng.
#
# KHÔNG đặt mật khẩu cố định trong script: MySQL mặc định cài plugin
# validate_password, nên mật khẩu kiểu "aipharmacy_dev_password" bị từ chối
# vì chứa từ cấm "password". Nếu người dùng không truyền APP_DB_PASSWORD,
# script tự sinh một mật khẩu ngẫu nhiên đạt chính sách rồi in ra.
APP_DB_PASSWORD="${APP_DB_PASSWORD:-}"

SEED_PASSWORD="${SEED_PASSWORD:-Password123}"

# --- Hàm tiện ích ----------------------------------------------------------
log()  { printf '\033[0;36m[setup]\033[0m %s\n' "$*"; }
ok()   { printf '\033[0;32m  OK\033[0m %s\n' "$*"; }
warn() { printf '\033[0;33m  !\033[0m %s\n' "$*"; }
fail() { printf '\033[0;31m[ERROR]\033[0m %s\n' "$*" >&2; exit 1; }

# Sinh mật khẩu ngẫu nhiên đạt yêu cầu của validate_password:
# >= 12 ký tự, có chữ thường + hoa + số + ký tự đặc biệt, và tránh
# các từ dễ bị chặn (password, admin, root, mysql, aipharmacy).
# Lấy ngẫu nhiên đúng 1 ký tự từ bảng ký tự truyền vào.
# Phải dùng ${table:index:1}; nếu viết $table sẽ chèn CẢ bảng vào.
random_char() {
  local table="$1"
  echo "${table:$((RANDOM % ${#table})):1}"
}

generate_password() {
  local upper='ABCDEFGHJKLMNPQRSTUVWXYZ'   # bỏ I, L, O để tránh nhầm 1/0
  local lower='abcdefghijkmnopqrstuvwxyz'
  local digit='23456789'
  local special='!@#$%^&*?-_=+'
  local pool_all="$upper$lower$digit$special"

  local password=""
  local i

  # Bắt buộc có ít nhất 1 ký tự của mỗi loại (đáp ứng MEDIUM/STRONG).
  password="$(random_char "$upper")$(random_char "$lower")"
  password+="$(random_char "$digit")$(random_char "$special")"

  # Thêm phần ngẫu nhiên cho tới đúng 20 ký tự.
  for ((i = 0; i < 16; i++)); do
    password+="${pool_all:$((RANDOM % ${#pool_all})):1}"
  done

  # Trộn thứ tự để ký tự bắt buộc không luôn nằm ở đầu.
  echo "$password" | fold -w1 | shuf | tr -d '\n'
}

# Kiểm tra mật khẩu có đạt chính sách của MySQL không, để báo lỗi rõ ràng
# thay vì để MySQL trả về thông báo khó hiểu.
validate_password_policy() {
  local password="$1"

  [ "${#password}" -ge 12 ] || return 1
  echo "$password" | grep -q '[a-z]' || return 1
  echo "$password" | grep -q '[A-Z]' || return 1
  echo "$password" | grep -q '[0-9]' || return 1
  echo "$password" | grep -qE '[!@#$%^&*?-_=+]' || return 1

  # Nếu máy đang bật validate_password, kiểm tra từ dừng bị cấm.
  local forbidden
  forbidden="$(root_sql "SELECT @@validate_password.policy;" 2>/dev/null | tail -1)"
  case "$forbidden" in
    MEDIUM|STRONG)
      local lowered
      lowered="$(echo "$password" | tr '[:upper:]' '[:lower:]')"
      for word in password passwd admin root mysql aipharmacy; do
        if echo "$lowered" | grep -q "$word"; then
          warn "Mật khẩu chứa từ '$word' — MySQL (chính sách $forbidden) có thể từ chối."
          return 1
        fi
      done
      # MEDIUM trở lên yêu cầu có chữ hoa, chữ thường, số, ký tự đặc biệt
      # và không có từ trong danh sách cấm (đã kiểm tra ở trên).
      ;;
  esac

  return 0
}

# Chạy một câu lệnh SQL với quyền root.
root_sql() {
  if [ -n "$MYSQL_ROOT_PASSWORD" ]; then
    MYSQL_PWD="$MYSQL_ROOT_PASSWORD" mysql -u "$MYSQL_ROOT_USER" -e "$1"
  elif [ "$MYSQL_ROOT_USER" = "root" ] && [ "$(id -u)" -ne 0 ]; then
    # Không có mật khẩu và không phải root -> dùng sudo.
    sudo mysql -u "$MYSQL_ROOT_USER" -e "$1"
  else
    mysql -u "$MYSQL_ROOT_USER" -e "$1"
  fi
}

# Nạp file SQL với quyền root.
root_sql_file() {
  local file="$1"
  [ -f "$file" ] || fail "Không tìm thấy file: $file"

  if [ -n "$MYSQL_ROOT_PASSWORD" ]; then
    MYSQL_PWD="$MYSQL_ROOT_PASSWORD" mysql -u "$MYSQL_ROOT_USER" < "$file"
  elif [ "$MYSQL_ROOT_USER" = "root" ] && [ "$(id -u)" -ne 0 ]; then
    sudo mysql -u "$MYSQL_ROOT_USER" < "$file"
  else
    mysql -u "$MYSQL_ROOT_USER" < "$file"
  fi
}

# --- Kiểm tra khóa ngoại trong seed.sql ------------------------------------
#
# Đọc các khối INSERT của seed.sql, so tập id được khai báo với tập id
# được tham chiếu, để bắt lỗi kiểu "trỏ tới id không tồn tại" trước khi
# nạp vào MySQL (lỗi FK chỉ hiện giữa lúc nạp, rất khó đoán).
check_seed_foreign_keys() {
  local seed_file="$1"
  local output

  output="$(
    SCRIPT_TO_CHECK="$seed_file" python3 <<'PY'
import os
import re
import sys

sql = open(os.environ['SCRIPT_TO_CHECK'], encoding='utf-8').read()

blocks = re.findall(r'INSERT INTO (\w+)\s*\(([^)]*)\)\s*VALUES(.*?);', sql, re.S)

declared = {}
foreign_values = {}

for table, cols, body in blocks:
    colnames = [c.strip() for c in cols.split(',')]

    # Tách từng hàng VALUES (...) chỉ ở cấp ngoài cùng.
    rows, depth, cur = [], 0, ''
    for ch in body:
        if ch == '(':
            depth += 1
            if depth == 1:
                cur = ''
                continue
        elif ch == ')':
            depth -= 1
            if depth == 0:
                rows.append(cur)
                continue
        if depth >= 1:
            cur += ch

    ids = set()
    for row in rows:
        parts = [
            p.strip().strip("'")
            for p in re.split(r",(?=(?:[^']*'[^']*')*[^']*$)", row)
        ]
        if len(parts) != len(colnames):
            continue
        record = dict(zip(colnames, parts))
        if record.get('id', '').isdigit():
            ids.add(int(record['id']))
        # Gom các cột tham chiếu sang bảng khác.
        for column, target in (
            ('user_id', 'users'),
            ('role_id', 'roles'),
            ('medicine_id', 'medicines'),
            ('category_id', 'medicine_categories'),
        ):
            if record.get(column, '').isdigit():
                foreign_values.setdefault((table, column, target), set()).add(
                    int(record[column])
                )
    declared[table] = ids

problems = []
for (table, column, target), values in sorted(foreign_values.items()):
    have = declared.get(target, set())
    missing = sorted(values - have)
    if missing:
        problems.append(
            f'{table}.{column} trỏ tới {target}.id = {missing} '
            f'nhưng {target} chỉ có id {sorted(have)}'
        )

for problem in problems:
    print('  ! ' + problem)
sys.exit(1 if problems else 0)
PY
  )"

  local status=$?

  if [ $status -ne 0 ]; then
    printf '%s\n' "$output" >&2
    return 1
  fi

  return 0
}

# --- Kiểm tra môi trường ---------------------------------------------------
log "Kiểm tra môi trường..."

command -v mysql >/dev/null 2>&1 || fail "Không tìm thấy lệnh mysql. Cài MySQL server trước đã."
command -v dart   >/dev/null 2>&1 || fail "Không tìm thấy lệnh dart. Cài Dart SDK trước đã."

# Lưu đường dẫn tuyệt đối của dart.
#
# Sau này có bước chạy `sudo -u <user>` để không chạy Dart bằng root. Khi đó
# sudo dùng secure_path và `bash -c` không nạp .bashrc, nên `dart` sẽ không có
# trong PATH -> "dart: command not found". Truyền đường dẫn tuyệt đối để
# không phụ thuộc PATH.
DART_BIN="$(command -v dart)"

if ! mysqladmin status >/dev/null 2>&1 \
   && ! (mysql -u "$MYSQL_ROOT_USER" -e "SELECT 1" >/dev/null 2>&1); then
  fail "MySQL server không phản hồi. Hãy khởi động: sudo systemctl start mysql"
fi
ok "MySQL server sẵn sàng"
ok "Dart SDK sẵn sàng"

# --- Bước 1: schema ---------------------------------------------------------
log "Bước 1/4: Tạo database và bảng..."

# Xoá database cũ trước khi tạo lại.
#
# `CREATE TABLE IF NOT EXISTS` GIỮ NGUYÊN dữ liệu cũ, khiến seed.sql không còn
# là nguồn sự thật duy nhất: id trùng với bản ghi cũ sẽ kích hoạt
# ON DUPLICATE KEY UPDATE và làm lệch dữ liệu, rồi hỏng khóa ngoại.
# Thả rồi tạo lại giúp mỗi lần chạy cho kết quả giống hệt nhau.
#
# Đây là script thiết lập môi trường dev, nên xoá là hành vi mong muốn.
# Nếu cần GIỮ dữ liệu thật, chạy với: KEEP_DATA=1 sudo -E ./db/setup.sh
if [ "${KEEP_DATA:-0}" = "1" ]; then
  warn "KEEP_DATA=1 — giữ nguyên dữ liệu cũ."
  warn "Chỉ tạo bảng còn thiếu; dữ liệu cũ không khớp seed.sql có thể gây lỗi."
  root_sql_file "$SCRIPT_DIR/schema.sql"
else
  existing="$(root_sql \
    "SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name='${APP_DB_NAME}';" \
    | tail -1)"

  if [ "$existing" = "1" ]; then
    log "Database '$APP_DB_NAME' đã tồn tại — xoá và tạo lại cho dữ liệu sạch."
    # SET FOREIGN_KEY_CHECKS tắt để DROP không vướng ràng buộc giữa bảng.
    root_sql "SET FOREIGN_KEY_CHECKS = 0;
              DROP DATABASE IF EXISTS \`${APP_DB_NAME}\`;
              SET FOREIGN_KEY_CHECKS = 1;"
  fi

  root_sql_file "$SCRIPT_DIR/schema.sql"
  ok "Database sẵn sàng: $APP_DB_NAME"
fi

# --- Bước 2: user ứng dụng -------------------------------------------------
log "Bước 2/4: Tạo user ứng dụng '$APP_DB_USER'..."

# Nếu người dùng không cung cấp, tự sinh mật khẩu đạt chính sách.
if [ -z "$APP_DB_PASSWORD" ]; then
  while :; do
    APP_DB_PASSWORD="$(generate_password)"
    if validate_password_policy "$APP_DB_PASSWORD"; then
      break
    fi
    warn "Sinh lại mật khẩu..."
  done
  ok "Đã sinh mật khẩu ngẫu nhiên cho user '$APP_DB_USER'"
else
  if ! validate_password_policy "$APP_DB_PASSWORD"; then
    fail "APP_DB_PASSWORD không đạt chính sách mật khẩu của MySQL.
     Yêu cầu: >= 12 ký tự, có chữ hoa + chữ thường + số + ký tự đặc biệt,
     và không chứa các từ cấm như 'password', 'admin', 'root'.
     Bỏ trống APP_DB_PASSWORD để script tự sinh mật khẩu hợp lệ."
  fi
fi

# Ứng dụng chỉ cần quyền trên database của nó, không cần quyền root.
# `ALTER USER` sau `CREATE USER` để chắc chắn mật khẩu được đặt lại khi
# user đã tồn tại từ lần chạy trước.
if ! root_sql "
  CREATE USER IF NOT EXISTS '${APP_DB_USER}'@'localhost'
    IDENTIFIED BY '${APP_DB_PASSWORD}';
  CREATE USER IF NOT EXISTS '${APP_DB_USER}'@'127.0.0.1'
    IDENTIFIED BY '${APP_DB_PASSWORD}';
  ALTER USER '${APP_DB_USER}'@'localhost'
    IDENTIFIED BY '${APP_DB_PASSWORD}';
  ALTER USER '${APP_DB_USER}'@'127.0.0.1'
    IDENTIFIED BY '${APP_DB_PASSWORD}';
  GRANT ALL PRIVILEGES ON \`${APP_DB_NAME}\`.* TO '${APP_DB_USER}'@'localhost';
  GRANT ALL PRIVILEGES ON \`${APP_DB_NAME}\`.* TO '${APP_DB_USER}'@'127.0.0.1';
  FLUSH PRIVILEGES;
"; then
  fail "MySQL từ chối tạo user '$APP_DB_USER'.
     Thường do plugin validate_password.
     Chạy lệnh sau để xem chính sách hiện tại:
       sudo mysql -e \"SELECT @@validate_password.policy;\"
     Rồi đặt mật khẩu thủ công:
       APP_DB_PASSWORD='<mật-khẩu-mạnh>' sudo -E ./db/setup.sh"
fi
ok "User '$APP_DB_USER' đã có quyền trên '$APP_DB_NAME'"

# --- Bước 3: dữ liệu mẫu ---------------------------------------------------
log "Bước 3/4: Nạp dữ liệu mẫu (thuốc, danh mục, tồn kho)..."

# Kiểm tra khóa ngoại trong seed.sql TRƯỚC khi nạp.
#
# Lỗi "Cannot add or update a child row: a foreign key constraint fails" chỉ
# hiện ra giữa lúc nạp, khó đoán nguyên nhân. Kiểm tra trước giúp báo lỗi
# rõ ràng ngay từ đầu.
if ! check_seed_foreign_keys "$SCRIPT_DIR/seed.sql"; then
  fail "seed.sql có khóa ngoại không khớp (xem thông báo �� trên)."
fi

if ! root_sql_file "$SCRIPT_DIR/seed.sql"; then
  fail "Nạp dữ liệu mẫu thất bại. Xem thông báo lỗi của MySQL ở trên."
fi
ok "Đã nạp dữ liệu mẫu"

# Kiểm chứng dữ liệu nạp đúng, để lần chạy sau thấy ngay nếu có vấn đề.
verify_seed() {
  local result
  result="$(MYSQL_PWD="$APP_DB_PASSWORD" mysql \
    -u "$APP_DB_USER" -h 127.0.0.1 -N -B "$APP_DB_NAME" -e "
      SELECT CONCAT(
        (SELECT COUNT(*) FROM users), '|',
        (SELECT COUNT(*) FROM medicine_categories), '|',
        (SELECT COUNT(*) FROM medicines), '|',
        (SELECT COUNT(*) FROM inventory), '|',
        (SELECT COUNT(*) FROM carts)
      );" 2>/dev/null)"

  if [ -z "$result" ]; then
    warn "Không đọc được dữ liệu để kiểm chứng."
    return 0
  fi

  local users categories medicines inventory carts
  IFS='|' read -r users categories medicines inventory carts <<< "$result"

  ok "Kiểm chứng: $users user, $categories danh mục, $medicines thuốc, $inventory bản ghi tồn kho"

  # users phải có đúng 3 tài khoản seed và đủ 3 id.
  local user_count
  user_count="$(MYSQL_PWD="$APP_DB_PASSWORD" mysql \
    -u "$APP_DB_USER" -h 127.0.0.1 -N -B "$APP_DB_NAME" \
    -e "SELECT COUNT(*) FROM users WHERE id IN (1,2,3);" 2>/dev/null)"

  if [ "$user_count" != "3" ]; then
    fail "Chỉ tìm thấy $user_count/3 tài khoản seed (id 1,2,3).
     Dữ liệu cũ có thể đang sót lại. Chạy lại KHÔNG kèm KEEP_DATA:
       sudo ./db/setup.sh"
  fi
  ok "Đủ 3 tài khoản seed (admin, pharmacist, khách hàng)"
}

verify_seed

# --- Bước 4: hash mật khẩu thật -------------------------------------------
log "Bước 4/4: Sinh hash mật khẩu cho tài khoản seed..."
# Chạy dart với quyền user thật: chạy dưới root sẽ in cảnh báo
# "You appear to be trying to run flutter as root" và có thể ghi file cache
# thuộc root, gây lỗi quyền ở lần chạy sau.
GEN_OUTPUT=""
GEN_STATUS=0
if [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != "root" ]; then
  GEN_OUTPUT="$(
    sudo -u "$SUDO_USER" -H bash -c \
      "cd '$ROOT_DIR/backend' && '$DART_BIN' run tool/generate_password_hash.dart '$SEED_PASSWORD'" \
      2>&1
  )" || GEN_STATUS=$?
else
  GEN_OUTPUT="$(
    cd "$ROOT_DIR/backend" &&
      "$DART_BIN" run tool/generate_password_hash.dart "$SEED_PASSWORD" 2>&1
  )" || GEN_STATUS=$?
fi

if [ $GEN_STATUS -ne 0 ]; then
  fail "Lệnh sinh hash mật khẩu thất bại:
$GEN_OUTPUT

     Thử chạy thủ công:
       cd '$ROOT_DIR/backend'
       '$DART_BIN' run tool/generate_password_hash.dart '$SEED_PASSWORD'"
fi
ok "Đã sinh hash mật khẩu"
root_sql_file "$SCRIPT_DIR/seed_passwords.sql"
ok "Hash mật khẩu đã được nạp"

# --- Tạo file .env cho backend --------------------------------------------
ENV_FILE="$ROOT_DIR/backend/.env"
if [ -f "$ENV_FILE" ]; then
  log "File backend/.env đã tồn tại — cập nhật thông tin kết nối DB."
else
  log "Tạo backend/.env từ .env.example..."
  cp "$ROOT_DIR/backend/.env.example" "$ENV_FILE"
fi

# File .env chứa mật khẩu DB nên phải hạn chế quyền đọc.
# Nhưng script chạy bằng sudo nên file sẽ thuộc root; nếu không trả quyền sở
# hữu, user đang chạy backend sẽ không đọc được và mọi request sẽ báo lỗi
# kết nối — dù backend hoàn toàn ổn.
chmod 600 "$ENV_FILE"
if [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != "root" ]; then
  chown "$SUDO_USER" "$ENV_FILE" 2>/dev/null || true
fi

# Ghi một biến vào file .env.
#
# Cố tình KHÔNG dùng sed: mật khẩu sinh ra chứa ký tự đặc biệt (`$`, `&`,
# `\`, `|`) mà sed diễn giải theo cú pháp riêng của nó, dễ làm hỏng giá trị.
# Cách dưới đây ghi nguyên văn, không cần escape gì cả.
set_env() {
  local key="$1" value="$2"
  local tmp line found=0

  tmp="$(mktemp)"

  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      "$key="*)
        printf '%s=%s\n' "$key" "$value" >> "$tmp"
        found=1
        ;;
      *)
        printf '%s\n' "$line" >> "$tmp"
        ;;
    esac
  done < "$ENV_FILE"

  # Biến chưa tồn tại trong file -> thêm vào cuối.
  if [ "$found" -eq 0 ]; then
    printf '%s=%s\n' "$key" "$value" >> "$tmp"
  fi

  mv "$tmp" "$ENV_FILE"
}

set_env MYSQL_HOST "${MYSQL_HOST:-127.0.0.1}"
set_env MYSQL_PORT "${MYSQL_PORT:-3306}"
set_env MYSQL_USER "$APP_DB_USER"
set_env MYSQL_PASSWORD "$APP_DB_PASSWORD"
set_env MYSQL_DATABASE "$APP_DB_NAME"
ok "Đã cập nhật $ENV_FILE"

# Đặt quyền SAU khi ghi xong.
#
# set_env dùng mktemp + mv nên file mới luôn thuộc user đang chạy script
# (root khi dùng sudo). Phải chown ở đây, không làm bên trong set_env,
# nếu không lệnh chown sẽ bị mv ghi đè và mất tác dụng.
TARGET_USER="${SUDO_USER:-}"
if [ -n "$TARGET_USER" ] && [ "$TARGET_USER" != "root" ]; then
  chown "$TARGET_USER" "$ENV_FILE" 2>/dev/null \
    || warn "Không chuyển được quyền sở hữu .env cho '$TARGET_USER'."
fi
chmod 600 "$ENV_FILE"

# Chắc chắn user thực sự đang chạy backend đọc được file vừa ghi.
if [ "$(stat -c '%U' "$ENV_FILE")" != "$TARGET_USER" ] \
   && [ "$(stat -c '%U' "$ENV_FILE")" != "$(id -un)" ]; then
  fail "File .env thuộc user '$(stat -c '%U' "$ENV_FILE")' nhưng backend chạy với '$TARGET_USER'.
     Backend sẽ không đọc được cấu hình và mọi request sẽ báo lỗi kết nối.
     Sửa bằng:
       sudo chown $TARGET_USER $ENV_FILE"
fi
ok "User '$TARGET_USER' đọc được $(basename "$ENV_FILE")"

# --- Kiểm tra kết nối bằng đúng user ứng dụng -----------------------------
# Bước này bắt lỗi sớm: nếu sai mật khẩu hoặc thiếu quyền GRANT,
# backend sẽ báo lỗi mơ hồ khó chẩn đoán khi chạy.
if MYSQL_PWD="$APP_DB_PASSWORD" mysql \
    -u "$APP_DB_USER" -h 127.0.0.1 \
    -e "USE \`${APP_DB_NAME}\`; SELECT COUNT(*) AS tables_count FROM information_schema.tables WHERE table_schema = '${APP_DB_NAME}';" \
    >/dev/null 2>&1; then
  ok "User '$APP_DB_USER' đăng nhập được và thấy database '$APP_DB_NAME'"
else
  warn "Không đăng nhập được bằng user '$APP_DB_USER'. Backend có thể báo lỗi khi chạy."
  warn "Thử kiểm tra thủ công:"
  warn "  mysql -u $APP_DB_USER -p -h 127.0.0.1 $APP_DB_NAME"
fi

# --- Tổng kết --------------------------------------------------------------
cat <<EOF

$(printf '\033[0;32m')Setup database hoàn tất.$(printf '\033[0m')

  Database : ${APP_DB_NAME}
  User     : ${APP_DB_USER}
  Password : ${APP_DB_PASSWORD}

Tài khoản mẫu (mật khẩu: ${SEED_PASSWORD}):
  - admin@aipharmacy.vn       Quản trị viên
  - pharmacist@aipharmacy.vn Dược sĩ
  - user@aipharmacy.vn        Khách hàng

Bước tiếp theo:
  1. Chạy cả hai service:
       ./scripts/dev.sh

  2. Kiểm tra backend đã kết nối được DB:
       curl http://localhost:8080/health

  3. Chạy app:
       cd app && flutter run

EOF