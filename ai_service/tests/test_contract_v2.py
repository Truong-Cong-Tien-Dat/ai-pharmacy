"""Printed-prescription contract checks; no model accuracy claim."""
from app.parsing import parse_lines
from app.engines import EngineResult
from app.pipeline import to_response


def test_missing_quantity_is_null_with_warning():
    rows = parse_lines(['Paracetamol 500mg uống 1 viên/lần'])
    assert len(rows) == 1
    assert rows[0].quantity is None
    assert rows[0].strength == '500mg'
    assert 'QUANTITY_UNCERTAIN' in rows[0].warnings


def test_explicit_dispense_quantity_and_unit_are_separate_from_strength():
    rows = parse_lines(['Paracetamol 500mg | SL: 10 viên'])
    assert rows[0].strength == '500mg'
    assert rows[0].quantity == 10
    assert rows[0].unit == 'viên'
    assert rows[0].raw_text


def test_response_identifies_fallback_and_has_no_catalog_decision():
    result = EngineResult(lines=['Paracetamol 500mg'], engine='rapidocr')
    result.medicines = parse_lines(result.lines)
    payload = to_response(result)
    assert payload['schema_version'] == '2.0'
    assert payload['status'] == 'review_required'
    assert payload['engine']['mode'] == 'fallback'
    assert payload['medicines'][0]['quantity'] is None
    assert 'medicine_id' not in payload['medicines'][0]
    assert 'price' not in payload['medicines'][0]
