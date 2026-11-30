-- Sinh tự động bởi tool/generate_password_hash.dart
-- ĐỔI MẬT KHẨU NÀY TRƯỚC KHI ĐƯA LÊN PRODUCTION.
USE ai_pharmacy;

UPDATE users SET password_hash = 'pbkdf2_sha256$210000$148114ad306ef70c1dd287481eb8beec$1f812669e0b6bedd69c44026013ac342a749065d4b7a51ac18659c1a9cb73832' WHERE email = 'admin@aipharmacy.vn';
UPDATE users SET password_hash = 'pbkdf2_sha256$210000$c1a2e46712c33a70f9fa842838390ce4$b4509a4bc4e7606c368a0af59bf509134e6caba3e70c32a47d3a1832231ff943' WHERE email = 'pharmacist@aipharmacy.vn';
UPDATE users SET password_hash = 'pbkdf2_sha256$210000$4d0c4f00d2146fa6abfa8f142697ffd9$82ae1e796fce862963f1c25dafab38e90c5d4076951e0d4571d9a2c91de7c4e7' WHERE email = 'user@aipharmacy.vn';
