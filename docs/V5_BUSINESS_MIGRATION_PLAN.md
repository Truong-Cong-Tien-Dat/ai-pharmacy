# V5 business migration plan — test implementation status

Migration 003 was applied only to attested `ai_pharmacy_test` on 2026-11-29. This document retains the original plan and records remaining work; it is not a production migration instruction. The main `ai_pharmacy` database was not changed.

## Data safety and compatibility
Use forward-only migration on `ai_pharmacy_test` after explicit `MYSQL_DATABASE=ai_pharmacy_test` plus actual `SELECT DATABASE()` guard. Do not change main `ai_pharmacy`. Preserve pharmacist accounts, prescription review columns and `prescription_review_audit` rows. Deprecate review endpoints in the new flow only after API compatibility audit; no automatic PHARMACIST→ADMIN promotion. No destructive rollback; rollback is reviewed restore/forward correction from a test backup.

## Schema proposal
Add product online-sale policy independent from `sale_classification`: `online_sale_allowed` default false for all existing rows; `purchase_limit_enabled` default false; nullable positive `max_purchase_quantity`, nullable positive `purchase_limit_days`, nullable `restriction_reason`, source/actor/timestamp and version. Validity: only classified OTC may be online-sale allowed; Rx/UNKNOWN stay blocked regardless of policy values. Quantity unit is the product sale unit (`medicines.unit`) and order snapshots retain that unit. Do not infer conversion among boxes/blisters/tablets. Backfill all existing products as not online-sale allowed pending explicit ADMIN review.

## Eligibility service
One backend service returns allow/deny reason, bought quantity in rolling window, max/remaining quantity, product unit, and next eligible time. Count only successful paid orders, consistently including operational statuses after PAID, excluding canceled/draft/failed. Use payment/order timestamp explicitly and document policy-version behavior for historical orders. Check at cart add/update, manual and prescription order creation, draft continuation, checkout and final pay. Lock a stable user/product row (or dedicated purchase-policy lock row) during final pay so concurrent orders across cart and AI cannot exceed the same limit; validate stock, current price, classification and policy in the same transaction as payment and stock deduction. Retain Phase 1 idempotency/ownership protection.

## Old prescription reviews
Existing approved/rejected history remains readable for audit. New V5 Rx rows can be displayed in scan results but never enter a payable order. New OTC rows may be selected only when online-sale allowed and within limit. `review_status` becomes legacy metadata for pre-V5 records; it never grants Rx purchase under V5. Existing draft orders containing Rx must be blocked at checkout and payment even if previously APPROVED. API must return explicit reason and eligible subset; user confirms any reduced list, never silently drops a row.

## Test gate before UI
Test migration/backfill, role permissions, exact unit and rolling-window boundaries, partial past purchases, cart→AI cross-flow, concurrent final pays, stale drafts/policy changes, price/stock rollback, idempotency, and old pharmacist records. Run all writes on attested `ai_pharmacy_test`. Most of these are now covered in `scripts/v5_policy_integration_test.py`; see HANDOVER for exact PASS evidence and remaining gaps. `PurchasePolicy.ensure` currently throws an error rather than returning a user-facing eligibility summary, so remaining quantity and next eligible time API are still pending.
