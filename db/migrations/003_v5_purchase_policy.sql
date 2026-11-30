-- V5 forward-only. Apply only to attested ai_pharmacy_test.
-- Existing products remain unavailable for online purchase until ADMIN review.
ALTER TABLE medicines
  ADD COLUMN online_sale_allowed TINYINT(1) NOT NULL DEFAULT 0,
  ADD COLUMN purchase_limit_enabled TINYINT(1) NOT NULL DEFAULT 0,
  ADD COLUMN max_purchase_quantity INT UNSIGNED NULL,
  ADD COLUMN purchase_limit_days INT UNSIGNED NULL,
  ADD COLUMN restriction_reason VARCHAR(500) NULL,
  ADD COLUMN policy_updated_by INT UNSIGNED NULL,
  ADD COLUMN policy_updated_at DATETIME NULL,
  ADD CONSTRAINT fk_medicines_policy_actor FOREIGN KEY (policy_updated_by) REFERENCES users(id) ON DELETE SET NULL;
CREATE INDEX idx_orders_user_status_created ON orders(user_id,status,created_at);
CREATE INDEX idx_order_items_medicine_order ON order_items(medicine_id,order_id);
