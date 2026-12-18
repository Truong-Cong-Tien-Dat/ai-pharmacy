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
   'Công dụng chính: Thuốc không kê đơn (OTC) chứa Paracetamol 500mg giúp giảm đau nhẹ đến vừa (đau đầu, đau răng, đau cơ khớp, đau bụng kinh) và hỗ trợ hạ sốt hiệu quả.\nCách dùng tham khảo: Người lớn và trẻ em từ 12 tuổi trở lên uống 1–2 viên mỗi 4–6 giờ khi cần, không quá 8 viên (4g Paracetamol) trong 24 giờ; đọc kỹ hướng dẫn sử dụng trên bao bì.\nLưu ý & Chống chỉ định: Thận trọng ở người suy gan, suy thận nặng hoặc người uống rượu bia thường xuyên; tránh dùng đồng thời với các chế phẩm khác có chứa Paracetamol để ngăn quá liều. Ngừng thuốc và hỏi bác sĩ nếu sốt cao kéo dài quá 3 ngày.\nBảo quản: Nơi khô ráo, nhiệt độ dưới 30°C, tránh ánh sáng trực tiếp và để xa tầm tay trẻ em.', 40000, '/files/medicines/real_01_paracetamol_stella.jpg', 1),
  (2, 1, 'Panadol Extra 500mg', 'Paracetamol', 'Panadol', '500mg', 'Hộp',
   'Công dụng chính: Thuốc không kê đơn (OTC) phối hợp Paracetamol 500mg giúp hạ sốt nhanh và giảm các cơn đau đầu, đau nửa đầu, đau nhức cơ thể hiệu quả.\nCách dùng tham khảo: Uống 1–2 viên với nước lọc sau khi ăn nếu dạ dày nhạy cảm, khoảng cách tối thiểu giữa hai lần uống là 4–6 giờ và không vượt quá liều khuyến cáo hàng ngày.\nLưu ý & Chống chỉ định: Không dùng cho người mẫn cảm với Paracetamol hoặc người suy gan nặng; hạn chế đồ uống chứa cồn và caffeine khi đang sử dụng thuốc. Sản phẩm áp dụng giới hạn mua trực tuyến tối đa 2 Hộp trong 7 ngày.\nBảo quản: Giữ trong vỉ kín ở nơi thoáng mát dưới 30°C, tránh ẩm ướt.', 35000, '/files/medicines/real_02_panadol_extra.jpg', 1),
  (3, 1, 'Paracetamol 650mg Effervescent', 'Paracetamol', 'Oxypara', '650mg', 'Hộp',
   'Công dụng chính: Viên sủi Paracetamol 650mg (OTC) tan nhanh trong nước, giúp hấp thu nhanh để hạ sốt và giảm đau cấp tính.\nCách dùng tham khảo: Hòa tan hoàn toàn 1 viên trong khoảng 150–200ml nước đun sôi để nguội trước khi uống; lặp lại sau mỗi 4–6 giờ nếu cần, tối đa 4g Paracetamol/ngày ở người trưởng thành.\nLưu ý & Chống chỉ định: Lưu ý hàm lượng natri trong viên sủi đối với người tăng huyết áp hoặc cần ăn nhạt; không dùng quá liều quy định hoặc phối hợp thêm thuốc cảm cúm chứa Paracetamol.\nBảo quản: Đóng kín tuýp/vỉ ngay sau khi lấy viên để tránh hút ẩm, bảo quản dưới 30°C.', 45000, '/files/medicines/real_03_paracetamol_eff.jpg', 1),
  (4, 2, 'Amoxicillin ABC 500mg', 'Amoxicillin', 'ABC', '500mg', 'Hộp',
   'Công dụng chính: Kháng sinh kê đơn (Rx) nhóm beta-lactam chứa Amoxicillin 500mg, được chỉ định điều trị các nhiễm khuẩn đường hô hấp, tai mũi họng, tiết niệu và da mô mềm do vi khuẩn nhạy cảm.\nCách dùng tham khảo: Thuốc kê đơn — chỉ sử dụng đúng liều lượng, số lần uống và đủ thời gian liệu trình do bác sĩ kê đơn; không tự ý ngừng thuốc giữa chừng.\nLưu ý & Chống chỉ định: Chống chỉ định tuyệt đối ở người có tiền sử dị ứng với Penicillin hoặc Cephalosporin; báo ngay cho bác sĩ nếu nổi mề đay, khó thở hoặc tiêu chảy kéo dài. Sản phẩm Rx không hỗ trợ thanh toán trực tuyến.\nBảo quản: Nơi khô ráo dưới 30°C, tránh ánh nắng trực tiếp và xa tầm tay trẻ em.', 62000, '/files/medicines/real_04_amoxicillin_abc.jpg', 1),
  (5, 2, 'Amoxicillin XYZ 500mg', 'Amoxicillin', 'XYZ', '500mg', 'Hộp',
   'Công dụng chính: Kháng sinh kê đơn (Rx) chứa hoạt chất Amoxicillin 500mg dạng viên nang dùng trong điều trị nhiễm khuẩn nhạy cảm như viêm xoang, viêm phế quản, viêm họng do vi khuẩn.\nCách dùng tham khảo: Thuốc kê đơn — dùng theo đúng đơn thuốc của bác sĩ; nuốt nguyên viên nang với nước lọc, có thể uống trước hoặc sau bữa ăn theo hướng dẫn y tế.\nLưu ý & Chống chỉ định: Không dùng cho người dị ứng kháng sinh nhóm beta-lactam hoặc bệnh nhân tăng bạch cầu đơn nhân nhiễm khuẩn; thận trọng ở người suy thận. Thuốc kê đơn không bán trực tuyến trên hệ thống.\nBảo quản: Để trong bao bì gốc nơi khô mát dưới 30°C.', 58000, '/files/medicines/real_05_amoxicillin_xyz.jpg', 1),
  (6, 2, 'Augmentin 625mg', 'Amoxicillin + Clavulanic acid', 'GSK', '625mg', 'Hộp',
   'Công dụng chính: Kháng sinh kê đơn (Rx) phối hợp Amoxicillin và Acid Clavulanic 625mg giúp mở rộng phổ kháng khuẩn đối với các chủng vi khuẩn tiết beta-lactamase.\nCách dùng tham khảo: Thuốc kê đơn — sử dụng tuân thủ chặt chẽ chỉ định về liều dùng và khoảng cách giờ uống của bác sĩ (thường uống vào đầu bữa ăn để giảm kích ứng tiêu hóa).\nLưu ý & Chống chỉ định: Chống chỉ định ở người dị ứng Penicillin hoặc từng có tiền sử vàng da/rối loạn chức năng gan liên quan Amoxicillin-Clavulanate. Không tự mua hoặc dùng lại đơn cũ; hệ thống khóa thanh toán trực tuyến đối với thuốc Rx.\nBảo quản: Bảo quản nơi khô ráo dưới 25–30°C trong vỉ ép kín chống ẩm.', 145000, '/files/medicines/real_06_augmentin_625.jpg', 1),
  (7, 2, 'Azithromycin 500mg', 'Azithromycin', 'Zithromax', '500mg', 'Hộp',
   'Công dụng chính: Kháng sinh kê đơn (Rx) nhóm macrolid chứa Azithromycin 500mg, dùng trong điều trị nhiễm khuẩn hô hấp trên/dưới, viêm phổi cộng đồng hoặc nhiễm khuẩn da theo chẩn đoán bác sĩ.\nCách dùng tham khảo: Thuốc kê đơn — uống 1 lần mỗi ngày đúng số ngày theo đơn bác sĩ; đọc kỹ tờ hướng dẫn kèm theo để tránh tương tác với thuốc kháng acid chứa nhôm/magnesi.\nLưu ý & Chống chỉ định: Thận trọng ở người có bệnh lý gan mật, rối loạn nhịp tim hoặc kéo dài khoảng QT; ngừng thuốc và liên hệ cơ sở y tế nếu có phản ứng dị ứng nghiêm trọng. Sản phẩm Rx không hỗ trợ đặt mua trực tuyến.\nBảo quản: Nhiệt độ phòng dưới 30°C, tránh ẩm và ánh sáng.', 98000, '/files/medicines/real_07_azithromycin_500.jpg', 1),
  (8, 3, 'Vitamin C Stella 500mg', 'Vitamin C (Acid ascorbic)', 'Stella', '500mg', 'Hộp',
   'Công dụng chính: Sản phẩm không kê đơn (OTC) bổ sung Vitamin C 500mg giúp tăng cường sức đề kháng, chống oxy hóa và hỗ trợ phục hồi sức khỏe khi mệt mỏi hoặc thiếu hụt vitamin C.\nCách dùng tham khảo: Người lớn uống 1 viên mỗi ngày sau bữa ăn sáng hoặc trưa với nhiều nước; không nên uống vào buổi tối muộn để tránh gây khó ngủ nhẹ ở người nhạy cảm.\nLưu ý & Chống chỉ định: Người có tiền sử sỏi thận oxalat, bệnh G6PD hoặc thừa sắt (thalassemia) cần hỏi ý kiến bác sĩ trước khi bổ sung liều cao; không dùng vượt quá nhu cầu khuyến nghị hàng ngày.\nBảo quản: Đựng trong hộp kín nơi khô ráo, tránh nắng và nhiệt độ trên 30°C.', 35000, '/files/medicines/real_08_vitamin_c_500.jpg', 1),
  (9, 3, 'Vitamin C 1000mg Effervescent', 'Vitamin C', 'C Eff', '1000mg', 'Tuýp',
   'Công dụng chính: Viên sủi Vitamin C 1000mg (OTC) hỗ trợ nâng cao miễn dịch, giảm mệt mỏi và bù đắp nhu cầu Vitamin C tăng cao ở người lao động nặng hoặc mới ốm dậy.\nCách dùng tham khảo: Hòa tan 1 viên sủi trong 200ml nước mát vào buổi sáng sau ăn; chờ viên tan hết hoàn toàn trước khi uống.\nLưu ý & Chống chỉ định: Không dùng liều cao kéo dài ở người bị sỏi tiết niệu, loét dạ dày tá tràng tiến triển hoặc người cần hạn chế muối natri. Đọc kỹ thành phần nếu đang dùng các thực phẩm bổ sung vitamin khác.\nBảo quản: Đậy thật chặt nắp tuýp chống ẩm ngay sau khi dùng, để nơi khô mát.', 48000, '/files/medicines/real_09_vitamin_c_1000_eff.jpg', 1),
  (10, 3, 'Vitamin B1 100mg', 'Thiamine', 'B1', '100mg', 'Hộp',
   'Công dụng chính: Sản phẩm không kê đơn (OTC) bổ sung Vitamin B1 (Thiamine) 100mg hỗ trợ chuyển hóa năng lượng, duy trì hoạt động hệ thần kinh và phòng ngừa thiếu hụt vitamin B1.\nCách dùng tham khảo: Uống 1 viên mỗi ngày hoặc theo khuyến nghị trên bao bì; nên uống sau bữa ăn với một cốc nước đầy.\nLưu ý & Chống chỉ định: Hiếm gặp phản ứng quá mẫn; thông báo cho dược sĩ/bác sĩ nếu đang điều trị bệnh lý mạn tính hoặc có tiền sử dị ứng với tá dược của thuốc.\nBảo quản: Nơi khô thoáng dưới 30°C, tránh ánh sáng trực tiếp.', 25000, '/files/medicines/real_10_vitamin_b1_100.jpg', 1),
  (11, 3, 'Canxi + Vitamin D', 'Calcium + Cholecalciferol', 'Osteo', '600mg', 'Hộp',
   'Công dụng chính: Sản phẩm không kê đơn (OTC) kết hợp Canxi và Vitamin D giúp hỗ trợ xương răng chắc khỏe, tăng hấp thu canxi ở người trưởng thành, phụ nữ mang thai hoặc người lớn tuổi có nguy cơ loãng xương.\nCách dùng tham khảo: Uống 1–2 viên mỗi ngày vào buổi sáng hoặc trưa cùng nhiều nước; tránh uống ngay trước khi đi ngủ hoặc dùng chung thời điểm với chế phẩm sắt.\nLưu ý & Chống chỉ định: Không dùng cho người tăng canxi huyết, tăng canxi niệu hoặc sỏi thận canxi nặng; uống đủ nước trong ngày khi bổ sung canxi.\nBảo quản: Để nơi khô ráo dưới 30°C, đậy kín bao bì sau mỗi lần sử dụng.', 79000, '/files/medicines/real_11_canxi_vitamin_d.jpg', 1),
  (12, 4, 'Siro ho bổ phế', 'Dược liệu', 'Phế Phì', NULL, 'Chai',
   'Công dụng chính: Siro dược liệu không kê đơn (OTC) giúp làm dịu cổ họng, hỗ trợ long đờm và giảm triệu chứng ho khan, ho có đờm nhẹ do thay đổi thời tiết.\nCách dùng tham khảo: Lắc kỹ chai trước khi dùng; đong đúng lượng bằng cốc chia vạch kèm theo theo độ tuổi ghi trên nhãn, uống sau ăn hoặc khi có cơn ho.\nLưu ý & Chống chỉ định: Thận trọng ở người đái tháo đường nếu siro có chứa đường; đưa trẻ đi khám nếu ho kèm sốt cao, khó thở hoặc kéo dài quá 5–7 ngày không cải thiện.\nBảo quản: Đóng chặt nắp sau khi mở, để nơi thoáng mát tránh nắng; dùng hết trong thời hạn khuyến cáo sau mở nắp.', 55000, '/files/medicines/real_12_siro_ho_bo_phe.jpg', 1),
  (13, 4, 'Paracetamol Sirup 60ml', 'Paracetamol', 'Stella', NULL, 'Chai',
   'Công dụng chính: Siro Paracetamol không kê đơn (OTC) bào chế dạng dung dịch vị dễ uống, giúp hạ sốt và giảm đau nhẹ cho trẻ em theo cân nặng.\nCách dùng tham khảo: Lắc đều chai và dùng xi-lanh/cốc đong chuẩn xác theo cân nặng ghi trên hướng dẫn sử dụng (thường cách nhau 4–6 giờ/lần, tối đa 4 lần/24 giờ); không ước lượng bằng thìa gia đình.\nLưu ý & Chống chỉ định: Không tự ý phối hợp với thuốc hạ sốt đặt hậu môn hay chế phẩm chứa Paracetamol khác; đưa trẻ đi khám ngay nếu sốt trên 39°C, co giật hoặc lừ đừ.\nBảo quản: Nhiệt độ dưới 30°C, không làm đông đá, để xa tầm tay trẻ em.', 38000, '/files/medicines/med_13_paracetamol_sirup.png', 1),
  (14, 4, 'Nước súc miệng Vitas', 'Sát khuẩn', 'Vitas', NULL, 'Chai 250ml',
   'Công dụng chính: Dung dịch súc miệng sát khuẩn không kê đơn (OTC) hỗ trợ làm sạch khoang miệng, giảm mảng bám, khử mùi hôi miệng và bảo vệ nướu răng khỏe mạnh.\nCách dùng tham khảo: Ngậm khoảng 15–20ml dung dịch nguyên chất súc kỹ quanh khoang miệng trong 30 giây rồi nhổ bỏ, dùng 2 lần/ngày sau khi đánh răng.\nLưu ý & Chống chỉ định: Chỉ dùng để súc miệng, tuyệt đối không được nuốt; không dùng cho trẻ nhỏ dưới 6 tuổi chưa kiểm soát được phản xạ nhổ và tránh ăn uống ngay trong 30 phút sau khi súc.\nBảo quản: Để chai nơi mát dưới 30°C, tránh ánh sáng trực tiếp.', 32000, '/files/medicines/real_14_nuoc_suc_mieng.jpg', 1),
  (15, 5, 'Men tiêu hóa Imodium', 'Loperamide', 'Imodium', '2mg', 'Hộp',
   'Công dụng chính: Thuốc không kê đơn (OTC) chứa Loperamide 2mg hỗ trợ làm giảm nhu động ruột, giúp kiểm soát triệu chứng tiêu chảy cấp tính không biến chứng ở người lớn.\nCách dùng tham khảo: Tham khảo liều khởi đầu và liều duy trì trên nhãn theo từng lần đi ngoài phân lỏng; luôn kết hợp bù nước và điện giải đầy đủ trong suốt thời gian bị tiêu chảy.\nLưu ý & Chống chỉ định: Không dùng cho trẻ nhỏ dưới độ tuổi khuyến cáo, không dùng khi tiêu chảy có sốt cao hoặc phân nhầy máu; ngừng ngay và khám bác sĩ nếu triệu chứng không giảm sau 48 giờ hoặc xuất hiện chướng bụng.\nBảo quản: Giữ nơi khô ráo dưới 30°C, tránh xa tầm với trẻ nhỏ.', 42000, '/files/medicines/real_15_men_tieu_hoa.jpg', 1),
  (16, 5, 'Gastrolyt-M', 'Oresol + Kẽm', 'Dom pharm', NULL, 'Hộp',
   'Công dụng chính: Gói bột pha uống không kê đơn (OTC) bổ sung điện giải và kẽm giúp bù nước nhanh chóng, phục hồi cân bằng muối khoáng khi tiêu chảy, nôn ói hoặc ra nhiều mồ hôi.\nCách dùng tham khảo: Pha trọn vẹn 1 gói vào đúng lượng nước đun sôi để nguội ghi trên bao bì, khuấy tan hoàn toàn và uống từng ngụm nhỏ xuyên suốt trong ngày.\nLưu ý & Chống chỉ định: Pha đúng tỷ lệ nước hướng dẫn (không pha đặc hoặc đun sôi lại dung dịch đã pha); thận trọng ở người suy thận nặng hoặc nôn liên tục không uống được.\nBảo quản: Gói chưa mở để nơi khô ráo; dung dịch sau khi pha chỉ sử dụng trong vòng 24 giờ.', 29000, '/files/medicines/real_16_gastrolyt_m.jpg', 1),
  (17, 6, 'Loratadine 10mg', 'Loratadine', 'Claritin', '10mg', 'Hộp',
   'Công dụng chính: Thuốc kháng histamin thế hệ mới không kê đơn (OTC) chứa Loratadine 10mg giúp giảm triệu chứng viêm mũi dị ứng (hắt hơi, chảy nước mũi, ngứa mắt) và nổi mề đay.\nCách dùng tham khảo: Người lớn và trẻ từ 12 tuổi uống 1 viên/lần/ngày với nước lọc, ưu điểm ít gây buồn ngủ hơn các thuốc dị ứng thế hệ cũ.\nLưu ý & Chống chỉ định: Thận trọng ở người suy gan nặng, phụ nữ có thai hoặc đang cho con bú; ngừng thuốc vài ngày trước khi làm test dị ứng da nếu có chỉ định xét nghiệm.\nBảo quản: Bảo quản nơi khô thoáng dưới 30°C, tránh ẩm.', 33000, '/files/medicines/real_17_loratadine_10.jpg', 1),
  (18, 6, 'Cetirizine 10mg', 'Cetirizine', 'Zyrtec', '10mg', 'Hộp',
   'Công dụng chính: Thuốc kháng histamin không kê đơn (OTC) chứa Cetirizine 10mg giúp giảm nhanh các biểu hiện dị ứng theo mùa, sổ mũi, hắt hơi, ngứa mũi họng và mề đay mạn tính.\nCách dùng tham khảo: Người lớn và trẻ trên 12 tuổi uống 1 viên/ngày, nên uống vào buổi tối nếu nhận thấy cảm giác buồn ngủ nhẹ sau khi dùng thuốc.\nLưu ý & Chống chỉ định: Thận trọng khi lái xe hoặc vận hành máy móc; cần điều chỉnh liều hoặc hỏi ý kiến bác sĩ ở bệnh nhân suy thận. Sản phẩm áp dụng giới hạn mua trực tuyến tối đa 2 Hộp trong 30 ngày.\nBảo quản: Nơi khô ráo dưới 30°C, để nguyên trong vỉ đến lúc sử dụng.', 27000, '/files/medicines/real_18_cetirizine_10.jpg', 1),
  (19, 7, 'Amlodipine 5mg', 'Amlodipine', 'Norvasc', '5mg', 'Hộp',
   'Công dụng chính: Thuốc kê đơn (Rx) nhóm chẹn kênh canxi chứa Amlodipine 5mg, được bác sĩ chỉ định điều trị tăng huyết áp và dự phòng cơn đau thắt ngực ổn định.\nCách dùng tham khảo: Thuốc kê đơn — dùng đều đặn 1 lần mỗi ngày vào cùng khung giờ theo đúng liều lượng trên đơn thuốc; không tự ý ngưng thuốc đột ngột.\nLưu ý & Chống chỉ định: Có thể gây phù nhẹ mắt cá chân, đỏ bừng mặt hoặc chóng mặt lúc mới dùng; chống chỉ định khi tụt huyết áp nặng hoặc sốc tim. Hệ thống khóa bán trực tuyến đối với thuốc Rx.\nBảo quản: Nơi khô mát dưới 30°C, tránh ánh sáng.', 56000, '/files/medicines/real_19_amlodipine_5.jpg', 1),
  (20, 7, 'Losartan 50mg', 'Losartan', 'Cozaar', '50mg', 'Hộp',
   'Công dụng chính: Thuốc kê đơn (Rx) nhóm đối kháng thụ thể angiotensin II chứa Losartan 50mg giúp kiểm soát tăng huyết áp và bảo vệ chức năng thận ở một số nhóm bệnh nhân theo chỉ định y khoa.\nCách dùng tham khảo: Thuốc kê đơn — uống đúng liều lượng bác sĩ chỉ định hàng ngày, theo dõi huyết áp định kỳ và tái khám theo lịch hẹn.\nLưu ý & Chống chỉ định: Chống chỉ định tuyệt đối ở phụ nữ mang thai hoặc có dự định mang thai; thận trọng khi phối hợp với thuốc lợi tiểu giữ kali hay thuốc giảm đau NSAID. Không bán trực tuyến đối với thuốc kê đơn.\nBảo quản: Đựng trong vỉ kín nơi khô ráo dưới 30°C.', 72000, '/files/medicines/real_20_losartan_50.jpg', 1),
  (21, 8, 'Nước mắt nhân tạo', 'Carboxymethylcellulose', 'Refresh', NULL, 'Chai 10ml',
   'Công dụng chính: Dung dịch nhỏ mắt không kê đơn (OTC) giúp bổ sung độ ẩm tức thì, làm dịu cảm giác khô rát, mỏi mắt do dùng máy tính kéo dài, điều hòa hoặc bụi gió.\nCách dùng tham khảo: Nhỏ 1–2 giọt vào mỗi bên mắt khi thấy khô hoặc mỏi mắt; rửa tay sạch và tránh để đầu lọ chạm vào mí mắt hay bề mặt nhãn cầu khi nhỏ.\nLưu ý & Chống chỉ định: Không dùng nếu dung dịch đổi màu hoặc vẩn đục; tháo kính áp tròng mềm trước khi nhỏ trừ khi có hướng dẫn riêng, và khám chuyên khoa mắt nếu mắt đỏ đau kéo dài.\nBảo quản: Đậy nắp kín sau mỗi lần nhỏ; bỏ lọ sau 30 ngày kể từ lần mở nắp đầu tiên.', 45000, '/files/medicines/real_21_nuoc_mat_nhan_tao.jpg', 1),
  (22, 8, 'Xịt mũi Fluticasone', 'Fluticasone', 'Flonase', '50mcg', 'Chai xịt',
   'Công dụng chính: Thuốc kê đơn (Rx) dạng hỗn dịch xịt mũi chứa corticosteroid Fluticasone 50mcg giúp kiểm soát viêm niêm mạc mũi, nghẹt mũi và viêm mũi dị ứng mức độ vừa đến nặng.\nCách dùng tham khảo: Thuốc kê đơn — lắc nhẹ chai trước khi xịt và thực hiện đúng số nhát xịt vào mỗi bên mũi theo hướng dẫn của bác sĩ; giữ vệ sinh đầu vòi xịt sạch sẽ.\nLưu ý & Chống chỉ định: Không tự ý tăng liều hoặc dùng kéo dài không tái khám; báo cho bác sĩ nếu có chảy máu cam nhiều hoặc nhiễm nấm vùng mũi họng. Sản phẩm Rx bị chặn thanh toán trực tuyến.\nBảo quản: Bảo quản thẳng đứng ở nhiệt độ phòng 15–30°C, không làm đông lạnh.', 89000, '/files/medicines/real_22_xit_mui_fluticasone.jpg', 1),
  (23, 5, 'Omeprazole 20mg', 'Omeprazole', 'Prilosec', '20mg', 'Hộp',
   'Công dụng chính: Thuốc kê đơn (Rx) nhóm ức chế bơm proton (PPI) chứa Omeprazole 20mg, chỉ định điều trị trào ngược dạ dày thực quản, viêm loét dạ dày tá tràng theo đánh giá của bác sĩ.\nCách dùng tham khảo: Thuốc kê đơn — nuốt nguyên viên nang kháng dịch vị (không nhai hay nghiền vỡ hạt bên trong) trước bữa ăn sáng khoảng 30–60 phút theo đúng phác đồ kê đơn.\nLưu ý & Chống chỉ định: Dùng PPI kéo dài cần được bác sĩ theo dõi định kỳ; thận trọng khi dùng chung với Clopidogrel và không dùng để che lấp triệu chứng sụt cân hoặc nuốt nghẹn bất thường. Hệ thống không bán trực tuyến thuốc Rx.\nBảo quản: Đóng chặt nắp lọ chống ẩm ngay sau khi lấy thuốc, giữ dưới 25–30°C.', 45000, '/files/medicines/real_23_omeprazole_20.jpg', 1),
  (24, 4, 'Salbutamol inhaler', 'Salbutamol', 'Ventolin', '100mcg', 'Bình xịt',
   'Công dụng chính: Thuốc kê đơn (Rx) dạng bình xịt định liều (MDI) chứa Salbutamol 100mcg giúp giãn phế quản nhanh trong xử trí cơn co thắt phế quản, hen suyễn hoặc COPD theo chỉ định bác sĩ.\nCách dùng tham khảo: Thuốc kê đơn — lắc kỹ bình xịt, hít sâu đồng bộ lúc ấn nhát xịt theo hướng dẫn kỹ thuật của nhân viên y tế; kiểm tra định kỳ số liều còn lại.\nLưu ý & Chống chỉ định: Có thể gây run tay nhẹ hoặc nhịp tim nhanh thoáng qua; nếu nhu cầu dùng bình cắt cơn tăng lên nhanh chóng, phải đi khám bác sĩ ngay để điều chỉnh phác đồ. Sản phẩm Rx không bán trực tuyến.\nBảo quản: Tránh nhiệt độ cao trên 30°C, không chọc thủng hoặc đốt bình nén ngay cả khi đã hết thuốc.', 89000, '/files/medicines/real_24_salbutamol_inhaler.jpg', 1),
  (25, 5, 'NITIDINE 150mg', 'Nizatidin', 'NITIDINE', '150mg', 'Hộp',
   'Công dụng chính: Thuốc kê đơn (Rx) chứa Nizatidin 150mg thuộc nhóm đối kháng thụ thể H2, giúp giảm tiết acid dịch vị trong điều trị loét dạ dày tá tràng và trào ngược dạ dày thực quản.\nCách dùng tham khảo: Thuốc kê đơn — dùng dung dịch uống theo đúng liều lượng và thời điểm bác sĩ chỉ định (thường uống trước bữa ăn).\nLưu ý & Chống chỉ định: Cần khám loại trừ nguy cơ ác tính đường tiêu hóa trước khi dùng; thận trọng ở người suy gan hoặc suy thận.\nBảo quản: Nơi khô mát dưới 30°C, tránh ánh sáng trực tiếp và để xa tầm tay trẻ em.', 85000, '/files/medicines/nitidine-150mg.jpg', 1),
  (26, 3, 'Calcolife 65mg/ml; 10ml', 'Calci lactat pentahydrat', 'Calcolife', '65mg/ml; 10ml', 'Hộp',
   'Công dụng chính: Sản phẩm không kê đơn (OTC) dạng ống uống chứa Calci lactat pentahydrat giúp bổ sung canxi dễ hấp thu, hỗ trợ phát triển hệ xương răng và phòng ngừa thiếu hụt canxi.\nCách dùng tham khảo: Bẻ ống uống trực tiếp vào buổi sáng hoặc trưa theo hướng dẫn trên bao bì; lắc nhẹ trước khi dùng.\nLưu ý & Chống chỉ định: Không dùng cho người tăng canxi huyết, tăng canxi niệu hoặc sỏi thận canxi; uống đủ nước trong ngày.\nBảo quản: Nơi khô ráo dưới 30°C, tránh ánh nắng trực tiếp và không làm đông đá.', 120000, '/files/medicines/calcolife-65mg-ml.jpg', 1),
  (27, 1, 'Neosamin forte 500mg; 20mg', 'Glucosamin hydroclorid + Natri chondroitin sulfat', 'Neosamin forte', '500mg; 20mg', 'Hộp',
   'Công dụng chính: Sản phẩm không kê đơn (OTC) kết hợp Glucosamin hydroclorid 500mg và Natri chondroitin sulfat 20mg hỗ trợ tái tạo mô sụn khớp, tăng tiết dịch khớp và giảm đau nhức do thoái hóa khớp.\nCách dùng tham khảo: Uống 1 viên/lần, ngày 2 lần sau bữa ăn cùng nước lọc; duy trì đều đặn theo liệu trình.\nLưu ý & Chống chỉ định: Thận trọng ở người dị ứng hải sản (tôm, cua) hoặc đang dùng thuốc chống đông máu; không dùng cho phụ nữ có thai.\nBảo quản: Để trong vỉ kín nơi khô thoáng dưới 30°C, tránh ẩm.', 185000, '/files/medicines/neosamin-forte.jpg', 1),
  (28, 1, 'Eu-dexfen 25mg Oral Solution', 'Dexketoprofen', 'Eu-dexfen', '25mg', 'Hộp',
   'Công dụng chính: Thuốc kê đơn (Rx) nhóm kháng viêm không steroid (NSAID) chứa Dexketoprofen 25mg dạng gói dung dịch uống giúp giảm nhanh đau cấp tính mức độ nhẹ đến trung bình (đau cơ xương khớp, đau răng, đau bụng kinh).\nCách dùng tham khảo: Thuốc kê đơn — uống trực tiếp từng gói theo đúng liều bác sĩ chỉ định; ưu tiên uống cùng hoặc ngay sau bữa ăn để giảm kích ứng dạ dày.\nLưu ý & Chống chỉ định: Không dùng cho người tiền sử loét dạ dày tá tràng tiến triển, hen suyễn nhạy cảm NSAID, suy thận nặng hoặc phụ nữ mang thai 3 tháng cuối.\nBảo quản: Bảo quản gói nguyên vẹn ở nhiệt độ dưới 30°C, tránh ánh sáng.', 110000, '/files/medicines/eu-dexfen-25mg.jpg', 1),
  (29, 8, 'VertiCare 500mg', 'Acetylleucine', 'VertiCare', '500mg', 'Hộp',
   'Công dụng chính: Thuốc kê đơn (Rx) chứa hoạt chất Acetylleucine 500mg dùng điều trị triệu chứng chóng mặt, hoa mắt và rối loạn chức năng tiền đình theo chỉ định bác sĩ.\nCách dùng tham khảo: Thuốc kê đơn — uống nguyên viên với nước vào bữa ăn theo đúng liều lượng và thời gian bác sĩ kê toa.\nLưu ý & Chống chỉ định: Không tự ý tăng giảm liều; thận trọng khi lái xe hoặc vận hành máy móc nếu vẫn còn cảm giác choáng váng, không dùng cho người mẫn cảm với thành phần thuốc.\nBảo quản: Nơi khô ráo, nhiệt độ dưới 30°C, tránh ẩm và ánh nắng trực tiếp.', 95000, '/files/medicines/verticare-500mg.png', 1)
ON DUPLICATE KEY UPDATE
  name         = VALUES(name),
  unit         = VALUES(unit),
  price        = VALUES(price),
  description  = VALUES(description),
  image_url    = VALUES(image_url),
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
  (23, 88), (24, 26),
  (25, 80), (26, 80), (27, 80), (28, 80), (29, 80)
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