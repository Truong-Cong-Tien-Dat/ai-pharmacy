-- Phase 8 / V5.1 upgrade: QR/COD payments, 4-step Shopee order tracking, and issue reporting.
-- Do NOT hardcode USE <db>; execute after attesting SELECT DATABASE() on target DB.

ALTER TABLE orders
  MODIFY COLUMN status ENUM(
    'DRAFT',
    'PENDING_PAYMENT',
    'PAID',
    'PROCESSING',
    'COMPLETED',
    'PENDING_CONFIRMATION',
    'PREPARING',
    'SHIPPING',
    'DELIVERED',
    'CANCELLED'
  ) NOT NULL DEFAULT 'DRAFT';

UPDATE orders SET status = 'PENDING_CONFIRMATION' WHERE status = 'PAID';
UPDATE orders SET status = 'PREPARING' WHERE status = 'PROCESSING';
UPDATE orders SET status = 'DELIVERED' WHERE status = 'COMPLETED';

ALTER TABLE orders
  MODIFY COLUMN status ENUM(
    'DRAFT',
    'PENDING_PAYMENT',
    'PENDING_CONFIRMATION',
    'PREPARING',
    'SHIPPING',
    'DELIVERED',
    'CANCELLED'
  ) NOT NULL DEFAULT 'DRAFT',
  ADD COLUMN issue_status ENUM('NONE','OPEN','RESOLVED') NOT NULL DEFAULT 'NONE' AFTER shipping_address,
  ADD COLUMN issue_report_text TEXT NULL AFTER issue_status,
  ADD COLUMN issue_reported_at DATETIME NULL AFTER issue_report_text,
  ADD KEY idx_orders_issue_status (issue_status);

ALTER TABLE payments
  ADD KEY idx_payments_tx_code (transaction_code);
