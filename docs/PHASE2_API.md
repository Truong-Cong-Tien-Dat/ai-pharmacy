# Phase 2 API and AI contract

Base path: `/api/v1`. Authentication uses the existing Bearer token. All errors use the existing `{error: {code, message}}` envelope; clients must handle HTTP status as well as code.

## Catalog and roles

- `GET /medicines`, `GET /medicines/{id}` expose `sale_classification` (`UNKNOWN`, `OTC`, `RX`) and `dosage_form`. Existing and newly created products default to `UNKNOWN`.
- `POST /medicines`, `PUT /medicines/{id}` require ADMIN. Setting `OTC` or `RX` requires `classification_source`; the server records the actor and time. A classification is a curated assertion, never an AI result.
- ADMIN controls catalog and order operations. PHARMACIST alone accesses the review queue and decides on prescriptions. USER owns their cart, orders and prescriptions. ADMIN cannot view clinical source images or approve a prescription.

## Printed scan and confirmation

- `POST /prescriptions/scan` accepts a printed prescription image. Its response contains a private `image_url` pointing to `GET /prescriptions/{id}/image`; the owner or a PHARMACIST can retrieve it with a Bearer token. It is served with `Cache-Control: private, no-store`.
- `GET /prescriptions/{id}` includes `review_status`, `content_version`, `reviewed_version`, reviewer metadata and rows with nullable `detected_quantity`, `detected_strength`, `detected_unit`, `detected_form`, `raw_text`, bbox and warnings. A missing quantity stays null.
- `POST /prescriptions/{id}/confirm` accepts every row as `{item_id, medicine_id, quantity}`. `medicine_id: null` omits the row. Selected rows need a positive user supplied quantity. The server checks ownership, full row membership, identity, strength, form and unit, then invalidates prior review and increments `content_version`. A corrected prescription in `NEEDS_CLARIFICATION` or `REJECTED` may be confirmed again; its existing DRAFT order is rebuilt in the same transaction.
- `POST /prescriptions/{id}/create-order` saves a DRAFT linked order. A duplicate is rejected. The draft cannot check out or pay if it contains RX or UNKNOWN products without an approval for its current content version.

## Pharmacist review

- `GET /pharmacist/prescriptions` returns the pending/clarification queue to PHARMACIST.
- `POST /pharmacist/prescriptions/{id}/review` takes `{decision, content_version, reason}`. Decisions: `APPROVED`, `REJECTED`, `NEEDS_CLARIFICATION`. A reason is required for rejection/clarification. Stale versions, missing source image and invalid selected rows are rejected. Each decision writes `prescription_review_audit`.
- Approval is invalidated when the user reconfirms content. Checkout and payment independently recheck the current review version, product classification, active status, price and stock. Direct API calls do not bypass the gate. Manual cart creation accepts only OTC products; RX/UNKNOWN cart contents cannot become an order by this route.

Important error codes include `PRESCRIPTION_REVIEW_REQUIRED`, `MEDICINE_CLASSIFICATION_UNKNOWN`, `REVIEW_VERSION_MISMATCH`, `REVIEW_REASON_REQUIRED`, `REVIEW_ITEMS_INVALID`, `PRESCRIPTION_IMAGE_REQUIRED` and `INVALID_PRESCRIPTION_STATUS`. Other price/stock and ownership errors retain the Phase 1 response contract.

## AI service v2

FastAPI scan output identifies `schema_version: "2.0"`, `status: "review_required"`, and `engine` (mode/detector/OCR). Each `medicine_row` carries stable row order/ID, raw text and nullable name, strength, dispense quantity, unit and form, plus warnings and optional bbox. The backend performs catalog matching; AI never returns a product ID, sale eligibility, prescription approval, substitution or inferred dose. `match_score` is only a candidate ranking signal.

Pipeline architecture: image validation → preprocessing → YOLOv8 medicine row detection → text line segmentation → VietOCR → parser → validation → JSON. One medicine row may span several text lines. Missing OCR/model readiness is surfaced; test fixtures and mock mode are labelled, with no real recognition accuracy claim.
