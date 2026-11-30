#!/usr/bin/env bash
#
# Chạy AI service + Core Backend cùng lúc cho môi trường phát triển.
#
# Lệnh:
#   ./scripts/dev.sh          Chạy cả hai service
#   ./scripts/dev.sh stop     Dừng tất cả
#   ./scripts/dev.sh restart  Khởi động lại
#   ./scripts/dev.sh logs     Xem log (Ctrl+C để thoát)
#   ./scripts/dev.sh status   Kiểm tra trạng thái
#
# Ghi log vào .logs/ để tiện tra cứu.

set -uo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG_DIR="$ROOT_DIR/.logs"
RUN_DIR="$ROOT_DIR/.run"

AI_PORT="${AI_PORT:-8000}"
API_PORT="${API_PORT:-8080}"

mkdir -p "$LOG_DIR" "$RUN_DIR"

# Giữ lại log của lần chạy trước.
#
# Log bị ghi đè mỗi lần khởi động, mà lỗi thường chỉ xuất hiện ở lần chạy đã
# qua. Xoá sạch .logs/ là mất dấu vết ngay lúc cần đọc nhất.
rotate_log() {
  local name="$1"
  [ -f "$LOG_DIR/$name.log" ] && mv -f "$LOG_DIR/$name.log" "$LOG_DIR/$name.log.1"
  return 0
}

# --- Màu sắc khi in ra terminal -------------------------------------------
if [ -t 1 ]; then
  C_RESET=$'\033[0m'; C_GREEN=$'\033[0;32m'
  C_YELLOW=$'\033[0;33m'; C_RED=$'\033[0;31m'; C_DIM=$'\033[0;2m'
else
  C_RESET=""; C_GREEN=""; C_YELLOW=""; C_RED=""; C_DIM=""
fi

log()  { printf '%s[dev]%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn() { printf '%s[dev]%s %s\n' "$C_YELLOW" "$C_RESET" "$*"; }
fail() { printf '%s[dev]%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; exit 1; }

# --- Kiểm tra môi trường ---------------------------------------------------
check_deps() {
  command -v python3 >/dev/null 2>&1 || fail "Thiếu python3"
  command -v dart    >/dev/null 2>&1 || fail "Thiếu dart"

  if ! command -v dart_frog >/dev/null 2>&1; then
    if [ -x "$HOME/.pub-cache/bin/dart_frog" ]; then
      export PATH="$PATH:$HOME/.pub-cache/bin"
    else
      fail "Thiếu dart_frog. Chạy: dart pub global activate dart_frog_cli"
    fi
  fi

  if [ ! -f "$ROOT_DIR/backend/.env" ]; then
    warn "Chưa có backend/.env — copy từ .env.example và chỉnh thông tin MySQL:"
    warn "  cp backend/.env.example backend/.env"
    warn "Hoặc chạy: sudo ./db/setup.sh"
  fi
}

# Cổng đã bị chiếm bởi tiến trình khác?
#
# Nếu cổng đã có, service mới sẽ không khởi động được và lập tức thoát —
# khiến `wait` kết thúc ngay và script tưởng như đã dừng cả hai, rất khó
# đoán. Báo rõ ngay từ đầu.
check_port_free() {
  local port="$1"

  # Không dùng /dev/tcp vì sẽ báo "đã dùng" cả khi chỉ đang lắng nghe.
  # Mẫu cần khớp đúng số cổng: "…:8080" chứ không phải "…:80801".
  if command -v ss >/dev/null 2>&1; then
    if ss -ltn 2>/dev/null | grep -qE "[:.]${port}[[:space:]]"; then
      return 1
    fi
  fi
  return 0
}

report_port_conflict() {
  local port="$1" name="$2"
  warn "Cổng $port đã bị chiếm — $name sẽ không khởi động được."
  warn "Tiến trình đang dùng cổng này:"
  if command -v ss >/dev/null 2>&1; then
    ss -ltnp 2>/dev/null | grep -E "[:.]${port}[[:space:]]" >&2
  fi
  warn "Thường là do một instance cũ còn chạy nền. Dừng rồi thử lại:"
  warn "  pkill -f dart_frog; pkill -f 'uvicorn app.main'"
}

# --- Dừng service ----------------------------------------------------------
stop_one() {
  local name="$1"
  local pidfile="$RUN_DIR/$name.pid"

  [ -f "$pidfile" ] || return 0

  local pid
  pid="$(cat "$pidfile")"

  if [ -z "$pid" ]; then
    rm -f "$pidfile"
    return 0
  fi

  if ! kill -0 "$pid" 2>/dev/null; then
    rm -f "$pidfile"
    return 0
  fi

  # Kiểm tra PID còn thuộc đúng service trước khi giết (mục 7).
  #
  # PID có thể đã bị hệ điều hành cấp lại cho tiến trình khác sau khi service
  # chết. Giết nhầm sẽ dừng một chương trình không liên quan.
  local cmdline
  cmdline="$(ps -p "$pid" -o args= 2>/dev/null)"

  case "$name" in
    ai)  echo "$cmdline" | grep -q "uvicorn" ;;
    api) echo "$cmdline" | grep -qE "dart_frog|server\.dart" ;;
    *)   return 0 ;;
  esac

  if [ $? -ne 0 ]; then
    warn "Bỏ qua pid $pid của $name: tiến trình này không còn là $name."
    warn "  Lệnh thực tế: $cmdline"
    rm -f "$pidfile"
    return 0
  fi

  # Giết cả tiến trình con (uvicorn có tiến trình worker).
  pkill -P "$pid" 2>/dev/null
  kill "$pid" 2>/dev/null

  # Chờ thật sự thoát, tối đa 5 giây, rồi mới ép.
  local tries=5
  while [ $tries -gt 0 ] && kill -0 "$pid" 2>/dev/null; do
    sleep 1
    tries=$((tries - 1))
  done
  if kill -0 "$pid" 2>/dev/null; then
    warn "$name (pid $pid) chưa dừng, ép kết thúc."
    kill -9 "$pid" 2>/dev/null
  fi

  log "Đã dừng $name (pid $pid)"
  rm -f "$pidfile"
}

stop_all() {
  stop_one "ai"
  stop_one "api"
  log "Đã dừng tất cả service."
}

# --- Khởi động -------------------------------------------------------------
start_ai() {
  cd "$ROOT_DIR/ai_service" || return 1

  # Ưu tiên virtualenv nếu có.
  if [ -d ".venv" ]; then
    PYTHON="./.venv/bin/python3"
  else
    PYTHON="python3"
  fi

  "$PYTHON" -c "import fastapi, uvicorn" 2>/dev/null || {
    warn "AI service chưa cài thư viện. Đang chạy: $PYTHON -m pip install -r requirements.txt"
  }

  log "Khởi động AI service trên cổng $AI_PORT..."
  AI_SERVICE_URL="http://127.0.0.1:$AI_PORT" \
  PUBLIC_BASE_URL="${PUBLIC_BASE_URL:-http://localhost:$API_PORT}" \
    "$PYTHON" -m uvicorn app.main:app --host 127.0.0.1 --port "$AI_PORT" \
    >"$LOG_DIR/ai.log" 2>&1 &
  echo $! > "$RUN_DIR/ai.pid"
}

start_api() {
  cd "$ROOT_DIR/backend" || return 1

  # `dart_frog dev` bật chế độ hot-reload nên cần một terminal thật để bật/tắt
  # echo. Chạy không có TTY (nohup, systemd, CI) sẽ làm nó ném
  # "StdinException: Inappropriate ioctl for device" và sập server.
  # Khi đó chạy thẳng file server đã sinh — vẫn phục vụ API bình thường,
  # chỉ mất hot-reload.
  local use_fallback=0
  if [ ! -t 0 ]; then
    if [ -f ".dart_frog/server.dart" ]; then
      use_fallback=1
      warn "Không có terminal — chạy backend không có hot-reload."
    else
      fail "Không có terminal và chưa có .dart_frog/server.dart.
     Chạy ./scripts/dev.sh trong một terminal thật, hoặc chạy
     'dart_frog dev' một lần để sinh file server."
    fi
  fi

  log "Khởi động Core Backend trên cổng $API_PORT..."

  if [ "$use_fallback" = "1" ]; then
    PORT="$API_PORT" \
    AI_SERVICE_URL="http://127.0.0.1:$AI_PORT" \
      dart run .dart_frog/server.dart >"$LOG_DIR/api.log" 2>&1 &
  else
    PORT="$API_PORT" \
    AI_SERVICE_URL="http://127.0.0.1:$AI_PORT" \
      dart_frog dev >"$LOG_DIR/api.log" 2>&1 &
  fi

  echo $! > "$RUN_DIR/api.pid"
}

wait_for_port() {
  local port="$1" name="$2" tries=30

  while [ $tries -gt 0 ]; do
    if (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null; then
      exec 3<&- 2>/dev/null
      return 0
    fi
    sleep 1
    tries=$((tries - 1))
  done

  warn "$name chưa sẵn sàng sau 30 giây. Xem log: $LOG_DIR/"
  return 1
}

# Health check của một service: 1 nếu báo healthy, 0 nếu không.
#
# Chỉ coi là khoẻ khi service TỰ xác nhận. Cổng mở không đủ: uvicorn có thể
# đang lắng nghe trong khi app bên trong đã lỗi.
check_health() {
  local port="$1"
  command -v curl >/dev/null 2>&1 || return 1

  curl -fsS --max-time 5 "http://127.0.0.1:$port/health" 2>/dev/null \
    | python3 -c 'import json,sys; d=json.load(sys.stdin); sys.exit(0 if d.get("data", d).get("status") in ("up", "ok") else 1)' 2>/dev/null
}

# Dừng phần đã khởi động rồi báo lỗi và trả mã thoát khác 0.
abort_start() {
  warn "Dừng các service đã khởi động dở để không để lại tiến trình mồ côi."
  stop_all
  fail "$1"
}

start_all() {
  check_deps
  stop_all
  rotate_log "ai"
  rotate_log "api"

  # Cổng bị chiếm thì dừng ngay. Chỉ cảnh báo rồi chạy tiếp sẽ khiến script
  # báo "khởi động thành công" trong khi service thật sự không chạy (mục 6).
  check_port_free "$AI_PORT" || {
    report_port_conflict "$AI_PORT" "AI service"
    fail "AI service không khởi động được vì cổng $AI_PORT đã bị chiếm."
  }
  check_port_free "$API_PORT" || {
    report_port_conflict "$API_PORT" "Core Backend"
    fail "Core Backend không khởi động được vì cổng $API_PORT đã bị chiếm."
  }

  start_ai || abort_start "Không khởi động được AI service."
  wait_for_port "$AI_PORT" "AI service" \
    || abort_start "AI service không mở cổng $AI_PORT."
  check_health "$AI_PORT" \
    || abort_start "AI service có cổng nhưng /health không báo healthy."

  start_api || abort_start "Không khởi động được Core Backend."
  wait_for_port "$API_PORT" "Core Backend" \
    || abort_start "Core Backend không mở cổng $API_PORT."
  check_health "$API_PORT" \
    || abort_start "Core Backend có cổng nhưng /health không báo healthy."

  echo
  log "Đã khởi động, cả hai service đều khoẻ:"
  printf '  AI service  : %shttp://localhost:%s/health%s\n' "$C_GREEN" "$AI_PORT" "$C_RESET"
  printf '  Backend API : %shttp://localhost:%s/health%s\n' "$C_GREEN" "$API_PORT" "$C_RESET"
  echo
  printf '  Log         : %s.logs/%s\n' "$C_DIM" "$C_RESET"
  echo
  log "Nhấn Ctrl+C để dừng cả hai."
  echo

  # Chỉ khi đang chạy thì mới bắt Ctrl+C để dọn dẹp.
  trap stop_all INT TERM EXIT

  # `wait` trả về khi có tiến trình con kết thúc — tức là một service vừa chết.
  # Không kiểm tra thì script thoát với mã 0, khiến người chạy tưởng cả hai đã
  # dừng có chủ đích.
  wait
  local code=$?

  warn "Một service đã kết thúc (mã thoát $code)."
  warn "Xem log để biết nguyên nhân:"
  warn "  less $LOG_DIR/api.log   hoặc   less $LOG_DIR/ai.log"
  return "$code"
}

# --- Lệnh ------------------------------------------------------------------
show_logs() {
  # Gọi tên file tường minh khi theo dõi, nếu không `tail` in tên đệm.
  tail -f -v "$LOG_DIR/ai.log" "$LOG_DIR/api.log"
}

show_status() {
  local entry name rest port label pid cmdline alive pattern
  for entry in "ai:$AI_PORT:AI service" "api:$API_PORT:Core Backend"; do
    name="${entry%%:*}"
    rest="${entry#*:}"
    port="${rest%%:*}"
    label="${rest#*:}"

    alive=0
    pid=""

    if [ -f "$RUN_DIR/$name.pid" ]; then
      pid="$(cat "$RUN_DIR/$name.pid")"
      if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
        # PID còn sống không chắc là service của mình — PID có thể đã được cấp
        # lại. Xác minh lệnh thực tế trước khi kết luận.
        cmdline="$(ps -p "$pid" -o args= 2>/dev/null)"
        case "$name" in
          ai)  pattern="uvicorn" ;;
          api) pattern="dart_frog|server\.dart" ;;
          *)   pattern="." ;;
        esac
        if echo "$cmdline" | grep -qE "$pattern"; then
          alive=1
        else
          printf '  %-16s %scảnh báo%s pid %s đã bị tái sử dụng\n' \
            "$label" "$C_YELLOW" "$C_RESET" "$pid"
        fi
      fi
    fi

    if [ "$alive" = "1" ]; then
      printf '  %-16s %sđang chạy%s (pid %s, cổng %s)\n' \
        "$label" "$C_GREEN" "$C_RESET" "$pid" "$port"
    else
      printf '  %-16s %sdừng%s (cổng %s)\n' "$label" "$C_RED" "$C_RESET" "$port"
    fi
  done
}

case "${1:-start}" in
  start|"")   start_all ;;
  stop)       stop_all ;;
  restart)    stop_all; sleep 1; start_all ;;
  logs)       show_logs ;;
  status)     show_status ;;
  *)          fail "Lệnh không hợp lệ: $1. Dùng: start | stop | restart | logs | status" ;;
esac
