-- Forward-only Phase 2 migration. Run only through scripts/apply_test_migration.py
-- after its SELECT DATABASE() guard. Existing classifications remain UNKNOWN.
ALTER TABLE medicines
  ADD COLUMN sale_classification ENUM('UNKNOWN','OTC','RX') NOT NULL DEFAULT 'UNKNOWN',
  ADD COLUMN classification_source VARCHAR(255) NULL,
  ADD COLUMN classified_by INT UNSIGNED NULL,
  ADD COLUMN classified_at DATETIME NULL,
  ADD COLUMN dosage_form VARCHAR(80) NULL,
  ADD CONSTRAINT fk_medicines_classifier FOREIGN KEY (classified_by) REFERENCES users(id) ON DELETE SET NULL;

ALTER TABLE prescriptions
  ADD COLUMN review_status ENUM('NOT_REQUIRED','PENDING_REVIEW','APPROVED','REJECTED','NEEDS_CLARIFICATION') NOT NULL DEFAULT 'PENDING_REVIEW',
  ADD COLUMN content_version INT UNSIGNED NOT NULL DEFAULT 1,
  ADD COLUMN reviewed_version INT UNSIGNED NULL,
  ADD COLUMN reviewed_by INT UNSIGNED NULL,
  ADD COLUMN reviewed_at DATETIME NULL,
  ADD COLUMN review_reason VARCHAR(1000) NULL,
  ADD COLUMN ai_schema_version VARCHAR(16) NULL,
  ADD COLUMN ai_engine VARCHAR(120) NULL,
  ADD COLUMN ai_warnings JSON NULL,
  ADD CONSTRAINT fk_prescriptions_reviewer FOREIGN KEY (reviewed_by) REFERENCES users(id) ON DELETE SET NULL;

ALTER TABLE prescription_items
  MODIFY COLUMN detected_quantity INT NULL DEFAULT NULL,
  ADD COLUMN detected_strength VARCHAR(80) NULL,
  ADD COLUMN detected_unit VARCHAR(30) NULL,
  ADD COLUMN detected_form VARCHAR(80) NULL,
  ADD COLUMN raw_text TEXT NULL,
  ADD COLUMN bbox_json JSON NULL,
  ADD COLUMN warnings_json JSON NULL,
  ADD COLUMN match_status ENUM('MATCHED','PARTIAL_MATCH','NOT_FOUND') NULL;

ALTER TABLE order_items
  ADD COLUMN unit_snapshot VARCHAR(30) NULL,
  ADD COLUMN classification_snapshot ENUM('UNKNOWN','OTC','RX') NOT NULL DEFAULT 'UNKNOWN';

CREATE TABLE prescription_review_audit (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  prescription_id INT UNSIGNED NOT NULL,
  content_version INT UNSIGNED NOT NULL,
  actor_user_id INT UNSIGNED NOT NULL,
  actor_role ENUM('USER','ADMIN','PHARMACIST') NOT NULL,
  decision ENUM('PENDING_REVIEW','APPROVED','REJECTED','NEEDS_CLARIFICATION') NOT NULL,
  reason VARCHAR(1000) NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_review_audit_prescription (prescription_id,created_at),
  CONSTRAINT fk_review_audit_prescription FOREIGN KEY (prescription_id) REFERENCES prescriptions(id) ON DELETE RESTRICT,
  CONSTRAINT fk_review_audit_actor FOREIGN KEY (actor_user_id) REFERENCES users(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Existing orders must be checked for duplicate prescription_id before adding this.
ALTER TABLE orders ADD UNIQUE KEY uq_orders_prescription (prescription_id);
