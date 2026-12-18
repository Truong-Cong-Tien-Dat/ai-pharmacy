-- Bổ sung ảnh sản phẩm lưu local cho 5 thuốc mới (tổng 29/29 thuốc đều có ảnh).
-- Chạy an toàn trên cả ai_pharmacy và ai_pharmacy_test (idempotent theo cột name).

UPDATE medicines
SET image_url = '/files/medicines/nitidine-150mg.jpg'
WHERE name = 'NITIDINE 150mg';

UPDATE medicines
SET image_url = '/files/medicines/calcolife-65mg-ml.jpg'
WHERE name = 'Calcolife 65mg/ml; 10ml';

UPDATE medicines
SET image_url = '/files/medicines/neosamin-forte.jpg'
WHERE name = 'Neosamin forte 500mg; 20mg';

UPDATE medicines
SET image_url = '/files/medicines/eu-dexfen-25mg.jpg'
WHERE name = 'Eu-dexfen 25mg Oral Solution';

UPDATE medicines
SET image_url = '/files/medicines/verticare-500mg.png'
WHERE name = 'VertiCare 500mg';
