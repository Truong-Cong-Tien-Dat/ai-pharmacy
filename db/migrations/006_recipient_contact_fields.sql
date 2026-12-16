-- Phase 8.1 upgrade: per-order recipient_name & recipient_phone on orders.
-- Do NOT hardcode USE <db>; execute after attesting SELECT DATABASE() on target DB.

ALTER TABLE orders
  ADD COLUMN recipient_name VARCHAR(120) NULL AFTER total_amount,
  ADD COLUMN recipient_phone VARCHAR(32) NULL AFTER recipient_name;

UPDATE orders o
JOIN users u ON u.id = o.user_id
SET o.recipient_name = COALESCE(NULLIF(TRIM(o.recipient_name), ''), u.full_name),
    o.recipient_phone = COALESCE(NULLIF(TRIM(o.recipient_phone), ''), u.phone),
    o.shipping_address = COALESCE(NULLIF(TRIM(o.shipping_address), ''), u.address);
