"""Đánh giá định lượng toàn diện Phase 5 trên tập `test` (300 ảnh, 1.362 GT rows).

Hỗ trợ lưu checkpoint từng ảnh vào `phase5_eval_checkpoint.jsonl` và chạy theo từng lô
(`--batch-size 50`) để không bao giờ bị timeout hay mất tiến độ trên CPU.

Chạy một lô 50 ảnh:
    OMP_NUM_THREADS=2 MKL_NUM_THREADS=2 OMP_WAIT_POLICY=PASSIVE \
      /tmp/aipharmacy_phase3_venv/bin/python -u -m app.evaluate_phase5 \
      --dataset-dir data/dataset_v1 \
      --out data/dataset_v1/phase5_eval_report.json \
      --workers 2 --batch-size 50
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import multiprocessing
import os
import time
from collections import defaultdict
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

from .benchmark import (
    _levenshtein,
    _match_row,
    _normalize_name,
    _normalize_strength,
    _normalize_text,
    _normalize_unit,
)
from .engines import VietOcrEngine, load_image, segment_row_lines
from .pipeline import ScanPipeline, to_response

_PIPELINE: ScanPipeline | None = None
_VIETOCR: VietOcrEngine | None = None


def _configure_torch_threads(threads: int) -> None:
    try:
        import torch

        torch.set_num_threads(threads)
        torch.set_num_interop_threads(1)
    except Exception:
        pass


def _init_eval_worker(threads_per_worker: int = 2) -> None:
    global _PIPELINE, _VIETOCR
    os.environ["OMP_NUM_THREADS"] = str(threads_per_worker)
    os.environ["MKL_NUM_THREADS"] = str(threads_per_worker)
    os.environ["OPENBLAS_NUM_THREADS"] = str(threads_per_worker)
    os.environ["OMP_WAIT_POLICY"] = "PASSIVE"
    _configure_torch_threads(threads_per_worker)

    _PIPELINE = ScanPipeline()
    _VIETOCR = VietOcrEngine()
    _PIPELINE.detector_available
    _VIETOCR.available()


def _bbox_iou(box_a: list[int] | tuple[int, ...], box_b: list[int] | tuple[int, ...]) -> float:
    ax1, ay1, ax2, ay2 = box_a
    bx1, by1, bx2, by2 = box_b
    ix1, iy1 = max(ax1, bx1), max(ay1, by1)
    ix2, iy2 = min(ax2, bx2), min(ay2, by2)
    if ix2 <= ix1 or iy2 <= iy1:
        return 0.0
    inter = (ix2 - ix1) * (iy2 - iy1)
    area_a = max(1, (ax2 - ax1) * (ay2 - ay1))
    area_b = max(1, (bx2 - bx1) * (by2 - by1))
    return inter / max(1, area_a + area_b - inter)


def _read_gt_crop_text(pil_img: Image.Image, bbox: list[int], vietocr: VietOcrEngine) -> str:
    crop = pil_img.crop(tuple(bbox))
    line_groups = segment_row_lines(crop)
    flat_spans = [sp for grp in line_groups for sp in grp]
    decoded = vietocr.read_batch(flat_spans)
    pos = 0
    ocr_lines = []
    for grp in line_groups:
        cnt = len(grp)
        vals = [v.strip() for v in decoded[pos : pos + cnt] if v and v.strip()]
        pos += cnt
        if vals:
            ocr_lines.append(" | ".join(vals))
    return " ".join(ocr_lines)


def _eval_one_image(task: tuple[int, str, str, list[dict]]) -> dict:
    idx, image_name, img_path_str, gt_rows = task
    pipeline = _PIPELINE or ScanPipeline()
    vietocr = _VIETOCR or VietOcrEngine()

    img_bytes = Path(img_path_str).read_bytes()
    result = pipeline.scan(img_bytes)
    payload = to_response(result)
    pred_items = payload["medicines"]

    pil_img = None
    crop_pairs: list[tuple[str, str]] = []
    for row in gt_rows:
        gt_raw = " ".join(row["lines"])
        # 30 ảnh đầu luôn đo crop GT thuần để đối xứng 100% với RapidOCR baseline (128 rows).
        # Các ảnh còn lại tái sử dụng output VietOCR khi YOLO box khớp GT (IoU >= 0.85) để tránh chạy trùng 2 lần.
        matched_raw = None
        if idx > 30:
            for item in pred_items:
                pb = item.get("bbox")
                if pb and _bbox_iou(row["bbox"], pb) >= 0.85:
                    matched_raw = (item.get("raw_text") or "").replace("\n", " ")
                    break
        if matched_raw is None:
            if pil_img is None:
                pil_img = load_image(img_bytes)
            matched_raw = _read_gt_crop_text(pil_img, row["bbox"], vietocr)
        crop_pairs.append((gt_raw, matched_raw))

    return {
        "idx": idx,
        "image": image_name,
        "engine": payload["engine"],
        "processing_ms": result.processing_ms,
        "raw_text": result.raw_text,
        "pred_items": pred_items,
        "crop_pairs": crop_pairs,
    }


def _evaluate_yolo_detector(dataset_dir: Path, cache_path: Path) -> dict:
    if cache_path.is_file():
        cached = json.loads(cache_path.read_text(encoding="utf-8"))
        if cached.get("split") == "test" and "map50" in cached:
            print(f"  Nạp lại YOLOv8n test metrics đã lưu: {cached}", flush=True)
            return cached

    import tempfile
    from ultralytics import YOLO

    from .engines import _resolve_model_path

    model_path = _resolve_model_path("models/yolov8n_medicine.pt")
    model = YOLO(model_path)
    resolved_dir = dataset_dir.resolve()
    yaml_text = (
        f"path: {resolved_dir}\n"
        "train: train/images\n"
        "val: val/images\n"
        "test: test/images\n"
        "nc: 1\n"
        "names:\n"
        "  0: medicine_row\n"
    )
    with tempfile.NamedTemporaryFile("w", suffix=".yaml", delete=False, encoding="utf-8") as tf:
        tf.write(yaml_text)
        tmp_yaml = Path(tf.name)
    try:
        metrics = model.val(
            data=str(tmp_yaml),
            split="test",
            imgsz=640,
            conf=0.25,
            iou=0.45,
            device="cpu",
            plots=False,
            verbose=False,
        )
    finally:
        tmp_yaml.unlink(missing_ok=True)
    box = metrics.box
    out = {
        "weights": str(model_path),
        "split": "test",
        "precision": round(float(box.mp), 4),
        "recall": round(float(box.mr), 4),
        "map50": round(float(box.map50), 4),
        "map50_95": round(float(box.map), 4),
    }
    cache_path.write_text(json.dumps(out, ensure_ascii=False, indent=2), encoding="utf-8")
    return out


def _render_phase5_visual(
    image: Image.Image,
    payload: dict,
    caption: str,
    font: ImageFont.FreeTypeFont,
) -> Image.Image:
    annotated = image.copy()
    draw = ImageDraw.Draw(annotated)
    palette = [
        (37, 99, 235),
        (5, 150, 105),
        (217, 119, 6),
        (124, 58, 237),
        (220, 38, 38),
        (13, 148, 136),
    ]
    meds = payload.get("medicines", [])
    summary_lines = [caption]
    for idx, med in enumerate(meds, start=1):
        color = palette[(idx - 1) % len(palette)]
        bbox = med.get("bbox")
        if bbox and len(bbox) == 4:
            x1, y1, x2, y2 = bbox
            draw.rectangle([x1, y1, x2, y2], outline=color, width=2)
            tag = f"#{idx}"
            tx = max(4, x1 - 28) if x1 >= 32 else min(annotated.width - 28, x2 + 4)
            ty = max(4, min(annotated.height - 20, (y1 + y2) // 2 - 9))
            tbox = draw.textbbox((tx, ty), tag, font=font)
            draw.rectangle([tbox[0] - 3, tbox[1] - 2, tbox[2] + 4, tbox[3] + 2], fill=color)
            draw.text((tx, ty), tag, fill=(255, 255, 255), font=font)

        q_str = "null" if med.get("quantity") is None else str(med.get("quantity"))
        u_str = "null" if med.get("unit") is None else str(med.get("unit"))
        s_str = "null" if med.get("strength") is None else str(med.get("strength"))
        ocr_preview = _normalize_text(med.get("raw_text") or "").replace("\n", " / ")
        if len(ocr_preview) > 72:
            ocr_preview = ocr_preview[:69] + "..."
        summary_lines.append(
            f"[{idx}] name={med.get('name')} | str={s_str} | qty={q_str} | unit={u_str} || OCR: {ocr_preview}"
        )

    panel_h = 18 + len(summary_lines) * 20 + 14
    canvas = Image.new("RGB", (annotated.width, annotated.height + panel_h), (248, 250, 252))
    canvas.paste(annotated, (0, 0))
    pdraw = ImageDraw.Draw(canvas)
    pdraw.line([(0, annotated.height), (annotated.width, annotated.height)], fill=(203, 213, 225), width=2)
    py = annotated.height + 10
    for i, ln in enumerate(summary_lines):
        color = (30, 64, 175) if i == 0 else (15, 23, 42)
        pdraw.text((14, py), ln, fill=color, font=font)
        py += 20
    return canvas


def _load_checkpoint(ckpt_path: Path) -> dict[int, dict]:
    results: dict[int, dict] = {}
    if not ckpt_path.is_file():
        return results
    for ln in ckpt_path.read_text(encoding="utf-8").splitlines():
        if ln.strip():
            rec = json.loads(ln)
            results[int(rec["idx"])] = rec
    return results


def _aggregate_and_save(
    *,
    dataset_dir: Path,
    entries: list[dict],
    results_by_idx: dict[int, dict],
    yolo_metrics: dict,
    latency_cache_path: Path,
    out_path: Path,
    visual_dir: Path | None,
    wall_seconds: float,
) -> dict:
    images_dir = dataset_dir / "test" / "images"

    if latency_cache_path.is_file():
        avg_single_ms = float(json.loads(latency_cache_path.read_text(encoding="utf-8"))["avg_single_ms"])
    else:
        _configure_torch_threads(4)
        single_pipe = ScanPipeline()
        assert single_pipe.detector_available, "YOLOv8n phải khả dụng"
        assert single_pipe.ocr_engines_status().get("vietocr"), "VietOCR phải khả dụng"
        single_ms = [
            single_pipe.scan((images_dir / entry["image"]).read_bytes()).processing_ms
            for entry in entries[:10]
        ]
        avg_single_ms = round(sum(single_ms) / len(single_ms), 1)
        latency_cache_path.write_text(
            json.dumps({"avg_single_ms": avg_single_ms, "samples": single_ms}, indent=2),
            encoding="utf-8",
        )

    crop30_chars = crop30_cedits = crop30_words = crop30_wedits = crop30_rows = 0
    crop_all_chars = crop_all_cedits = crop_all_words = crop_all_wedits = crop_all_rows = 0

    total_gt_rows = 0
    total_pred_rows = 0
    matched_rows = 0
    exact_name = 0
    fuzzy_name = 0
    strength_ok = 0
    qty_ok = 0
    unit_ok = 0
    full_ok = 0
    null_gt = 0
    null_kept = 0
    null_fp = 0
    total_worker_ms = 0

    mode_counts: dict[str, int] = defaultdict(int)
    by_layout: dict[str, dict[str, int]] = defaultdict(lambda: defaultdict(int))
    by_camera: dict[str, dict[str, int]] = defaultdict(lambda: defaultdict(int))
    failures: list[dict] = []
    visual_targets: dict[str, tuple[dict, dict]] = {}

    for idx, entry in enumerate(entries, start=1):
        res = results_by_idx[idx]
        total_worker_ms += res["processing_ms"]
        eng = res["engine"]
        mode_counts[f"{eng.get('detector')}+{eng.get('ocr')}:{eng.get('mode')}"] += 1

        for ref_raw, hyp_raw in res["crop_pairs"]:
            ref_s = _normalize_text(ref_raw)
            hyp_s = _normalize_text(hyp_raw)
            ce = _levenshtein(ref_s, hyp_s)
            ref_w = ref_s.split()
            hyp_w = hyp_s.split()
            we = _levenshtein(ref_w, hyp_w)

            crop_all_chars += len(ref_s)
            crop_all_cedits += ce
            crop_all_words += len(ref_w)
            crop_all_wedits += we
            crop_all_rows += 1
            if idx <= 30:
                crop30_chars += len(ref_s)
                crop30_cedits += ce
                crop30_words += len(ref_w)
                crop30_wedits += we
                crop30_rows += 1

        layout = entry.get("layout", "unknown")
        cam_key = (
            "camera"
            if entry.get("meta", {}).get("augmentation", {}).get("camera_mode")
            else "clean"
        )
        if layout not in visual_targets:
            visual_targets[layout] = (entry, res)

        gt_rows = entry["rows"]
        pred_items = res["pred_items"]
        total_gt_rows += len(gt_rows)
        total_pred_rows += len(pred_items)
        by_layout[layout]["gt_rows"] += len(gt_rows)
        by_layout[layout]["pred_rows"] += len(pred_items)
        by_camera[cam_key]["gt_rows"] += len(gt_rows)
        by_camera[cam_key]["pred_rows"] += len(pred_items)

        used: set[int] = set()
        for row in gt_rows:
            gt = row["ground_truth"]
            if gt["quantity"] is None:
                null_gt += 1

            p_idx, score = _match_row(gt["name"], pred_items, used)
            if p_idx is None:
                if len(failures) < 20:
                    failures.append(
                        {
                            "image": entry["image"],
                            "layout": layout,
                            "camera": cam_key == "camera",
                            "type": "MISSED_ROW",
                            "expected": gt,
                            "pred_names": [m.get("name") for m in pred_items],
                        }
                    )
                continue

            used.add(p_idx)
            matched_rows += 1
            by_layout[layout]["matched_rows"] += 1
            by_camera[cam_key]["matched_rows"] += 1

            pred = pred_items[p_idx]
            n_ok = _normalize_name(pred.get("name")) == _normalize_name(gt["name"])
            n_fuz = score >= 0.85
            s_ok = _normalize_strength(pred.get("strength")) == _normalize_strength(gt["strength"])
            q_ok = pred.get("quantity") == gt["quantity"]
            u_ok = _normalize_unit(pred.get("unit")) == _normalize_unit(gt["unit"])

            if n_ok:
                exact_name += 1
                by_layout[layout]["name_exact"] += 1
            if n_fuz:
                fuzzy_name += 1
            if s_ok:
                strength_ok += 1
                by_layout[layout]["strength_exact"] += 1
            if q_ok:
                qty_ok += 1
                by_layout[layout]["quantity_exact"] += 1
                by_camera[cam_key]["quantity_exact"] += 1
            if u_ok:
                unit_ok += 1
                by_layout[layout]["unit_exact"] += 1

            if gt["quantity"] is None:
                if pred.get("quantity") is None:
                    null_kept += 1
                else:
                    null_fp += 1
                    if len(failures) < 20:
                        failures.append(
                            {
                                "image": entry["image"],
                                "layout": layout,
                                "camera": cam_key == "camera",
                                "type": "FALSE_QTY_ON_NULL",
                                "expected": gt,
                                "predicted": pred,
                            }
                        )

            if n_ok and s_ok and q_ok and u_ok:
                full_ok += 1
                by_layout[layout]["full_row_exact"] += 1
                by_camera[cam_key]["full_row_exact"] += 1
            elif len(failures) < 20:
                failures.append(
                    {
                        "image": entry["image"],
                        "layout": layout,
                        "camera": cam_key == "camera",
                        "type": "FIELD_MISMATCH",
                        "expected": gt,
                        "predicted": {
                            "name": pred.get("name"),
                            "strength": pred.get("strength"),
                            "quantity": pred.get("quantity"),
                            "unit": pred.get("unit"),
                            "raw_text": pred.get("raw_text"),
                        },
                    }
                )

    if visual_dir is not None:
        visual_dir.mkdir(parents=True, exist_ok=True)
        from .synthetic import _load_font_families

        vfont = _load_font_families()[0].small
        for layout, (entry, res) in sorted(visual_targets.items()):
            img = Image.open(images_dir / entry["image"]).convert("RGB")
            payload = {"medicines": res["pred_items"], "engine": res["engine"]}
            cap = (
                f"Phase 5 ({entry['image']}) | layout={layout} "
                f"| engine={res['engine'].get('detector')}+{res['engine'].get('ocr')} "
                f"| {res['processing_ms']}ms"
            )
            out_img = _render_phase5_visual(img, payload, cap, vfont)
            out_img.save(visual_dir / f"pred_{layout}_{entry['image']}", "JPEG", quality=92)

    def _rate(n: int, d: int) -> float:
        return round(n / d, 4) if d else 0.0

    recall = matched_rows / total_gt_rows if total_gt_rows else 0.0
    precision = matched_rows / total_pred_rows if total_pred_rows else 0.0
    f1 = (2 * precision * recall / (precision + recall)) if (precision + recall) else 0.0

    report = {
        "evaluation": "Phase 5 YOLOv8n + VietOCR + Parser on test split",
        "test_dir": str(dataset_dir / "test"),
        "images_evaluated": len(entries),
        "batch_wall_seconds": round(wall_seconds, 2),
        "avg_ms_per_image_single_process_10img": avg_single_ms,
        "avg_ms_per_image_worker": round(total_worker_ms / len(entries), 1) if entries else 0.0,
        "engines_used_counts": dict(mode_counts),
        "yolov8n_detector_metrics": yolo_metrics,
        "vietocr_crop_metrics": {
            "first_30_images_128_rows_symmetrical_with_baseline": {
                "rows": crop30_rows,
                "cer": round(crop30_cedits / crop30_chars, 4) if crop30_chars else None,
                "wer": round(crop30_wedits / crop30_words, 4) if crop30_words else None,
            },
            "all_300_images": {
                "rows": crop_all_rows,
                "cer": round(crop_all_cedits / crop_all_chars, 4) if crop_all_chars else None,
                "wer": round(crop_all_wedits / crop_all_words, 4) if crop_all_words else None,
            },
        },
        "row_detection_metrics": {
            "total_gt_rows": total_gt_rows,
            "total_pred_rows": total_pred_rows,
            "matched_rows": matched_rows,
            "recall": round(recall, 4),
            "precision": round(precision, 4),
            "f1": round(f1, 4),
        },
        "extraction_accuracy_over_all_gt_rows": {
            "name_exact": _rate(exact_name, total_gt_rows),
            "name_fuzzy_85": _rate(fuzzy_name, total_gt_rows),
            "strength_exact": _rate(strength_ok, total_gt_rows),
            "quantity_exact": _rate(qty_ok, total_gt_rows),
            "unit_exact": _rate(unit_ok, total_gt_rows),
            "full_row_exact": _rate(full_ok, total_gt_rows),
        },
        "extraction_accuracy_over_matched_rows": {
            "name_exact": _rate(exact_name, matched_rows),
            "name_fuzzy_85": _rate(fuzzy_name, matched_rows),
            "strength_exact": _rate(strength_ok, matched_rows),
            "quantity_exact": _rate(qty_ok, matched_rows),
            "unit_exact": _rate(unit_ok, matched_rows),
            "full_row_exact": _rate(full_ok, matched_rows),
        },
        "null_quantity_guard": {
            "gt_null_quantity_rows": null_gt,
            "matched_and_kept_null": null_kept,
            "hallucinated_quantity": null_fp,
        },
        "by_layout": {
            k: {
                "gt_rows": v["gt_rows"],
                "pred_rows": v["pred_rows"],
                "row_recall": _rate(v["matched_rows"], v["gt_rows"]),
                "row_precision": _rate(v["matched_rows"], v["pred_rows"]),
                "name_exact": _rate(v["name_exact"], v["gt_rows"]),
                "strength_exact": _rate(v["strength_exact"], v["gt_rows"]),
                "quantity_exact": _rate(v["quantity_exact"], v["gt_rows"]),
                "unit_exact": _rate(v["unit_exact"], v["gt_rows"]),
                "full_row_exact": _rate(v["full_row_exact"], v["gt_rows"]),
            }
            for k, v in sorted(by_layout.items())
        },
        "by_camera_mode": {
            k: {
                "gt_rows": v["gt_rows"],
                "pred_rows": v["pred_rows"],
                "row_recall": _rate(v["matched_rows"], v["gt_rows"]),
                "quantity_exact": _rate(v["quantity_exact"], v["gt_rows"]),
                "full_row_exact": _rate(v["full_row_exact"], v["gt_rows"]),
            }
            for k, v in sorted(by_camera.items())
        },
        "sample_failures": failures,
    }
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    return report


def run_phase5_eval(
    dataset_dir: Path,
    out_path: Path,
    *,
    workers: int = 2,
    batch_size: int | None = None,
    visual_dir: Path | None = None,
) -> dict:
    yolo_cache = dataset_dir / "phase5_yolo_metrics.json"
    ckpt_path = dataset_dir / "phase5_eval_checkpoint.jsonl"
    latency_cache = dataset_dir / "phase5_latency_cache.json"

    yolo_metrics = _evaluate_yolo_detector(dataset_dir, yolo_cache)

    test_dir = dataset_dir / "test"
    entries = [
        json.loads(ln)
        for ln in (test_dir / "annotations.jsonl").read_text(encoding="utf-8").splitlines()
        if ln.strip()
    ]
    images_dir = test_dir / "images"

    results_by_idx = _load_checkpoint(ckpt_path)
    pending_tasks = [
        (idx, entry["image"], str(images_dir / entry["image"]), entry["rows"])
        for idx, entry in enumerate(entries, start=1)
        if idx not in results_by_idx
    ]
    if batch_size is not None and batch_size > 0:
        pending_tasks = pending_tasks[:batch_size]

    print(
        f"[checkpoint] Đã có {len(results_by_idx)}/{len(entries)} ảnh; "
        f"lượt này chạy {len(pending_tasks)} ảnh (workers={workers})...",
        flush=True,
    )

    started = time.perf_counter()
    if pending_tasks:
        threads = 2 if workers >= 2 else 4
        with ckpt_path.open("a", encoding="utf-8") as cf:
            if workers <= 1:
                _init_eval_worker(threads)
                for done, task in enumerate(pending_tasks, start=1):
                    r = _eval_one_image(task)
                    results_by_idx[r["idx"]] = r
                    cf.write(json.dumps(r, ensure_ascii=False) + "\n")
                    cf.flush()
                    if done % 10 == 0 or done == len(pending_tasks):
                        print(
                            f"  [phase5-eval] +{done}/{len(pending_tasks)} "
                            f"(tổng {len(results_by_idx)}/{len(entries)}, {round(time.perf_counter()-started, 1)}s)",
                            flush=True,
                        )
            else:
                ctx = multiprocessing.get_context("spawn")
                with concurrent.futures.ProcessPoolExecutor(
                    max_workers=workers,
                    mp_context=ctx,
                    initializer=_init_eval_worker,
                    initargs=(threads,),
                ) as ex:
                    futs = [ex.submit(_eval_one_image, t) for t in pending_tasks]
                    for done, fut in enumerate(concurrent.futures.as_completed(futs), start=1):
                        r = fut.result()
                        results_by_idx[r["idx"]] = r
                        cf.write(json.dumps(r, ensure_ascii=False) + "\n")
                        cf.flush()
                        if done % 10 == 0 or done == len(pending_tasks):
                            print(
                                f"  [phase5-eval] +{done}/{len(pending_tasks)} "
                                f"(tổng {len(results_by_idx)}/{len(entries)}, {round(time.perf_counter()-started, 1)}s)",
                                flush=True,
                            )

    if len(results_by_idx) < len(entries):
        return {
            "completed": False,
            "done": len(results_by_idx),
            "total": len(entries),
            "remaining": len(entries) - len(results_by_idx),
            "batch_wall_seconds": round(time.perf_counter() - started, 2),
        }

    report = _aggregate_and_save(
        dataset_dir=dataset_dir,
        entries=entries,
        results_by_idx=results_by_idx,
        yolo_metrics=yolo_metrics,
        latency_cache_path=latency_cache,
        out_path=out_path,
        visual_dir=visual_dir,
        wall_seconds=time.perf_counter() - started,
    )
    return {"completed": True, **report}


def main() -> None:
    parser = argparse.ArgumentParser(description="Đánh giá Phase 5 có checkpoint theo lô")
    parser.add_argument("--dataset-dir", type=Path, default=Path("data/dataset_v1"))
    parser.add_argument(
        "--out", type=Path, default=Path("data/dataset_v1/phase5_eval_report.json")
    )
    parser.add_argument("--workers", type=int, default=2)
    parser.add_argument("--batch-size", type=int, default=50)
    parser.add_argument(
        "--visual-dir",
        type=Path,
        default=Path("data/dataset_v1/visual_check_phase5"),
    )
    args = parser.parse_args()

    res = run_phase5_eval(
        args.dataset_dir,
        args.out,
        workers=args.workers,
        batch_size=args.batch_size,
        visual_dir=args.visual_dir,
    )
    print(json.dumps(res, ensure_ascii=False, indent=2), flush=True)


if __name__ == "__main__":
    main()
