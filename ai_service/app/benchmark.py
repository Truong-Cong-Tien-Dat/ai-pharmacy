"""Đo benchmark OCR Baseline (Whole-Page OCR + Parser hiện tại) trên tập test.

Chạy:
    /tmp/aipharmacy_phase3_venv/bin/python -u -m app.benchmark \
        --test-dir data/dataset_v1/test \
        --out data/dataset_v1/ocr_baseline_report.json \
        --workers 3
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import multiprocessing
import os
import re
import time
from collections import defaultdict
from difflib import SequenceMatcher
from pathlib import Path

from .engines import RapidOcrEngine, load_image
from .parsing import _fold
from .pipeline import ScanPipeline

_WORKER_PIPELINE: ScanPipeline | None = None
_WORKER_CROP_OCR: RapidOcrEngine | None = None


def _init_worker() -> None:
    global _WORKER_PIPELINE, _WORKER_CROP_OCR
    _WORKER_PIPELINE = ScanPipeline()
    _WORKER_CROP_OCR = RapidOcrEngine()


def _process_one(task: tuple[int, str, str, list[dict]]) -> dict:
    """Chạy OCR whole-page (+ crop OCR cho 60 ảnh đầu) trên một ảnh test."""
    idx, image_name, img_path_str, gt_rows = task
    pipeline = _WORKER_PIPELINE or ScanPipeline()
    crop_ocr = _WORKER_CROP_OCR or RapidOcrEngine()

    img_bytes = Path(img_path_str).read_bytes()
    result = pipeline.scan(img_bytes)
    pred_items = [m.to_dict() for m in getattr(result, "medicines", [])]

    crop_pairs: list[tuple[str, str]] = []
    if idx <= 30 and crop_ocr.available():
        pil_img = load_image(img_bytes)
        for row in gt_rows:
            x1, y1, x2, y2 = row["bbox"]
            crop = pil_img.crop((x1, y1, x2, y2))
            crop_lines = crop_ocr.read(crop)
            crop_pairs.append((" ".join(row["lines"]), " ".join(crop_lines)))

    return {
        "idx": idx,
        "image": image_name,
        "engine": result.engine,
        "raw_text": result.raw_text,
        "processing_ms": result.processing_ms,
        "pred_items": pred_items,
        "crop_pairs": crop_pairs,
    }


def _levenshtein(seq_a: list | str, seq_b: list | str) -> int:
    """Khoảng cách Levenshtein tối ưu bộ nhớ O(len(b))."""
    if len(seq_a) < len(seq_b):
        seq_a, seq_b = seq_b, seq_a
    if not seq_b:
        return len(seq_a)
    prev = list(range(len(seq_b) + 1))
    for ch_a in seq_a:
        curr = [prev[0] + 1]
        for j, ch_b in enumerate(seq_b):
            cost = 0 if ch_a == ch_b else 1
            curr.append(min(prev[j + 1] + 1, curr[j] + 1, prev[j] + cost))
        prev = curr
    return prev[-1]


def _normalize_text(text: str) -> str:
    return re.sub(r"\s+", " ", (text or "").strip())


def _normalize_name(text: str | None) -> str:
    if not text:
        return ""
    return re.sub(r"[^a-z0-9]+", " ", _fold(text)).strip()


def _normalize_unit(text: str | None) -> str | None:
    if not text:
        return None
    return _fold(text).strip() or None


def _normalize_strength(text: str | None) -> str | None:
    if not text:
        return None
    return re.sub(r"\s+", "", _fold(text))


def _match_row(gt_name: str, pred_items: list[dict], used_indices: set[int]) -> tuple[int | None, float]:
    """Khớp tham lam 1-1 dòng dự đoán tốt nhất với ground truth theo độ tương đồng tên."""
    norm_gt = _normalize_name(gt_name)
    best_idx = None
    best_score = 0.0
    for idx, item in enumerate(pred_items):
        if idx in used_indices:
            continue
        norm_pred = _normalize_name(item.get("name"))
        if not norm_pred:
            continue
        if norm_pred == norm_gt:
            return idx, 1.0
        ratio = SequenceMatcher(None, norm_gt, norm_pred).ratio()
        if ratio > best_score:
            best_score = ratio
            best_idx = idx
    if best_idx is not None and best_score >= 0.55:
        return best_idx, best_score
    return None, 0.0


def run_ocr_baseline(
    test_dir: Path,
    out_path: Path,
    *,
    limit: int | None = None,
    workers: int = 1,
) -> dict:
    annotations_path = test_dir / "annotations.jsonl"
    images_dir = test_dir / "images"
    entries = [
        json.loads(line)
        for line in annotations_path.read_text(encoding="utf-8").splitlines()
        if line.strip()
    ]
    if limit is not None:
        entries = entries[:limit]

    probe = ScanPipeline()
    ocr_status = probe.ocr_engines_status()
    active_engines = [k for k, v in ocr_status.items() if v]
    if not active_engines:
        raise RuntimeError(f"Không có OCR engine nào khả dụng để đo baseline: {ocr_status}")

    tasks = [
        (idx, entry["image"], str(images_dir / entry["image"]), entry["rows"])
        for idx, entry in enumerate(entries, start=1)
    ]

    started_wall = time.perf_counter()
    results_by_idx: dict[int, dict] = {}

    if workers <= 1:
        _init_worker()
        for done_count, task in enumerate(tasks, start=1):
            res = _process_one(task)
            results_by_idx[res["idx"]] = res
            if done_count % 10 == 0 or done_count == len(tasks):
                print(
                    f"  [baseline] Đã đo {done_count}/{len(tasks)} ảnh "
                    f"({round(time.perf_counter() - started_wall, 1)}s)...",
                    flush=True,
                )
    else:
        ctx = multiprocessing.get_context("spawn")
        with concurrent.futures.ProcessPoolExecutor(
            max_workers=workers, mp_context=ctx, initializer=_init_worker
        ) as executor:
            futures = [executor.submit(_process_one, task) for task in tasks]
            for done_count, future in enumerate(
                concurrent.futures.as_completed(futures), start=1
            ):
                res = future.result()
                results_by_idx[res["idx"]] = res
                if done_count % 10 == 0 or done_count == len(tasks):
                    print(
                        f"  [baseline] Đã đo {done_count}/{len(tasks)} ảnh "
                        f"({round(time.perf_counter() - started_wall, 1)}s)...",
                        flush=True,
                    )

    total_gt_chars = 0
    total_char_edits = 0
    total_gt_words = 0
    total_word_edits = 0

    crop_gt_chars = 0
    crop_char_edits = 0
    crop_gt_words = 0
    crop_word_edits = 0
    crop_rows_evaluated = 0

    total_gt_rows = 0
    total_pred_rows = 0
    matched_rows = 0
    exact_name_matches = 0
    fuzzy_name_matches = 0
    strength_correct = 0
    quantity_correct = 0
    unit_correct = 0
    full_row_correct = 0
    null_qty_gt = 0
    null_qty_correct = 0
    null_qty_false_positive = 0

    total_ms = 0
    engine_counts: dict[str, int] = defaultdict(int)
    by_layout: dict[str, dict[str, int]] = defaultdict(lambda: defaultdict(int))
    by_camera: dict[str, dict[str, int]] = defaultdict(lambda: defaultdict(int))
    sample_failures: list[dict] = []

    for idx, entry in enumerate(entries, start=1):
        res = results_by_idx[idx]
        pred_items = res["pred_items"]
        engine_counts[res["engine"]] += 1
        total_ms += res["processing_ms"]

        gt_text = _normalize_text(
            " ".join(row["raw_text"] for row in entry["rows"])
        )
        pred_text = _normalize_text(res["raw_text"])
        total_gt_chars += len(gt_text)
        total_char_edits += _levenshtein(gt_text, pred_text)
        gt_words = gt_text.split()
        pred_words = pred_text.split()
        total_gt_words += len(gt_words)
        total_word_edits += _levenshtein(gt_words, pred_words)

        for ref_raw, hyp_raw in res["crop_pairs"]:
            ref_row = _normalize_text(ref_raw)
            hyp_row = _normalize_text(hyp_raw)
            crop_gt_chars += len(ref_row)
            crop_char_edits += _levenshtein(ref_row, hyp_row)
            ref_w = ref_row.split()
            hyp_w = hyp_row.split()
            crop_gt_words += len(ref_w)
            crop_word_edits += _levenshtein(ref_w, hyp_w)
            crop_rows_evaluated += 1

        layout = entry.get("layout", "unknown")
        cam_key = (
            "camera"
            if entry.get("meta", {}).get("augmentation", {}).get("camera_mode")
            else "clean"
        )

        gt_rows = entry["rows"]
        total_gt_rows += len(gt_rows)
        total_pred_rows += len(pred_items)
        by_layout[layout]["gt_rows"] += len(gt_rows)
        by_layout[layout]["pred_rows"] += len(pred_items)
        by_camera[cam_key]["gt_rows"] += len(gt_rows)
        by_camera[cam_key]["pred_rows"] += len(pred_items)

        used_pred: set[int] = set()
        for row in gt_rows:
            gt = row["ground_truth"]
            gt_qty = gt["quantity"]
            if gt_qty is None:
                null_qty_gt += 1

            pred_idx, score = _match_row(gt["name"], pred_items, used_pred)
            if pred_idx is None:
                if len(sample_failures) < 12:
                    sample_failures.append(
                        {
                            "image": entry["image"],
                            "layout": layout,
                            "type": "MISSED_ROW",
                            "expected": gt,
                            "pred_raw_names": [m.get("name") for m in pred_items],
                        }
                    )
                continue

            used_pred.add(pred_idx)
            matched_rows += 1
            by_layout[layout]["matched_rows"] += 1
            by_camera[cam_key]["matched_rows"] += 1

            pred = pred_items[pred_idx]
            name_exact = _normalize_name(pred.get("name")) == _normalize_name(gt["name"])
            name_fuzzy = score >= 0.85
            if name_exact:
                exact_name_matches += 1
            if name_fuzzy:
                fuzzy_name_matches += 1

            str_ok = _normalize_strength(pred.get("strength")) == _normalize_strength(
                gt["strength"]
            )
            qty_ok = pred.get("quantity") == gt_qty
            unit_ok = _normalize_unit(pred.get("unit")) == _normalize_unit(gt["unit"])

            if str_ok:
                strength_correct += 1
            if qty_ok:
                quantity_correct += 1
                by_layout[layout]["quantity_correct"] += 1
                by_camera[cam_key]["quantity_correct"] += 1
            if unit_ok:
                unit_correct += 1
            if gt_qty is None:
                if pred.get("quantity") is None:
                    null_qty_correct += 1
                else:
                    null_qty_false_positive += 1
                    if len(sample_failures) < 12:
                        sample_failures.append(
                            {
                                "image": entry["image"],
                                "layout": layout,
                                "type": "FALSE_QTY_FROM_DOSAGE_OR_STRENGTH",
                                "expected": gt,
                                "predicted": pred,
                            }
                        )
            elif not qty_ok and len(sample_failures) < 12:
                sample_failures.append(
                    {
                        "image": entry["image"],
                        "layout": layout,
                        "type": "QUANTITY_MISMATCH",
                        "expected": gt,
                        "predicted": pred,
                    }
                )

            if name_exact and str_ok and qty_ok and unit_ok:
                full_row_correct += 1
                by_layout[layout]["full_row_correct"] += 1

    elapsed_wall = round(time.perf_counter() - started_wall, 2)
    recall = matched_rows / total_gt_rows if total_gt_rows else 0.0
    precision = matched_rows / total_pred_rows if total_pred_rows else 0.0
    f1 = (2 * precision * recall / (precision + recall)) if (precision + recall) else 0.0

    def _rate(num: int, den: int) -> float:
        return round(num / den, 4) if den else 0.0

    layout_summary = {
        k: {
            "gt_rows": v["gt_rows"],
            "pred_rows": v["pred_rows"],
            "row_recall": _rate(v["matched_rows"], v["gt_rows"]),
            "quantity_accuracy_on_gt": _rate(v["quantity_correct"], v["gt_rows"]),
            "full_row_accuracy_on_gt": _rate(v["full_row_correct"], v["gt_rows"]),
        }
        for k, v in sorted(by_layout.items())
    }
    camera_summary = {
        k: {
            "gt_rows": v["gt_rows"],
            "pred_rows": v["pred_rows"],
            "row_recall": _rate(v["matched_rows"], v["gt_rows"]),
            "quantity_accuracy_on_gt": _rate(v["quantity_correct"], v["gt_rows"]),
        }
        for k, v in sorted(by_camera.items())
    }

    report = {
        "benchmark": "Phase 4.1 Whole-Page OCR + Parser Baseline",
        "test_dir": str(test_dir),
        "images_evaluated": len(entries),
        "workers": workers,
        "wall_seconds": elapsed_wall,
        "avg_ms_per_image": round(total_ms / len(entries), 1) if entries else 0.0,
        "detector_used": False,
        "ocr_engines_available": ocr_status,
        "engines_used_counts": dict(engine_counts),
        "text_metrics_whole_page_vs_gt_rows": {
            "cer": round(total_char_edits / total_gt_chars, 4) if total_gt_chars else None,
            "wer": round(total_word_edits / total_gt_words, 4) if total_gt_words else None,
            "note": "CER/WER đo raw_text toàn trang (gồm tiêu đề/hành chính) so với tổng chữ vùng thuốc ground truth.",
        },
        "text_metrics_gt_crop_ocr": {
            "rows_evaluated": crop_rows_evaluated,
            "cer": round(crop_char_edits / crop_gt_chars, 4) if crop_gt_chars else None,
            "wer": round(crop_word_edits / crop_gt_words, 4) if crop_gt_words else None,
            "note": "CER/WER thuần túy của RapidOCR trên ảnh crop từng medicine_row chuẩn (30 ảnh đầu tập test).",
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
            "name_exact": _rate(exact_name_matches, total_gt_rows),
            "name_fuzzy_85": _rate(fuzzy_name_matches, total_gt_rows),
            "strength_exact": _rate(strength_correct, total_gt_rows),
            "quantity_exact": _rate(quantity_correct, total_gt_rows),
            "unit_exact": _rate(unit_correct, total_gt_rows),
            "full_row_exact": _rate(full_row_correct, total_gt_rows),
        },
        "extraction_accuracy_over_matched_rows": {
            "name_exact": _rate(exact_name_matches, matched_rows),
            "name_fuzzy_85": _rate(fuzzy_name_matches, matched_rows),
            "strength_exact": _rate(strength_correct, matched_rows),
            "quantity_exact": _rate(quantity_correct, matched_rows),
            "unit_exact": _rate(unit_correct, matched_rows),
            "full_row_exact": _rate(full_row_correct, matched_rows),
        },
        "null_quantity_guard": {
            "gt_null_quantity_rows": null_qty_gt,
            "matched_and_kept_null": null_qty_correct,
            "hallucinated_quantity_from_dosage_or_noise": null_qty_false_positive,
        },
        "by_layout": layout_summary,
        "by_camera_mode": camera_summary,
        "sample_failures": sample_failures,
    }
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    return report


def main() -> None:
    parser = argparse.ArgumentParser(description="Chạy OCR baseline trên tập test")
    parser.add_argument("--test-dir", type=Path, default=Path("data/dataset_v1/test"))
    parser.add_argument(
        "--out", type=Path, default=Path("data/dataset_v1/ocr_baseline_report.json")
    )
    parser.add_argument("--limit", type=int, default=None)
    parser.add_argument(
        "--workers",
        type=int,
        default=max(1, min(3, (os.cpu_count() or 2) // 4)),
    )
    args = parser.parse_args()

    report = run_ocr_baseline(
        args.test_dir, args.out, limit=args.limit, workers=args.workers
    )
    print(json.dumps(report, ensure_ascii=False, indent=2), flush=True)


if __name__ == "__main__":
    main()
