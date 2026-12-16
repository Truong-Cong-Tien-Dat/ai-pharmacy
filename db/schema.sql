-- AI Pharmacy – MySQL Schema
-- Theo tài liệu AI_Pharmacy_MVP_Architecture.md, mục 15-28
-- Charset: utf8mb4 để hỗ trợ tiếng Việt có dấu.
--
-- File này chỉ TẠO bảng nếu chưa có — nó KHÔNG xoá database.
-- Việc xoá được quyết định trong setup.sh (mặc định xoá để dữ liệu sạch,
-- đặt KEEP_DATA=1 để giữ), vì vậy file này chạy độc lập vẫn an toàn.
--
-- Vì sao mặc định phải xoá: giữ dữ liệu cũ khiến seed.sql không còn là
-- nguồn sự thật duy nhất — id trùng bản ghi cũ sẽ bị ON DUPLICATE KEY
-- UPDATE ghi đè, làm lệch dữ liệu rồi hỏng khóa ngoại.

CREATE DATABASE IF NOT EXISTS ai_pharmacy
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE ai_pharmacy;

-- =========================================================
-- 17. roles
-- =========================================================
CREATE TABLE IF NOT EXISTS roles (
  id          INT UNSIGNED NOT NULL AUTO_INCREMENT,
  name        VARCHAR(32)  NOT NULL,
  description VARCHAR(255) NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_roles_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =========================================================
-- 16. users
-- =========================================================
CREATE TABLE IF NOT EXISTS users (
  id            INT UNSIGNED NOT NULL AUTO_INCREMENT,
  full_name     VARCHAR(120) NOT NULL,
  email         VARCHAR(160) NOT NULL,
  password_hash VARCHAR(255) NOT NULL,
  phone         VARCHAR(32)  NULL,
  address       TEXT         NULL,
  role_id       INT UNSIGNED NOT NULL,
  is_active     TINYINT(1)   NOT NULL DEFAULT 1,
  created_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
                               ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_users_email (email),
  KEY idx_users_role (role_id),
  CONSTRAINT fk_users_role FOREIGN KEY (role_id)
    REFERENCES roles (id) ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =========================================================
-- 18. medicine_categories
-- =========================================================
CREATE TABLE IF NOT EXISTS medicine_categories (
  id          INT UNSIGNED NOT NULL AUTO_INCREMENT,
  name        VARCHAR(120) NOT NULL,
  description VARCHAR(255) NULL,
  created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_categories_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =========================================================
-- 19. medicines
-- =========================================================
CREATE TABLE IF NOT EXISTS medicines (
  id           INT UNSIGNED NOT NULL AUTO_INCREMENT,
  category_id  INT UNSIGNED NULL,
  name         VARCHAR(200)  NOT NULL,
  generic_name VARCHAR(160)  NULL,
  brand_name   VARCHAR(120)  NULL,
  dosage       VARCHAR(60)   NULL,
  unit         VARCHAR(30)   NOT NULL DEFAULT 'Hộp',
  packaging_spec VARCHAR(120) NULL,
  units_per_pack INT UNSIGNED NULL,
  blisters_per_pack INT UNSIGNED NULL,
  description  TEXT          NULL,
  -- Lưu DECIMAL(15,2) để giá tiền không bị lệch do số thực.
  price        DECIMAL(15,2) NOT NULL DEFAULT 0,
  image_url    VARCHAR(500)  NULL,
  -- Chuẩn hoá phục vụ medicine matching (mục 46): lowercase, bỏ dấu,
  -- bỏ ký hiệu đơn vị. Trường read-only, cập nhật bởi trigger.
  search_key  VARCHAR(255)  NULL,
  is_active    TINYINT(1)    NOT NULL DEFAULT 1,
  created_at   DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at   DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP
                                ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_medicines_category (category_id),
  KEY idx_medicines_active (is_active),
  KEY idx_medicines_search_key (search_key),
  FULLTEXT KEY ft_medicines_name (name, generic_name, brand_name),
  CONSTRAINT fk_medicines_category FOREIGN KEY (category_id)
    REFERENCES medicine_categories (id) ON UPDATE CASCADE
    ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =========================================================
-- 20. inventory
-- 1:1 với medicines (một thuốc có đúng một bản ghi tồn kho)
-- =========================================================
CREATE TABLE IF NOT EXISTS inventory (
  id         INT UNSIGNED NOT NULL AUTO_INCREMENT,
  medicine_id INT UNSIGNED NOT NULL,
  quantity   INT NOT NULL DEFAULT 0,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
                            ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_inventory_medicine (medicine_id),
  CONSTRAINT fk_inventory_medicine FOREIGN KEY (medicine_id)
    REFERENCES medicines (id) ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =========================================================
-- 21. prescriptions  (mục 51: trạng thái scan)
-- =========================================================
CREATE TABLE IF NOT EXISTS prescriptions (
  id         INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id    INT UNSIGNED NOT NULL,
  image_url  VARCHAR(500)  NULL,
  -- UPLOADED | PROCESSING | PROCESSED | CONFIRMED | FAILED
  status     ENUM('UPLOADED','PROCESSING','PROCESSED','CONFIRMED','FAILED')
             NOT NULL DEFAULT 'UPLOADED',
  error_message VARCHAR(500) NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
                           ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_prescriptions_user (user_id),
  KEY idx_prescriptions_status (status),
  CONSTRAINT fk_prescriptions_user FOREIGN KEY (user_id)
    REFERENCES users (id) ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =========================================================
-- 22. prescription_items  (lưu kết quả AI + kết quả matching)
-- =========================================================
CREATE TABLE IF NOT EXISTS prescription_items (
  id                INT UNSIGNED NOT NULL AUTO_INCREMENT,
  prescription_id   INT UNSIGNED NOT NULL,
  -- Dữ liệu thô AI đọc được (mục 41)
  detected_name     VARCHAR(255) NOT NULL,
  detected_quantity INT NOT NULL DEFAULT 1,
  -- Kết quả matching do backend quyết định
  medicine_id       INT UNSIGNED NULL,
  match_score       DECIMAL(5,4) NULL,
  -- Người dùng chỉnh sửa sau khi xem màn hình xác nhận
  confirmed_quantity INT NULL,
  -- MATCHED | PARTIAL_MATCH | NOT_FOUND | CONFIRMED | REJECTED
  status            ENUM('MATCHED','PARTIAL_MATCH','NOT_FOUND',
                          'CONFIRMED','REJECTED')
                    NOT NULL DEFAULT 'NOT_FOUND',
  created_at        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
                              ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_rx_items_prescription (prescription_id),
  KEY idx_rx_items_medicine (medicine_id),
  CONSTRAINT fk_rx_items_prescription FOREIGN KEY (prescription_id)
    REFERENCES prescriptions (id) ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_rx_items_medicine FOREIGN KEY (medicine_id)
    REFERENCES medicines (id) ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =========================================================
-- 23. carts
-- =========================================================
CREATE TABLE IF NOT EXISTS carts (
  id         INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id    INT UNSIGNED NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
                           ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_carts_user (user_id),
  CONSTRAINT fk_carts_user FOREIGN KEY (user_id)
    REFERENCES users (id) ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =========================================================
-- 24. cart_items
-- =========================================================
CREATE TABLE IF NOT EXISTS cart_items (
  id          INT UNSIGNED NOT NULL AUTO_INCREMENT,
  cart_id     INT UNSIGNED NOT NULL,
  medicine_id INT UNSIGNED NOT NULL,
  quantity    INT NOT NULL DEFAULT 1,
  -- Giá tại thời điểm thêm vào giỏ; khi checkout sẽ chốt lại theo giá hiện tại.
  price       DECIMAL(15,2) NOT NULL DEFAULT 0,
  created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
                            ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_cart_items_medicine (cart_id, medicine_id),
  CONSTRAINT fk_cart_items_cart FOREIGN KEY (cart_id)
    REFERENCES carts (id) ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_cart_items_medicine FOREIGN KEY (medicine_id)
    REFERENCES medicines (id) ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =========================================================
-- 25. orders
-- =========================================================
CREATE TABLE IF NOT EXISTS orders (
  id               INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id          INT UNSIGNED NOT NULL,
  -- NULL nếu đơn đến từ giỏ hàng, có giá trị nếu đến từ AI prescription
  prescription_id  INT UNSIGNED NULL,
  -- DRAFT | PENDING_PAYMENT | PENDING_CONFIRMATION | PREPARING | SHIPPING | DELIVERED | CANCELLED
  status           ENUM('DRAFT','PENDING_PAYMENT','PENDING_CONFIRMATION',
                       'PREPARING','SHIPPING','DELIVERED','CANCELLED')
                   NOT NULL DEFAULT 'DRAFT',
  total_amount     DECIMAL(15,2) NOT NULL DEFAULT 0,
  recipient_name   VARCHAR(120) NULL,
  recipient_phone  VARCHAR(32)  NULL,
  shipping_address TEXT NULL,
  issue_status     ENUM('NONE','OPEN','RESOLVED') NOT NULL DEFAULT 'NONE',
  issue_report_text TEXT NULL,
  issue_reported_at DATETIME NULL,
  created_at       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
                                 ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_orders_user (user_id),
  KEY idx_orders_status (status),
  KEY idx_orders_issue_status (issue_status),
  KEY idx_orders_prescription (prescription_id),
  CONSTRAINT fk_orders_user FOREIGN KEY (user_id)
    REFERENCES users (id) ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_orders_prescription FOREIGN KEY (prescription_id)
    REFERENCES prescriptions (id) ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =========================================================
-- 26. order_items
-- medicine_name/unit_price được chốt tại thời điểm tạo order
-- để giá/tên thay đổi về sau không ảnh hưởng lịch sử đơn hàng.
-- =========================================================
CREATE TABLE IF NOT EXISTS order_items (
  id            INT UNSIGNED NOT NULL AUTO_INCREMENT,
  order_id      INT UNSIGNED NOT NULL,
  medicine_id   INT UNSIGNED NULL,
  medicine_name VARCHAR(200) NOT NULL,
  quantity      INT NOT NULL DEFAULT 1,
  unit_price    DECIMAL(15,2) NOT NULL DEFAULT 0,
  total_price   DECIMAL(15,2) NOT NULL DEFAULT 0,
  PRIMARY KEY (id),
  KEY idx_order_items_order (order_id),
  KEY idx_order_items_medicine (medicine_id),
  CONSTRAINT fk_order_items_order FOREIGN KEY (order_id)
    REFERENCES orders (id) ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_order_items_medicine FOREIGN KEY (medicine_id)
    REFERENCES medicines (id) ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =========================================================
-- 27. payments
-- =========================================================
CREATE TABLE IF NOT EXISTS payments (
  id               INT UNSIGNED NOT NULL AUTO_INCREMENT,
  order_id         INT UNSIGNED NOT NULL,
  method           VARCHAR(32) NOT NULL DEFAULT 'MOCK',
  amount           DECIMAL(15,2) NOT NULL DEFAULT 0,
  -- PENDING | SUCCESS | FAILED
  status           ENUM('PENDING','SUCCESS','FAILED') NOT NULL DEFAULT 'PENDING',
  transaction_code VARCHAR(64) NULL,
  created_at       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
                                 ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_payments_order (order_id),
  KEY idx_payments_tx_code (transaction_code),
  CONSTRAINT fk_payments_order FOREIGN KEY (order_id)
    REFERENCES orders (id) ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- =========================================================
-- Refresh tokens cho JWT (mục 52: security cơ bản)
-- Cho phép logout thật sự bằng cách thu hồi token.
-- =========================================================
CREATE TABLE IF NOT EXISTS refresh_tokens (
  id         INT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id    INT UNSIGNED NOT NULL,
  token_hash CHAR(64)     NOT NULL,
  expires_at DATETIME     NOT NULL,
  revoked_at DATETIME     NULL,
  created_at DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_refresh_tokens_hash (token_hash),
  KEY idx_refresh_tokens_user (user_id),
  CONSTRAINT fk_refresh_tokens_user FOREIGN KEY (user_id)
    REFERENCES users (id) ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;