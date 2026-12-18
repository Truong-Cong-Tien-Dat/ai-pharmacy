-- Bổ sung 5 thuốc mới phục vụ kịch bản demo đơn thuốc bệnh viện thực tế (5/6 dòng khớp hoặc gợi ý, dòng Vinpocetin Letrofam 10mg giữ NOT_FOUND).
-- Chạy an toàn trên cả ai_pharmacy và ai_pharmacy_test sau bước kiểm tra SELECT DATABASE().
-- KHÔNG thêm Vinpocetin / Letrofam hay Tanganil, và KHÔNG đưa Acetylleucine/Tanganil vào cột name của VertiCare 500mg.

INSERT INTO medicines
  (category_id, name, search_key, generic_name, brand_name, dosage, unit,
   packaging_spec, units_per_pack, blisters_per_pack,
   description, price, image_url, is_active,
   sale_classification, classification_source, dosage_form,
   online_sale_allowed, restriction_reason)
SELECT
  5,
  'NITIDINE 150mg',
  'nitidine 150mg',
  'Nizatidin',
  'NITIDINE',
  '150mg',
  'Hộp',
  'Hộp 10 ống',
  10,
  NULL,
  'Công dụng chính: Thuốc kê đơn (Rx) chứa Nizatidin 150mg thuộc nhóm đối kháng thụ thể H2, giúp giảm tiết acid dịch vị trong điều trị loét dạ dày tá tràng và trào ngược dạ dày thực quản.\nCách dùng tham khảo: Thuốc kê đơn — dùng dung dịch uống theo đúng liều lượng và thời điểm bác sĩ chỉ định (thường uống trước bữa ăn).\nLưu ý & Chống chỉ định: Cần khám loại trừ nguy cơ ác tính đường tiêu hóa trước khi dùng; thận trọng ở người suy gan hoặc suy thận.\nBảo quản: Nơi khô mát dưới 30°C, tránh ánh sáng trực tiếp và để xa tầm tay trẻ em.',
  85000.00,
  NULL,
  1,
  'RX',
  'Danh mục thuốc kê đơn bệnh viện (bổ sung demo)',
  'Dung dịch uống (ống)',
  0,
  'Thuốc kê đơn — không bán trực tuyến theo chính sách V5.0'
FROM DUAL
WHERE NOT EXISTS (SELECT 1 FROM medicines WHERE name = 'NITIDINE 150mg');

INSERT INTO medicines
  (category_id, name, search_key, generic_name, brand_name, dosage, unit,
   packaging_spec, units_per_pack, blisters_per_pack,
   description, price, image_url, is_active,
   sale_classification, classification_source, dosage_form,
   online_sale_allowed, restriction_reason)
SELECT
  3,
  'Calcolife 65mg/ml; 10ml',
  'calcolife 65mg/ml; 10ml',
  'Calci lactat pentahydrat',
  'Calcolife',
  '65mg/ml; 10ml',
  'Hộp',
  'Hộp 20 ống uống 10ml',
  20,
  NULL,
  'Công dụng chính: Sản phẩm không kê đơn (OTC) dạng ống uống chứa Calci lactat pentahydrat giúp bổ sung canxi dễ hấp thu, hỗ trợ phát triển hệ xương răng và phòng ngừa thiếu hụt canxi.\nCách dùng tham khảo: Bẻ ống uống trực tiếp vào buổi sáng hoặc trưa theo hướng dẫn trên bao bì; lắc nhẹ trước khi dùng.\nLưu ý & Chống chỉ định: Không dùng cho người tăng canxi huyết, tăng canxi niệu hoặc sỏi thận canxi; uống đủ nước trong ngày.\nBảo quản: Nơi khô ráo dưới 30°C, tránh ánh nắng trực tiếp và không làm đông đá.',
  120000.00,
  NULL,
  1,
  'OTC',
  'Danh mục thuốc không kê đơn (bổ sung demo)',
  'Dung dịch uống (ống)',
  1,
  NULL
FROM DUAL
WHERE NOT EXISTS (SELECT 1 FROM medicines WHERE name = 'Calcolife 65mg/ml; 10ml');

INSERT INTO medicines
  (category_id, name, search_key, generic_name, brand_name, dosage, unit,
   packaging_spec, units_per_pack, blisters_per_pack,
   description, price, image_url, is_active,
   sale_classification, classification_source, dosage_form,
   online_sale_allowed, restriction_reason)
SELECT
  1,
  'Neosamin forte 500mg; 20mg',
  'neosamin forte 500mg; 20mg',
  'Glucosamin hydroclorid + Natri chondroitin sulfat',
  'Neosamin forte',
  '500mg; 20mg',
  'Hộp',
  'Hộp 3 vỉ x 10 viên',
  30,
  3,
  'Công dụng chính: Sản phẩm không kê đơn (OTC) kết hợp Glucosamin hydroclorid 500mg và Natri chondroitin sulfat 20mg hỗ trợ tái tạo mô sụn khớp, tăng tiết dịch khớp và giảm đau nhức do thoái hóa khớp.\nCách dùng tham khảo: Uống 1 viên/lần, ngày 2 lần sau bữa ăn cùng nước lọc; duy trì đều đặn theo liệu trình.\nLưu ý & Chống chỉ định: Thận trọng ở người dị ứng hải sản (tôm, cua) hoặc đang dùng thuốc chống đông máu; không dùng cho phụ nữ có thai.\nBảo quản: Để trong vỉ kín nơi khô thoáng dưới 30°C, tránh ẩm.',
  185000.00,
  NULL,
  1,
  'OTC',
  'Danh mục thuốc không kê đơn (bổ sung demo)',
  'Viên nén',
  1,
  NULL
FROM DUAL
WHERE NOT EXISTS (SELECT 1 FROM medicines WHERE name = 'Neosamin forte 500mg; 20mg');

INSERT INTO medicines
  (category_id, name, search_key, generic_name, brand_name, dosage, unit,
   packaging_spec, units_per_pack, blisters_per_pack,
   description, price, image_url, is_active,
   sale_classification, classification_source, dosage_form,
   online_sale_allowed, restriction_reason)
SELECT
  1,
  'Eu-dexfen 25mg Oral Solution',
  'eu-dexfen 25mg oral solution',
  'Dexketoprofen',
  'Eu-dexfen',
  '25mg',
  'Hộp',
  'Hộp 10 gói',
  10,
  NULL,
  'Công dụng chính: Thuốc kê đơn (Rx) nhóm kháng viêm không steroid (NSAID) chứa Dexketoprofen 25mg dạng gói dung dịch uống giúp giảm nhanh đau cấp tính mức độ nhẹ đến trung bình (đau cơ xương khớp, đau răng, đau bụng kinh).\nCách dùng tham khảo: Thuốc kê đơn — uống trực tiếp từng gói theo đúng liều bác sĩ chỉ định; ưu tiên uống cùng hoặc ngay sau bữa ăn để giảm kích ứng dạ dày.\nLưu ý & Chống chỉ định: Không dùng cho người tiền sử loét dạ dày tá tràng tiến triển, hen suyễn nhạy cảm NSAID, suy thận nặng hoặc phụ nữ mang thai 3 tháng cuối.\nBảo quản: Bảo quản gói nguyên vẹn ở nhiệt độ dưới 30°C, tránh ánh sáng.',
  110000.00,
  NULL,
  1,
  'RX',
  'Danh mục thuốc kê đơn bệnh viện (bổ sung demo)',
  'Dung dịch uống (gói)',
  0,
  'Thuốc kê đơn — không bán trực tuyến theo chính sách V5.0'
FROM DUAL
WHERE NOT EXISTS (SELECT 1 FROM medicines WHERE name = 'Eu-dexfen 25mg Oral Solution');

INSERT INTO medicines
  (category_id, name, search_key, generic_name, brand_name, dosage, unit,
   packaging_spec, units_per_pack, blisters_per_pack,
   description, price, image_url, is_active,
   sale_classification, classification_source, dosage_form,
   online_sale_allowed, restriction_reason)
SELECT
  8,
  'VertiCare 500mg',
  'verticare 500mg',
  'Acetylleucine',
  'VertiCare',
  '500mg',
  'Hộp',
  'Hộp 3 vỉ x 10 viên',
  30,
  3,
  'Công dụng chính: Thuốc kê đơn (Rx) chứa hoạt chất Acetylleucine 500mg dùng điều trị triệu chứng chóng mặt, hoa mắt và rối loạn chức năng tiền đình theo chỉ định bác sĩ.\nCách dùng tham khảo: Thuốc kê đơn — uống nguyên viên với nước vào bữa ăn theo đúng liều lượng và thời gian bác sĩ kê toa.\nLưu ý & Chống chỉ định: Không tự ý tăng giảm liều; thận trọng khi lái xe hoặc vận hành máy móc nếu vẫn còn cảm giác choáng váng, không dùng cho người mẫn cảm với thành phần thuốc.\nBảo quản: Nơi khô ráo, nhiệt độ dưới 30°C, tránh ẩm và ánh nắng trực tiếp.',
  95000.00,
  NULL,
  1,
  'RX',
  'Danh mục thuốc kê đơn bệnh viện (bổ sung demo)',
  'Viên nén',
  0,
  'Thuốc kê đơn — không bán trực tuyến theo chính sách V5.0'
FROM DUAL
WHERE NOT EXISTS (SELECT 1 FROM medicines WHERE name = 'VertiCare 500mg');

INSERT INTO inventory (medicine_id, quantity)
SELECT m.id, 80
FROM medicines m
LEFT JOIN inventory i ON i.medicine_id = m.id
WHERE m.name IN (
  'NITIDINE 150mg',
  'Calcolife 65mg/ml; 10ml',
  'Neosamin forte 500mg; 20mg',
  'Eu-dexfen 25mg Oral Solution',
  'VertiCare 500mg'
)
  AND i.id IS NULL;

UPDATE medicines
SET search_key = LOWER(TRIM(name))
WHERE search_key IS NULL OR search_key = '';
