"""Kiểm thử Phase 4.2–4.4 cho synthetic generator, unit-qty bounds và chống rò rỉ dữ liệu."""

from __future__ import annotations

import json
import random
from pathlib import Path

from app.synthetic import (
    ALL_LAYOUTS,
    HOSPITAL_POOLS,
    SPLIT_POOLS,
    UNIT_QUANTITY_RANGES,
    _load_font_families,
    generate_dataset_v1,
    generate_hospital_dataset,
    generate_hospital_prescription,
    generate_realistic_prescription,
    validate_dataset,
)


def test_realistic_prescription_covers_all_5_layouts_and_unit_bounds():
    rng = random.Random(123)
    families = _load_font_families()
    layouts_seen = set()
    saw_null_qty = False
    saw_null_strength = False

    for layout in ALL_LAYOUTS:
        rx = generate_realistic_prescription(rng, families, num_rows=5, layout=layout)
        layouts_seen.add(rx.layout)
        assert len(rx.rows) == 5
        for row in rx.rows:
            x1, y1, x2, y2 = row.bbox
            assert 0 <= x1 < x2 <= rx.image.width
            assert 0 <= y1 < y2 <= rx.image.height
            assert row.lines
            assert row.raw_text
            if row.quantity is None:
                saw_null_qty = True
                assert row.unit is None
            else:
                assert row.unit in UNIT_QUANTITY_RANGES
                low, high = UNIT_QUANTITY_RANGES[row.unit]
                assert low <= row.quantity <= high
            if row.strength is None:
                saw_null_strength = True

    for _ in range(25):
        rx = generate_realistic_prescription(rng, families)
        for row in rx.rows:
            if row.quantity is None:
                saw_null_qty = True
            if row.strength is None:
                saw_null_strength = True

    assert layouts_seen == set(ALL_LAYOUTS)
    assert saw_null_qty
    assert saw_null_strength


def test_split_pools_are_strictly_disjoint_and_cover_24_seed_ids():
    train_names = {m.name for m in SPLIT_POOLS["train"].medicines}
    val_names = {m.name for m in SPLIT_POOLS["val"].medicines}
    test_names = {m.name for m in SPLIT_POOLS["test"].medicines}

    assert not (train_names & val_names)
    assert not (train_names & test_names)
    assert not (val_names & test_names)

    seed_ids = {
        m.seed_id
        for pool in SPLIT_POOLS.values()
        for m in pool.medicines
        if m.seed_id is not None
    }
    assert seed_ids == set(range(1, 25))

    for attr in ("clinics", "doctors", "patients", "diagnoses"):
        t = set(getattr(SPLIT_POOLS["train"], attr))
        v = set(getattr(SPLIT_POOLS["val"], attr))
        te = set(getattr(SPLIT_POOLS["test"], attr))
        assert not (t & v) and not (t & te) and not (v & te), f"Overlap in {attr}"


def test_dataset_v1_mini_and_leakage_validator(tmp_path: Path):
    out_dir = tmp_path / "mini_v1"
    report = generate_dataset_v1(
        out_dir,
        train_count=6,
        val_count=4,
        test_count=4,
        visual_check_count=5,
    )

    assert report["passed"] is True
    assert report["total_images"] == 14
    assert report["leakage_check"]["zero_hash_leakage"] is True
    assert report["leakage_check"]["zero_medicine_pool_overlap"] is True

    # Cố tình chép ảnh từ train sang val để kiểm chứng validator phát hiện trùng hash.
    train_img = sorted((out_dir / "train" / "images").glob("*.jpg"))[0]
    val_img = sorted((out_dir / "val" / "images").glob("*.jpg"))[0]
    val_img.write_bytes(train_img.read_bytes())

    bad_report = validate_dataset(out_dir)
    assert bad_report["passed"] is False
    assert bad_report["leakage_check"]["zero_hash_leakage"] is False


def test_hospital_rx_layout_and_mini_zip(tmp_path: Path):
    import zipfile

    t_names = {m.name for m in HOSPITAL_POOLS["train"].medicines}
    v_names = {m.name for m in HOSPITAL_POOLS["val"].medicines}
    test_names = {m.name for m in SPLIT_POOLS["test"].medicines}
    assert not (t_names & v_names)
    assert not (t_names & test_names)
    assert not (v_names & test_names)
    for attr in ("clinics", "doctors", "patients", "diagnoses"):
        ht = set(getattr(HOSPITAL_POOLS["train"], attr))
        hv = set(getattr(HOSPITAL_POOLS["val"], attr))
        te = set(getattr(SPLIT_POOLS["test"], attr))
        assert not (ht & te) and not (hv & te), f"Hospital overlaps test {attr}"

    rx = generate_hospital_prescription(random.Random(7), _load_font_families(), split_name="train", num_rows=6)
    assert rx.layout == "hospital_rx"
    assert len(rx.rows) == 6
    assert any("/" in line for row in rx.rows for line in row.lines)
    avg_ratio = sum((r.bbox[3] - r.bbox[1]) for r in rx.rows) / len(rx.rows) / rx.image.height
    assert 0.025 <= avg_ratio <= 0.068, f"Expected compact hospital row height ratio (~4-6%), got {avg_ratio:.3f}"

    out_dir = tmp_path / "mini_hosp"
    zip_out = tmp_path / "mini_hosp.zip"
    rep = generate_hospital_dataset(out_dir, zip_path=zip_out, train_count=3, val_count=2, visual_check_count=1)
    assert rep["passed"] is True
    assert rep["total_images"] == 5
    assert zip_out.is_file()
    with zipfile.ZipFile(zip_out) as zf:
        names = set(zf.namelist())
        assert "data.yaml" in names
        yaml_txt = zf.read("data.yaml").decode("utf-8")
        assert "path: /content/dataset_v2_hospital" in yaml_txt
