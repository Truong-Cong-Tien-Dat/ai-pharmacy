-- AI Pharmacy – Seed data cho MVP
-- Mật khẩu mọi tài khoản: Password123
-- Hash format: pbkdf2_sha256$210000$<salt_hex>$<hash_hex>
-- (xem backend/lib/src/utils/password.dart)

USE ai_pharmacy;

-- ---------------------------------------------------------------
-- roles (mục 17)
-- ---------------------------------------------------------------
INSERT INTO roles (id, name, description) VALUES
  (1, 'USER',       'Khách hàng'),
  (2, 'ADMIN',      'Quản trị viên'),
  (3, 'PHARMACIST', 'Dược sĩ')
ON DUPLICATE KEY UPDATE description = VALUES(description);

-- ---------------------------------------------------------------
-- users (mục 16)
-- ---------------------------------------------------------------
-- ID cố định để các bảng khác tham chiếu ổn định:
--   1 = admin, 2 = pharmacist, 3 = khách hàng (dùng cho carts).
INSERT INTO users (id, full_name, email, password_hash, phone, address, role_id) VALUES
  (1, 'Quản trị hệ thống', 'admin@aipharmacy.vn',
   'pbkdf2_sha256$210000$5f4dcc3b5aa765d61d8327deb882cf99$0d0b2b1c3ea7ce4e0a29c53a9d78a8e6a1a4f3f0f2b6d5c8e7a9b0c1d2e3f40',
   '0900000001', '123 Nguyễn Huệ, Quận 1, TP.HCM', 2),
  (2, 'Dược sĩ Lan', 'pharmacist@aipharmacy.vn',
   'pbkdf2_sha256$210000$5f4dcc3b5aa765d61d8327deb882cf99$0d0b2b1c3ea7ce4e0a29c53a9d78a8e6a1a4f3f0f2b6d5c8e7a9b0c1d2e3f40',
   '0900000002', '456 Lê Lợi, Quận 1, TP.HCM', 3),
  (3, 'Nguyễn Văn A', 'user@aipharmacy.vn',
   'pbkdf2_sha256$210000$5f4dcc3b5aa765d61d8327deb882cf99$0d0b2b1c3ea7ce4e0a29c53a9d78a8e6a1a4f3f0f2b6d5c8e7a9b0c1d2e3f40',
   '0900000003', '789 Hai Bà Trưng, Quận 3, TP.HCM', 1)
ON DUPLICATE KEY UPDATE
  full_name = VALUES(full_name),
  role_id   = VALUES(role_id);

-- ---------------------------------------------------------------
-- medicine_categories (mục 18)
-- ---------------------------------------------------------------
INSERT INTO medicine_categories (id, name, description) VALUES
  (1, 'Giảm đau - Hạ sốt',  'Thuốc giảm đau, hạ sốt thông thường'),
  (2, 'Kháng sinh',         'Thuốc kháng sinh, cần kê đơn bác sĩ'),
  (3, 'Vitamin - Khoáng chất','Bổ sung vitamin và khoáng chất'),
  (4, 'Hô hấp',             'Thuốc điều trị bệnh hô hấp'),
  (5, 'Tiêu hóa',           'Thuốc hỗ trợ tiêu hóa, dạ dày'),
  (6, 'Dị ứng',             'Thuốc chống dị ứng, kháng histamin'),
  (7, 'Tim mạch - Huyết áp', 'Thuốc tim mạch và huyết áp'),
  (8, 'Mắt - Tai - Mũi',    'Thuốc nhỏ mắt, tai, mũi')
ON DUPLICATE KEY UPDATE description = VALUES(description);

-- ---------------------------------------------------------------
-- medicines (mục 19) — search_key sẽ được sinh tự động bởi
-- trigger normalize_medicine_search_key ở cuối file.
-- ---------------------------------------------------------------
INSERT INTO medicines
  (id, category_id, name, generic_name, brand_name, dosage, unit, description, price, image_url, is_active)
VALUES
  (1, 1, 'Paracetamol Stella 500mg', 'Paracetamol', 'Stella', '500mg', 'Hộp',
   'Giảm đau, hạ sốt, đau đầu, đau cơ.', 40000, NULL, 1),
  (2, 1, 'Panadol Extra 500mg', 'Paracetamol', 'Panadol', '500mg', 'Hộp',
   'Giảm đau, hạ sốt nhanh.', 35000, NULL, 1),
  (3, 1, 'Paracetamol 650mg Effervescent', 'Paracetamol', 'Oxypara', '650mg', 'Hộp',
   'Dạng sủi, tan nhanh.', 45000, NULL, 1),
  (4, 2, 'Amoxicillin ABC 500mg', 'Amoxicillin', 'ABC', '500mg', 'Hộp',
   'Kháng sinh nhóm beta-lactam. Cần kê đơn.', 62000, NULL, 1),
  (5, 2, 'Amoxicillin XYZ 500mg', 'Amoxicillin', 'XYZ', '500mg', 'Hộp',
   'Kháng sinh nhóm beta-lactam. Cần kê đơn.', 58000, NULL, 1),
  (6, 2, 'Augmentin 625mg', 'Amoxicillin + Clavulanic acid', 'GSK', '625mg', 'Hộp',
   'Kháng sinh phối hợp. Cần kê đơn.', 145000, NULL, 1),
  (7, 2, 'Azithromycin 500mg', 'Azithromycin', 'Zithromax', '500mg', 'Hộp',
   'Kháng sinh nhóm macrolid. Cần kê đơn.', 98000, NULL, 1),
  (8, 3, 'Vitamin C Stella 500mg', 'Vitamin C (Acid ascorbic)', 'Stella', '500mg', 'Hộp',
   'Bổ sung vitamin C, tăng đề kháng.', 35000, NULL, 1),
  (9, 3, 'Vitamin C 1000mg Effervescent', 'Vitamin C', 'C Eff', '1000mg', 'Tuýp',
   'Vitamin C dạng sủi 1000mg.', 48000, NULL, 1),
  (10, 3, 'Vitamin B1 100mg', 'Thiamine', 'B1', '100mg', 'Hộp',
   'Bổ sung vitamin B1.', 25000, NULL, 1),
  (11, 3, 'Canxi + Vitamin D', 'Calcium + Cholecalciferol', 'Osteo', '600mg', 'Hộp',
   'Bổ sung canxi và vitamin D.', 79000, NULL, 1),
  (12, 4, 'Siro ho bổ phếi', 'Dược liệu', 'Phế Phì', NULL, 'Chai',
   'Siro long dẹp dùng cho trẻ em.', 55000, NULL, 1),
  (13, 4, 'Paracetamol Sirup 60ml', 'Paracetamol', 'Stella', NULL, 'Chai',
   'Hạ sốt dạng siru cho trẻ em.', 38000, NULL, 1),
  (14, 4, 'Nước súi miệng Vitas', 'Sát khuẩn', 'Vitas', NULL, 'Chai 250ml',
   'Nước súi miệng sát khuẩn.', 32000, NULL, 1),
  (15, 5, 'Men tiêu hóa Imodium', 'Loperamide', 'Imodium', '2mg', 'Hộp',
   'Cầm tiêu chảy cấp.', 42000, NULL, 1),
  (16, 5, 'Gastrolyt-M', 'Salbutamol + Kẽm', 'Dom pharm', NULL, 'Hộp',
   'Dùng khi đầy bụng, khó tiêu.', 29000, NULL, 1),
  (17, 6, 'Loratadine 10mg', 'Loratadine', 'Claritin', '10mg', 'Hộp',
   'Chống dị ứng, giảm ngứa.', 33000, NULL, 1),
  (18, 6, 'Cetirizine 10mg', 'Cetirizine', 'Zyrtec', '10mg', 'Hộp',
   'Chống dị ứng, chống hắt hơi sổ mũi.', 27000, NULL, 1),
  (19, 7, 'Amlodipine 5mg', 'Amlodipine', 'Norvasc', '5mg', 'Hộp',
   'Điều trị tăng huyết áp. Cần kê đơn.', 56000, NULL, 1),
  (20, 7, 'Losartan 50mg', 'Losartan', 'Cozaar', '50mg', 'Hộp',
   'Điều trị tăng huyết áp. Cần kê đơn.', 72000, NULL, 1),
  (21, 8, 'Nước mắt nhân tạo', 'Carboxymethylcellulose', 'Refresh', NULL, 'Chai 10ml',
   'Bổ sung độ ẩm cho mắt khô.', 45000, NULL, 1),
  (22, 8, 'Xịt mũi Fluticasone', 'Fluticasone', 'Flonase', '50mcg', 'Họp',
   'Xịt mũi chống viêm. Cần kê đơn.', 89000, NULL, 1),
  (23, 5, 'Omeprazole 20mg', 'Omeprazole', 'Prilosec', '20mg', 'Hộp',
   'Chống loét dạ dày tá tràng. Cần kê đơn.', 45000, NULL, 1),
  (24, 4, 'Salbutamol inhaler', 'Salbutamol', 'Ventolin', '100mcg', 'Bình xịt',
   'Thuốc hen suyễn. Cần kê đơn.', 89000, NULL, 1)
ON DUPLICATE KEY UPDATE
  name         = VALUES(name),
  price        = VALUES(price),
  description  = VALUES(description),
  is_active    = VALUES(is_active);

-- ---------------------------------------------------------------
-- inventory (mục 20)
-- MED005 và MED006 để tồn thấp để demo trạng thái thiếu hàng (mục 49).
-- ---------------------------------------------------------------
INSERT INTO inventory (medicine_id, quantity) VALUES
  (1, 250), (2, 180), (3, 95),
  (4, 8),    (5, 120), (6, 60), (7, 45),
  (8, 300), (9, 210), (10, 160), (11, 90),
  (12, 75), (13, 130), (14, 200),
  (15, 110), (16, 85),
  (17, 240), (18, 190),
  (19, 65), (20, 50),
  (21, 140), (22, 35),
  (23, 88), (24, 26)
ON DUPLICATE KEY UPDATE quantity = VALUES(quantity);

-- ---------------------------------------------------------------
-- carts (mục 23-24) — cart rỗng cho user id 3
-- ---------------------------------------------------------------
INSERT INTO carts (id, user_id) VALUES (1, 3)
ON DUPLICATE KEY UPDATE user_id = VALUES(user_id);

-- ---------------------------------------------------------------
-- Trigger: tự sinh search_key phục vụ medicine matching
-- Chỉ lower-case + gọi hàm của ứng dụng không làm được bằng SQL,
-- nên ở đây chuẩn hoá ở mức cơ bản (lower + bỏ khoảng trắng thừa);
-- phần bỏ dấu/ký hiệu đơn vị do backend chuẩn hoá khi matching.
-- ---------------------------------------------------------------
DROP TRIGGER IF EXISTS normalize_medicine_search_key;

DELIMITER $$
CREATE TRIGGER normalize_medicine_search_key
BEFORE INSERT ON medicines
FOR EACH ROW
BEGIN
  SET NEW.search_key = LOWER(TRIM(NEW.name));
END$$

CREATE TRIGGER normalize_medicine_search_key_update
BEFORE UPDATE ON medicines
FOR EACH ROW
BEGIN
  IF NOT (NEW.name <=> OLD.name) THEN
    SET NEW.search_key = LOWER(TRIM(NEW.name));
  END IF;
END$$
DELIMITER ;

-- Cập nhật lại search_key cho các bản ghi đã có.
UPDATE medicines
SET search_key = LOWER(TRIM(name))
WHERE search_key IS NULL OR search_key <> LOWER(TRIM(name));