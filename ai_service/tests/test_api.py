"""Test cho FastAPI endpoints.

Dùng TestClient nên không cần chạy server thật.
"""

import asyncio
import io
import json

import pytest
from fastapi.testclient import TestClient

from app.main import app


@pytest.fixture
def client():
    return TestClient(app)


def _png_bytes(color=(255, 255, 255), size=(40, 40)) -> bytes:
    """Tạo ảnh PNG hợp lệ, dùng làm input upload."""
    from PIL import Image

    buffer = io.BytesIO()
    Image.new("RGB", size, color).save(buffer, format="PNG")
    return buffer.getvalue()


class TestHealth:
    def test_health_bao_up(self, client):
        response = client.get("/health")
        assert response.status_code == 200

        body = response.json()
        assert body["status"] == "up"
        assert "yolo_available" in body
        assert isinstance(body["ocr_engines"], dict)

    def test_health_phan_biet_service_va_ocr(self, client):
        """`status` = service sống, `ocr_ready` = có đọc được chữ (mục 9).

        Hai việc này phải tách bạch: service vẫn "up" kể cả khi thiếu model,
        nhưng app cần biết chính xác vì sao quét đơn thuốc không ra kết quả.
        """
        body = client.get("/health").json()

        assert body["status"] == "up"
        assert isinstance(body["ocr_ready"], bool)
        # Tính từ danh sách engine, không hard-code.
        assert body["ocr_ready"] == any(body["ocr_engines"].values())
        # Có OCR thì pipeline chắc chắn sẵn sàng.
        assert body["pipeline_ready"] == (
            body["ocr_ready"] or body["yolo_available"]
        )

    def test_scan_khong_chan_health(self, monkeypatch):
        """OCR chạy lâu vẫn phải trả lời được /health (mục 11).

        Nếu `scan` chạy thẳng trong event loop thì /health sẽ treo suốt thời
        gian quét — người dùng thấy service chết trong khi thực ra chỉ đang
        bận.

        Phải chạy server thật: `TestClient` xử lý tuần tự nên request thứ hai
        luôn đợi request trước, kể cả khi app đúng. Test kiểm uvicorn trong
        thread riêng rồi bắn hai request thật song song.
        """
        import socket
        import threading
        import time as _time
        import urllib.request

        import uvicorn

        from app.engines import EngineResult

        class _PipelineCham:
            def ocr_engines_status(self):
                return {"fake": True}

            @property
            def detector_available(self):
                return False

            def scan(self, image_bytes):
                _time.sleep(2.0)  # Giả lập OCR nặng
                return EngineResult(lines=[], engine="fake")

        monkeypatch.setattr("app.main.get_pipeline", _PipelineCham)

        # Cổng trống do hệ điều hành chọn, tránh đụng service đang chạy.
        with socket.socket() as probe:
            probe.bind(("127.0.0.1", 0))
            port = probe.getsockname()[1]

        config = uvicorn.Config(app, host="127.0.0.1", port=port, log_level="error")
        server = uvicorn.Server(config)
        thread = threading.Thread(target=server.run, daemon=True)
        thread.start()

        deadline = _time.monotonic() + 15
        while not server.started and _time.monotonic() < deadline:
            _time.sleep(0.05)
        assert server.started, "uvicorn không khởi động được"

        def _scan() -> None:
            """Gửi ảnh, không cần đọc kết quả."""
            boundary = "----test"
            png = _png_bytes()
            body = b"".join([
                f"--{boundary}\r\n".encode(),
                b'Content-Disposition: form-data; name="image"; '
                b'filename="rx.png"\r\n',
                b"Content-Type: image/png\r\n\r\n",
                png,
                f"\r\n--{boundary}--\r\n".encode(),
            ])
            request = urllib.request.Request(
                f"http://127.0.0.1:{port}/ai/prescription/scan",
                data=body,
                headers={"Content-Type": f"multipart/form-data; boundary={boundary}"},
            )
            try:
                urllib.request.urlopen(request, timeout=30).read()
            except Exception:  # pragma: no cover - chỉ để không chặn thread
                pass

        scan_thread = threading.Thread(target=_scan, daemon=True)
        scan_thread.start()
        _time.sleep(0.6)  # Chắc chắn request quét đã vào pipeline

        started = _time.perf_counter()
        with urllib.request.urlopen(
            f"http://127.0.0.1:{port}/health", timeout=10
        ) as response:
            body = json.loads(response.read())
        elapsed = _time.perf_counter() - started

        scan_thread.join(timeout=30)
        server.should_exit = True
        thread.join(timeout=10)

        assert body["status"] == "up"
        assert elapsed < 1.0, f"/health bị chặn {elapsed:.2f}s khi OCR đang chạy"

    def test_quet_qua_hang_doi_van_co_tra_loi(self, monkeypatch):
        """Yêu cầu vượt số chỗ phải xếp hàng, không phải lỗi 500 (mục 11)."""
        import socket
        import threading
        import time as _time

        import uvicorn

        from app.engines import EngineResult

        class _PipelineCham:
            def ocr_engines_status(self):
                return {"fake": True}

            @property
            def detector_available(self):
                return False

            def __init__(self) -> None:
                self.active = 0
                self.peak = 0
                self.lock = threading.Lock()

            def scan(self, image_bytes):
                # Ghi lại số việc đang chạy cùng lúc để chứng minh việc giới
                # hạn thật sự có tác dụng. Chỉ kiểm mã 200 là chưa đủ: cả 3
                # request đều trả 200 dù chạy song song hết.
                with self.lock:
                    self.active += 1
                    self.peak = max(self.peak, self.active)
                try:
                    _time.sleep(0.8)
                finally:
                    with self.lock:
                        self.active -= 1
                return EngineResult(lines=[], engine="fake")

        pipeline = _PipelineCham()

        monkeypatch.setattr("app.main.get_pipeline", lambda: pipeline)
        # Chỉ 1 chỗ: các request sau buộc phải xếp hàng.
        monkeypatch.setattr("app.main._scan_slots", threading.BoundedSemaphore(1))
        monkeypatch.setattr("app.config.settings.max_concurrent_scans", 1,
                            raising=False)

        with socket.socket() as probe:
            probe.bind(("127.0.0.1", 0))
            port = probe.getsockname()[1]

        config = uvicorn.Config(app, host="127.0.0.1", port=port, log_level="error")
        server = uvicorn.Server(config)
        thread = threading.Thread(target=server.run, daemon=True)
        thread.start()

        deadline = _time.monotonic() + 15
        while not server.started and _time.monotonic() < deadline:
            _time.sleep(0.05)
        assert server.started

        from fastapi.testclient import TestClient

        import urllib.request

        codes: list[int] = []
        lock = threading.Lock()
        png = _png_bytes()

        def _send() -> None:
            boundary = "----test"
            body = b"".join([
                f"--{boundary}\r\n".encode(),
                b'Content-Disposition: form-data; name="image"; '
                b'filename="rx.png"\r\n',
                b"Content-Type: image/png\r\n\r\n",
                png,
                f"\r\n--{boundary}--\r\n".encode(),
            ])
            request = urllib.request.Request(
                f"http://127.0.0.1:{port}/ai/prescription/scan",
                data=body,
                headers={"Content-Type": f"multipart/form-data; boundary={boundary}"},
            )
            try:
                with urllib.request.urlopen(request, timeout=30) as response:
                    code = response.status
            except urllib.error.HTTPError as exc:
                code = exc.code
            with lock:
                codes.append(code)

        workers = [threading.Thread(target=_send) for _ in range(3)]
        for worker in workers:
            worker.start()
        for worker in workers:
            worker.join(timeout=30)

        server.should_exit = True
        thread.join(timeout=10)

        assert len(codes) == 3, f"chỉ {len(codes)}/3 request trả lời"
        assert all(code == 200 for code in codes), (
            f"yêu cầu xếp hàng phải trả 200, thực tế: {codes}"
        )
        # Điểm mấu chốt: dù cả 3 đều 200, chúng phải chạy TUẦN TỰ. Nếu
        # semaphore mất tác dụng, cả 3 cùng nạp model trong RAM.
        assert pipeline.peak == 1, (
            f"tối đa {pipeline.peak} lần quét chạy cùng lúc, giới hạn là 1"
        )


class TestScanEndpoint:
    def test_scan_nhan_anh_png(self, client):
        response = client.post(
            "/ai/prescription/scan",
            files={"image": ("rx.png", _png_bytes(), "image/png")},
        )
        assert response.status_code == 200

        body = response.json()
        # Contract với backend: luôn có trường medicines.
        assert "medicines" in body
        assert isinstance(body["medicines"], list)
        assert "engine" in body
        assert "raw_text" in body

    def test_scan_anh_trong_khong_phai_don_thuoc(self, client):
        """Ảnh trắng không phải đơn thuốc -> danh sách rỗng + cảnh báo."""
        response = client.post(
            "/ai/prescription/scan",
            files={"image": ("blank.png", _png_bytes(), "image/png")},
        )
        assert response.status_code == 200

        body = response.json()
        assert body["medicines"] == []
        # Phải có cảnh báo để backend hiển thị cho người dùng (mục 50).
        assert body.get("warnings")

    def test_scan_va_medicine_co_name_va_quantity(self, client):
        """Mọi phần tử trả về phải có name và quantity (hợp đồng mục 35)."""
        response = client.post(
            "/ai/prescription/scan",
            files={"image": ("rx.png", _png_bytes(), "image/png")},
        )
        for item in response.json()["medicines"]:
            assert "name" in item
            assert "quantity" in item
            assert isinstance(item["quantity"], int)
            assert item["quantity"] > 0

    def test_scan_thieu_file(self, client):
        response = client.post("/ai/prescription/scan")
        assert response.status_code == 422  # thiếu field bắt buộc

    def test_scan_tu_choi_file_khong_phai_anh(self, client):
        """Chỉ nhận ảnh — từ chối PDF/text (mục 52)."""
        response = client.post(
            "/ai/prescription/scan",
            files={"image": ("doc.pdf", b"%PDF-1.4 fake", "application/pdf")},
        )
        assert response.status_code == 415

    def test_scan_anh_rong(self, client):
        response = client.post(
            "/ai/prescription/scan",
            files={"image": ("rx.png", b"", "image/png")},
        )
        assert response.status_code == 400

    def test_scan_file_qua_lon(self, client):
        """Ảnh vượt giới hạn kích thước bị từ chối (mục 52)."""
        # Tạo ảnh lớn hơn giới hạn 8MB.
        from PIL import Image

        buffer = io.BytesIO()
        Image.new("RGB", (3000, 3000), (255, 255, 255)).save(
            buffer, format="PNG", compress_level=0
        )
        payload = buffer.getvalue()

        # Chỉ kiểm tra khi ảnh thực sự vượt giới hạn (PNG trắng nén rất tốt).
        if len(payload) > 8 * 1024 * 1024:
            response = client.post(
                "/ai/prescription/scan",
                files={"image": ("big.png", payload, "image/png")},
            )
            assert response.status_code == 413
        else:
            pytest.skip("Ảnh nén lại nhỏ hơn giới hạn, bỏ qua test này")


class TestSecurityNotes:
    def test_khong_co_endpoint_quan_ly_thuoc(self, client):
        """AI service KHÔNG được tự tạo order hay chọn thuốc bán (mục 10)."""
        paths = {
            route.path for route in app.routes if hasattr(route, "path")
        }
        # `/v1/models` chỉ đọc, khai báo năng lực sẵn có (nhiều client dò
        # endpoint này theo chuẩn OpenAI). Nó không cho phép chọn thuốc hay
        # tạo đơn nên vẫn nằm trong ranh giới.
        assert paths <= {"/health", "/ai/prescription/scan", "/v1/models",
                         "/openapi.json", "/docs", "/docs/oauth2-redirect",
                         "/redoc"}

        # Rõ ràng hơn: không được có endpoint ghi dữ liệu nghiệp vụ nào.
        for forbidden in ("/orders", "/medicines", "/cart", "/payments"):
            assert not any(forbidden in path for path in paths), (
                f"AI service không được có endpoint {forbidden}"
            )

    def test_v1_models_chi_doc(self, client):
        """`/v1/models` chỉ mô tả năng lực, không có tác dụng phụ (mục 10)."""
        response = client.get("/v1/models")

        assert response.status_code == 200
        body = response.json()
        assert body["object"] == "list"
        assert body["data"], "phải liệt kê ít nhất một model"

        model = body["data"][0]
        assert model["object"] == "model"
        # Không rò thông tin nội bộ ra ngoài.
        assert "path" not in model

        # Trạng thái OCR phải phản ánh thật, không phải hard-code "true".
        capabilities = model["capabilities"]
        assert set(capabilities) == {
            "yolo_detector_available",
            "ocr_engines",
            "ocr_ready",
        }
        assert isinstance(capabilities["ocr_ready"], bool)
        assert capabilities["ocr_ready"] == any(
            capabilities["ocr_engines"].values()
        )
