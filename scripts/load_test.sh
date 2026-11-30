#!/usr/bin/env bash
#
# Đo độ trễ và tải DB (mục 12, bước đầu: đo trước khi tối ưu).
#
# Chạy:  ./scripts/load_test.sh [số request đồng thời]
#
# Mục đích: biết hàng đợi tuần tự toàn cục có phải nút thắt không, trước khi
# quyết định có đổi sang connection pool hay không.

set -uo pipefail

API="${API:-http://127.0.0.1:8080}"
CONCURRENCY="${1:-10}"
ROUNDS="${ROUNDS:-20}"

TOKEN="$(curl -s --max-time 60 -X POST "$API/api/v1/auth/login" \
  -H 'content-type: application/json' \
  -d '{"email":"user@aipharmacy.vn","password":"Password123"}' \
  | python3 -c "import sys,json;d=json.load(sys.stdin);print(d.get('data',d).get('access_token',''))" 2>/dev/null)"

if [ -z "$TOKEN" ]; then
  echo "Không đăng nhập được. Service đang chạy?"
  exit 1
fi

export API TOKEN CONCURRENCY ROUNDS

python3 - <<'PY'
import concurrent.futures
import os
import statistics
import time
import urllib.request

API = os.environ["API"]
TOKEN = os.environ["TOKEN"]
CONCURRENCY = int(os.environ["CONCURRENCY"])
ROUNDS = int(os.environ["ROUNDS"])

TOTAL = CONCURRENCY * ROUNDS


def _get(path: str) -> float:
    request = urllib.request.Request(
        f"{API}{path}", headers={"Authorization": f"Bearer {TOKEN}"}
    )
    started = time.perf_counter()
    with urllib.request.urlopen(request, timeout=60) as response:
        response.read()
    return time.perf_counter() - started


def _job(_index: int) -> float:
    # Xen kẽ truy vấn đọc nặng và nhẹ: đọc danh sách thuốc (nhiều JOIN) và
    # xem giỏ (nhiều truy vấn nhỏ). Như vậy đo được cả chi phí mỗi câu lệnh
    # lẫn ảnh hưởng khi các loại truy vấn chen nhau trong hàng đợi.
    if _index % 2:
        return _get("/api/v1/medicines?limit=20")
    return _get("/api/v1/cart")


print(f"Đang gửi {TOTAL} request, mỗi lần {CONCURRENCY} request đồng thời "
      f"({ROUNDS} vòng)...")
started = time.perf_counter()
errors = 0
latencies: list[float] = []

with concurrent.futures.ThreadPoolExecutor(max_workers=CONCURRENCY) as pool:
    for index, latency in enumerate(pool.map(_job, range(TOTAL)), 1):
        latencies.append(latency)
        if index % 20 == 0:
            print(f"  {index}/{TOTAL}")

wall = time.perf_counter() - started

latencies.sort()


def percentile(p: float) -> float:
    # Chỉ số phần trăm gần đúng, đủ để so sánh trước/sau khi tối ưu.
    return latencies[min(len(latencies) - 1, int(len(latencies) * p))]


print()
print(f"  Tổng thời gian : {wall:.2f}s")
print(f"  Throughput     : {TOTAL / wall:.1f} request/giây")
print(f"  Độ trễ trung vị: {statistics.median(latencies) * 1000:.0f} ms")
print(f"  p95            : {percentile(0.95) * 1000:.0f} ms")
print(f"  Chậm nhất      : {latencies[-1] * 1000:.0f} ms")
if errors:
    print(f"  Lỗi           : {errors}")
PY
