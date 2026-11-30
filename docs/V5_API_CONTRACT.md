# V5 purchase contract (test implementation)

This contract describes the backend code tested against `ai_pharmacy_test`. It does not imply a production database migration or verified clinical classification.

## Roles

- `USER` may use customer cart, order create/checkout/pay and prescription upload/confirm/create-order routes.
- `ADMIN` may configure medicine classification and online-sale policy. ADMIN cannot act as a customer through those purchase routes.
- Historical `PHARMACIST` accounts remain stored and can sign in, but cannot configure policy or start a V5 customer purchase. `POST /api/v1/pharmacist/prescriptions/{id}/review` returns HTTP 410 `REVIEW_WORKFLOW_RETIRED`; historical rows are retained. The old read-only image/queue routes have not yet been retired.

## Medicine policy

Medicine responses include `sale_classification` (`UNKNOWN`, `OTC`, `RX`), `online_sale_allowed`, `purchase_limit_enabled`, `max_purchase_quantity`, `purchase_limit_days`, `restriction_reason` and the existing sale `unit`. New or migrated products default to online sale disabled. ADMIN `POST/PUT /api/v1/medicines` controls policy. Enabling online sale for a non-OTC classification is rejected; backend purchase checks classification independently so an old `online_sale_allowed=1` value never makes Rx payable.

The purchase limit is measured in the product's sale unit (`medicines.unit`) across successful payments for the same buyer and product in the configured rolling number of days. At final payment the backend serializes a buyer's orders and rechecks policy, current price and stock in a transaction. A changed historical unit fails closed instead of converting boxes, strips or tablets.

## Purchase endpoints

- `POST /api/v1/cart/items`, cart quantity updates: reject ineligible product/quantity.
- `POST /api/v1/orders`: creates `PENDING_PAYMENT` from cart after policy/price/stock checks.
- `POST /api/v1/prescriptions/{id}/create-order`: creates `DRAFT` only from user-confirmed eligible items. A confirmed Rx item cannot create a new online order.
- `POST /api/v1/orders/{id}/checkout`: rechecks a draft before moving it to `PENDING_PAYMENT`.
- `POST /api/v1/orders/{id}/pay`: final atomic recheck, inventory decrement and successful mock payment. The only supported `method` is `MOCK`; another value returns 400 `UNSUPPORTED_PAYMENT_METHOD` without changing the order.

All endpoints use the normal `{success, data}` or `{success:false,error:{code,message,details?}}` envelope. Ownership is enforced by user ID. Important 409 codes: `RX_ONLINE_PURCHASE_PROHIBITED`, `MEDICINE_CLASSIFICATION_UNKNOWN`, `ONLINE_SALE_PROHIBITED`, `INVALID_PURCHASE_POLICY`, `PURCHASE_LIMIT_REACHED`, `PURCHASE_UNIT_CHANGED`, `PRICE_CHANGED`, `ALREADY_PAID`. `PURCHASE_LIMIT_REACHED` details contain `medicine_id`, `unit`, `max_quantity`, `already_purchased`, `remaining_quantity` and `period_days`. Stock shortage is HTTP 422 `INSUFFICIENT_STOCK`.

## Buyer eligibility preview

`GET /api/v1/medicines/{id}/eligibility?quantity=1` is a read-only USER endpoint. Its `data` object contains `can_purchase`, `reason_code`, `message`, `requested_quantity`, `unit`, `purchase_limit_enabled`, `max_quantity`, `period_days`, `already_purchased`, `remaining_quantity`, `next_eligible_local_at` and `utc_offset_minutes`. The next eligible value is shown only when the requested quantity exceeds the rolling limit; it is a MySQL local datetime accompanied by the server offset at evaluation time. The frontend must display the unit/period returned by the backend, never Figma's fixed “vỉ / 30 ngày”. This preview is advisory; all write endpoints repeat the authoritative check.

The test DB uses MySQL `SYSTEM` timezone (`+07` when checked on 2026-11-29); payment timestamps and `NOW()` cutoff are evaluated on MySQL connections in the same session timezone. Migration to a different MySQL timezone requires an explicit timestamp policy and historical-data review. Existing historical paid rows without a unit snapshot fail closed when a limit is enabled; no box/strip/tablet conversion is inferred.
