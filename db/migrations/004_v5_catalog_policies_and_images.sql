-- V5.0 catalog images, dosage forms, classifications, and rolling-window policies
-- Applied after 002_phase2.sql and 003_v5_purchase_policy.sql.

UPDATE medicines
SET name = 'Siro ho bổ phế',
    description = 'Siro long đờm hỗ trợ giảm ho.',
    image_url = '/files/medicines/real_12_siro_ho_bo_phe.jpg',
    search_key = 'siro ho bổ phế'
WHERE id = 12;

UPDATE medicines
SET description = 'Hạ sốt dạng siro cho trẻ em.',
    image_url = '/files/medicines/med_13_paracetamol_sirup.png'
WHERE id = 13;

UPDATE medicines
SET name = 'Nước súc miệng Vitas',
    description = 'Nước súc miệng sát khuẩn.',
    image_url = '/files/medicines/real_14_nuoc_suc_mieng.jpg',
    search_key = 'nước súc miệng vitas'
WHERE id = 14;

UPDATE medicines
SET generic_name = 'Oresol + Kẽm',
    description = 'Dùng khi đầy bụng, khó tiêu, bù điện giải.',
    image_url = '/files/medicines/real_16_gastrolyt_m.jpg'
WHERE id = 16;

UPDATE medicines
SET unit = 'Chai xịt',
    image_url = '/files/medicines/real_22_xit_mui_fluticasone.jpg'
WHERE id = 22;

UPDATE medicines SET image_url = '/files/medicines/real_01_paracetamol_stella.jpg' WHERE id = 1;
UPDATE medicines SET image_url = '/files/medicines/real_02_panadol_extra.jpg' WHERE id = 2;
UPDATE medicines SET image_url = '/files/medicines/real_03_paracetamol_eff.jpg' WHERE id = 3;
UPDATE medicines SET image_url = '/files/medicines/real_04_amoxicillin_abc.jpg' WHERE id = 4;
UPDATE medicines SET image_url = '/files/medicines/real_05_amoxicillin_xyz.jpg' WHERE id = 5;
UPDATE medicines SET image_url = '/files/medicines/real_06_augmentin_625.jpg' WHERE id = 6;
UPDATE medicines SET image_url = '/files/medicines/real_07_azithromycin_500.jpg' WHERE id = 7;
UPDATE medicines SET image_url = '/files/medicines/real_08_vitamin_c_500.jpg' WHERE id = 8;
UPDATE medicines SET image_url = '/files/medicines/real_09_vitamin_c_1000_eff.jpg' WHERE id = 9;
UPDATE medicines SET image_url = '/files/medicines/real_10_vitamin_b1_100.jpg' WHERE id = 10;
UPDATE medicines SET image_url = '/files/medicines/real_11_canxi_vitamin_d.jpg' WHERE id = 11;
UPDATE medicines SET image_url = '/files/medicines/real_15_men_tieu_hoa.jpg' WHERE id = 15;
UPDATE medicines SET image_url = '/files/medicines/real_17_loratadine_10.jpg' WHERE id = 17;
UPDATE medicines SET image_url = '/files/medicines/real_18_cetirizine_10.jpg' WHERE id = 18;
UPDATE medicines SET image_url = '/files/medicines/real_19_amlodipine_5.jpg' WHERE id = 19;
UPDATE medicines SET image_url = '/files/medicines/real_20_losartan_50.jpg' WHERE id = 20;
UPDATE medicines SET image_url = '/files/medicines/real_21_nuoc_mat_nhan_tao.jpg' WHERE id = 21;
UPDATE medicines SET image_url = '/files/medicines/real_23_omeprazole_20.jpg' WHERE id = 23;
UPDATE medicines SET image_url = '/files/medicines/real_24_salbutamol_inhaler.jpg' WHERE id = 24;

-- Phân loại OTC / RX & chính sách bán trực tuyến + rolling window V5.0
UPDATE medicines
SET sale_classification = 'OTC',
    classification_source = 'Danh mục thuốc không kê đơn V5.0',
    classified_by = 1,
    classified_at = NOW(),
    dosage_form = CASE id
      WHEN 1 THEN 'Viên nén'
      WHEN 2 THEN 'Viên nén'
      WHEN 3 THEN 'Viên sủi'
      WHEN 8 THEN 'Viên nén'
      WHEN 9 THEN 'Viên sủi'
      WHEN 10 THEN 'Viên nén'
      WHEN 11 THEN 'Viên nén'
      WHEN 12 THEN 'Siro'
      WHEN 13 THEN 'Siro'
      WHEN 14 THEN 'Dung dịch'
      WHEN 15 THEN 'Viên nang'
      WHEN 16 THEN 'Bột pha uống'
      WHEN 17 THEN 'Viên nén'
      WHEN 18 THEN 'Viên nén'
      WHEN 21 THEN 'Dung dịch nhỏ mắt'
    END,
    online_sale_allowed = 1,
    purchase_limit_enabled = CASE
      WHEN id IN (1, 2, 3, 11, 13, 15, 17, 18) THEN 1
      ELSE 0
    END,
    max_purchase_quantity = CASE id
      WHEN 1 THEN 2
      WHEN 2 THEN 2
      WHEN 3 THEN 2
      WHEN 11 THEN 3
      WHEN 13 THEN 2
      WHEN 15 THEN 2
      WHEN 17 THEN 2
      WHEN 18 THEN 2
      ELSE NULL
    END,
    purchase_limit_days = CASE id
      WHEN 2 THEN 7
      WHEN 1 THEN 30
      WHEN 3 THEN 30
      WHEN 11 THEN 30
      WHEN 13 THEN 30
      WHEN 15 THEN 30
      WHEN 17 THEN 30
      WHEN 18 THEN 30
      ELSE NULL
    END,
    restriction_reason = CASE
      WHEN id = 2 THEN 'Giới hạn mua trực tuyến tối đa 2 Hộp trong 7 ngày'
      WHEN id = 11 THEN 'Giới hạn mua trực tuyến tối đa 3 Hộp trong 30 ngày'
      WHEN id IN (1, 3, 13, 15, 17, 18) THEN 'Giới hạn mua trực tuyến theo chính sách V5.0 (30 ngày)'
      ELSE NULL
    END,
    policy_updated_by = 1,
    policy_updated_at = NOW()
WHERE id IN (1, 2, 3, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 21);

UPDATE medicines
SET sale_classification = 'RX',
    classification_source = 'Danh mục thuốc kê đơn bắt buộc V5.0',
    classified_by = 1,
    classified_at = NOW(),
    dosage_form = CASE id
      WHEN 4 THEN 'Viên nang'
      WHEN 5 THEN 'Viên nang'
      WHEN 6 THEN 'Viên nén bao phim'
      WHEN 7 THEN 'Viên nén bao phim'
      WHEN 19 THEN 'Viên nén'
      WHEN 20 THEN 'Viên nén bao phim'
      WHEN 22 THEN 'Hỗn dịch xịt mũi'
      WHEN 23 THEN 'Viên nang kháng dịch vị'
      WHEN 24 THEN 'Bình xịt định liều'
    END,
    online_sale_allowed = 0,
    purchase_limit_enabled = 0,
    max_purchase_quantity = NULL,
    purchase_limit_days = NULL,
    restriction_reason = 'Thuốc kê đơn — không bán trực tuyến theo chính sách V5.0',
    policy_updated_by = 1,
    policy_updated_at = NOW()
WHERE id IN (4, 5, 6, 7, 19, 20, 22, 23, 24);


-- Mô tả chi tiết sản phẩm V5.0
UPDATE medicines SET description = 'Công dụng chính: Thuốc không kê đơn (OTC) chứa Paracetamol 500mg giúp giảm đau nhẹ đến vừa (đau đầu, đau răng, đau cơ khớp, đau bụng kinh) và hỗ trợ hạ sốt hiệu quả.\nCách dùng tham khảo: Người lớn và trẻ em từ 12 tuổi trở lên uống 1–2 viên mỗi 4–6 giờ khi cần, không quá 8 viên (4g Paracetamol) trong 24 giờ; đọc kỹ hướng dẫn sử dụng trên bao bì.\nLưu ý & Chống chỉ định: Thận trọng ở người suy gan, suy thận nặng hoặc người uống rượu bia thường xuyên; tránh dùng đồng thời với các chế phẩm khác có chứa Paracetamol để ngăn quá liều. Ngừng thuốc và hỏi bác sĩ nếu sốt cao kéo dài quá 3 ngày.\nBảo quản: Nơi khô ráo, nhiệt độ dưới 30°C, tránh ánh sáng trực tiếp và để xa tầm tay trẻ em.' WHERE id = 1;
UPDATE medicines SET description = 'Công dụng chính: Thuốc không kê đơn (OTC) phối hợp Paracetamol 500mg giúp hạ sốt nhanh và giảm các cơn đau đầu, đau nửa đầu, đau nhức cơ thể hiệu quả.\nCách dùng tham khảo: Uống 1–2 viên với nước lọc sau khi ăn nếu dạ dày nhạy cảm, khoảng cách tối thiểu giữa hai lần uống là 4–6 giờ và không vượt quá liều khuyến cáo hàng ngày.\nLưu ý & Chống chỉ định: Không dùng cho người mẫn cảm với Paracetamol hoặc người suy gan nặng; hạn chế đồ uống chứa cồn và caffeine khi đang sử dụng thuốc. Sản phẩm áp dụng giới hạn mua trực tuyến tối đa 2 Hộp trong 7 ngày.\nBảo quản: Giữ trong vỉ kín ở nơi thoáng mát dưới 30°C, tránh ẩm ướt.' WHERE id = 2;
UPDATE medicines SET description = 'Công dụng chính: Viên sủi Paracetamol 650mg (OTC) tan nhanh trong nước, giúp hấp thu nhanh để hạ sốt và giảm đau cấp tính.\nCách dùng tham khảo: Hòa tan hoàn toàn 1 viên trong khoảng 150–200ml nước đun sôi để nguội trước khi uống; lặp lại sau mỗi 4–6 giờ nếu cần, tối đa 4g Paracetamol/ngày ở người trưởng thành.\nLưu ý & Chống chỉ định: Lưu ý hàm lượng natri trong viên sủi đối với người tăng huyết áp hoặc cần ăn nhạt; không dùng quá liều quy định hoặc phối hợp thêm thuốc cảm cúm chứa Paracetamol.\nBảo quản: Đóng kín tuýp/vỉ ngay sau khi lấy viên để tránh hút ẩm, bảo quản dưới 30°C.' WHERE id = 3;
UPDATE medicines SET description = 'Công dụng chính: Kháng sinh kê đơn (Rx) nhóm beta-lactam chứa Amoxicillin 500mg, được chỉ định điều trị các nhiễm khuẩn đường hô hấp, tai mũi họng, tiết niệu và da mô mềm do vi khuẩn nhạy cảm.\nCách dùng tham khảo: Thuốc kê đơn — chỉ sử dụng đúng liều lượng, số lần uống và đủ thời gian liệu trình do bác sĩ kê đơn; không tự ý ngừng thuốc giữa chừng.\nLưu ý & Chống chỉ định: Chống chỉ định tuyệt đối ở người có tiền sử dị ứng với Penicillin hoặc Cephalosporin; báo ngay cho bác sĩ nếu nổi mề đay, khó thở hoặc tiêu chảy kéo dài. Sản phẩm Rx không hỗ trợ thanh toán trực tuyến.\nBảo quản: Nơi khô ráo dưới 30°C, tránh ánh nắng trực tiếp và xa tầm tay trẻ em.' WHERE id = 4;
UPDATE medicines SET description = 'Công dụng chính: Kháng sinh kê đơn (Rx) chứa hoạt chất Amoxicillin 500mg dạng viên nang dùng trong điều trị nhiễm khuẩn nhạy cảm như viêm xoang, viêm phế quản, viêm họng do vi khuẩn.\nCách dùng tham khảo: Thuốc kê đơn — dùng theo đúng đơn thuốc của bác sĩ; nuốt nguyên viên nang với nước lọc, có thể uống trước hoặc sau bữa ăn theo hướng dẫn y tế.\nLưu ý & Chống chỉ định: Không dùng cho người dị ứng kháng sinh nhóm beta-lactam hoặc bệnh nhân tăng bạch cầu đơn nhân nhiễm khuẩn; thận trọng ở người suy thận. Thuốc kê đơn không bán trực tuyến trên hệ thống.\nBảo quản: Để trong bao bì gốc nơi khô mát dưới 30°C.' WHERE id = 5;
UPDATE medicines SET description = 'Công dụng chính: Kháng sinh kê đơn (Rx) phối hợp Amoxicillin và Acid Clavulanic 625mg giúp mở rộng phổ kháng khuẩn đối với các chủng vi khuẩn tiết beta-lactamase.\nCách dùng tham khảo: Thuốc kê đơn — sử dụng tuân thủ chặt chẽ chỉ định về liều dùng và khoảng cách giờ uống của bác sĩ (thường uống vào đầu bữa ăn để giảm kích ứng tiêu hóa).\nLưu ý & Chống chỉ định: Chống chỉ định ở người dị ứng Penicillin hoặc từng có tiền sử vàng da/rối loạn chức năng gan liên quan Amoxicillin-Clavulanate. Không tự mua hoặc dùng lại đơn cũ; hệ thống khóa thanh toán trực tuyến đối với thuốc Rx.\nBảo quản: Bảo quản nơi khô ráo dưới 25–30°C trong vỉ ép kín chống ẩm.' WHERE id = 6;
UPDATE medicines SET description = 'Công dụng chính: Kháng sinh kê đơn (Rx) nhóm macrolid chứa Azithromycin 500mg, dùng trong điều trị nhiễm khuẩn hô hấp trên/dưới, viêm phổi cộng đồng hoặc nhiễm khuẩn da theo chẩn đoán bác sĩ.\nCách dùng tham khảo: Thuốc kê đơn — uống 1 lần mỗi ngày đúng số ngày theo đơn bác sĩ; đọc kỹ tờ hướng dẫn kèm theo để tránh tương tác với thuốc kháng acid chứa nhôm/magnesi.\nLưu ý & Chống chỉ định: Thận trọng ở người có bệnh lý gan mật, rối loạn nhịp tim hoặc kéo dài khoảng QT; ngừng thuốc và liên hệ cơ sở y tế nếu có phản ứng dị ứng nghiêm trọng. Sản phẩm Rx không hỗ trợ đặt mua trực tuyến.\nBảo quản: Nhiệt độ phòng dưới 30°C, tránh ẩm và ánh sáng.' WHERE id = 7;
UPDATE medicines SET description = 'Công dụng chính: Sản phẩm không kê đơn (OTC) bổ sung Vitamin C 500mg giúp tăng cường sức đề kháng, chống oxy hóa và hỗ trợ phục hồi sức khỏe khi mệt mỏi hoặc thiếu hụt vitamin C.\nCách dùng tham khảo: Người lớn uống 1 viên mỗi ngày sau bữa ăn sáng hoặc trưa với nhiều nước; không nên uống vào buổi tối muộn để tránh gây khó ngủ nhẹ ở người nhạy cảm.\nLưu ý & Chống chỉ định: Người có tiền sử sỏi thận oxalat, bệnh G6PD hoặc thừa sắt (thalassemia) cần hỏi ý kiến bác sĩ trước khi bổ sung liều cao; không dùng vượt quá nhu cầu khuyến nghị hàng ngày.\nBảo quản: Đựng trong hộp kín nơi khô ráo, tránh nắng và nhiệt độ trên 30°C.' WHERE id = 8;
UPDATE medicines SET description = 'Công dụng chính: Viên sủi Vitamin C 1000mg (OTC) hỗ trợ nâng cao miễn dịch, giảm mệt mỏi và bù đắp nhu cầu Vitamin C tăng cao ở người lao động nặng hoặc mới ốm dậy.\nCách dùng tham khảo: Hòa tan 1 viên sủi trong 200ml nước mát vào buổi sáng sau ăn; chờ viên tan hết hoàn toàn trước khi uống.\nLưu ý & Chống chỉ định: Không dùng liều cao kéo dài ở người bị sỏi tiết niệu, loét dạ dày tá tràng tiến triển hoặc người cần hạn chế muối natri. Đọc kỹ thành phần nếu đang dùng các thực phẩm bổ sung vitamin khác.\nBảo quản: Đậy thật chặt nắp tuýp chống ẩm ngay sau khi dùng, để nơi khô mát.' WHERE id = 9;
UPDATE medicines SET description = 'Công dụng chính: Sản phẩm không kê đơn (OTC) bổ sung Vitamin B1 (Thiamine) 100mg hỗ trợ chuyển hóa năng lượng, duy trì hoạt động hệ thần kinh và phòng ngừa thiếu hụt vitamin B1.\nCách dùng tham khảo: Uống 1 viên mỗi ngày hoặc theo khuyến nghị trên bao bì; nên uống sau bữa ăn với một cốc nước đầy.\nLưu ý & Chống chỉ định: Hiếm gặp phản ứng quá mẫn; thông báo cho dược sĩ/bác sĩ nếu đang điều trị bệnh lý mạn tính hoặc có tiền sử dị ứng với tá dược của thuốc.\nBảo quản: Nơi khô thoáng dưới 30°C, tránh ánh sáng trực tiếp.' WHERE id = 10;
UPDATE medicines SET description = 'Công dụng chính: Sản phẩm không kê đơn (OTC) kết hợp Canxi và Vitamin D giúp hỗ trợ xương răng chắc khỏe, tăng hấp thu canxi ở người trưởng thành, phụ nữ mang thai hoặc người lớn tuổi có nguy cơ loãng xương.\nCách dùng tham khảo: Uống 1–2 viên mỗi ngày vào buổi sáng hoặc trưa cùng nhiều nước; tránh uống ngay trước khi đi ngủ hoặc dùng chung thời điểm với chế phẩm sắt.\nLưu ý & Chống chỉ định: Không dùng cho người tăng canxi huyết, tăng canxi niệu hoặc sỏi thận canxi nặng; uống đủ nước trong ngày khi bổ sung canxi.\nBảo quản: Để nơi khô ráo dưới 30°C, đậy kín bao bì sau mỗi lần sử dụng.' WHERE id = 11;
UPDATE medicines SET description = 'Công dụng chính: Siro dược liệu không kê đơn (OTC) giúp làm dịu cổ họng, hỗ trợ long đờm và giảm triệu chứng ho khan, ho có đờm nhẹ do thay đổi thời tiết.\nCách dùng tham khảo: Lắc kỹ chai trước khi dùng; đong đúng lượng bằng cốc chia vạch kèm theo theo độ tuổi ghi trên nhãn, uống sau ăn hoặc khi có cơn ho.\nLưu ý & Chống chỉ định: Thận trọng ở người đái tháo đường nếu siro có chứa đường; đưa trẻ đi khám nếu ho kèm sốt cao, khó thở hoặc kéo dài quá 5–7 ngày không cải thiện.\nBảo quản: Đóng chặt nắp sau khi mở, để nơi thoáng mát tránh nắng; dùng hết trong thời hạn khuyến cáo sau mở nắp.' WHERE id = 12;
UPDATE medicines SET description = 'Công dụng chính: Siro Paracetamol không kê đơn (OTC) bào chế dạng dung dịch vị dễ uống, giúp hạ sốt và giảm đau nhẹ cho trẻ em theo cân nặng.\nCách dùng tham khảo: Lắc đều chai và dùng xi-lanh/cốc đong chuẩn xác theo cân nặng ghi trên hướng dẫn sử dụng (thường cách nhau 4–6 giờ/lần, tối đa 4 lần/24 giờ); không ước lượng bằng thìa gia đình.\nLưu ý & Chống chỉ định: Không tự ý phối hợp với thuốc hạ sốt đặt hậu môn hay chế phẩm chứa Paracetamol khác; đưa trẻ đi khám ngay nếu sốt trên 39°C, co giật hoặc lừ đừ.\nBảo quản: Nhiệt độ dưới 30°C, không làm đông đá, để xa tầm tay trẻ em.' WHERE id = 13;
UPDATE medicines SET description = 'Công dụng chính: Dung dịch súc miệng sát khuẩn không kê đơn (OTC) hỗ trợ làm sạch khoang miệng, giảm mảng bám, khử mùi hôi miệng và bảo vệ nướu răng khỏe mạnh.\nCách dùng tham khảo: Ngậm khoảng 15–20ml dung dịch nguyên chất súc kỹ quanh khoang miệng trong 30 giây rồi nhổ bỏ, dùng 2 lần/ngày sau khi đánh răng.\nLưu ý & Chống chỉ định: Chỉ dùng để súc miệng, tuyệt đối không được nuốt; không dùng cho trẻ nhỏ dưới 6 tuổi chưa kiểm soát được phản xạ nhổ và tránh ăn uống ngay trong 30 phút sau khi súc.\nBảo quản: Để chai nơi mát dưới 30°C, tránh ánh sáng trực tiếp.' WHERE id = 14;
UPDATE medicines SET description = 'Công dụng chính: Thuốc không kê đơn (OTC) chứa Loperamide 2mg hỗ trợ làm giảm nhu động ruột, giúp kiểm soát triệu chứng tiêu chảy cấp tính không biến chứng ở người lớn.\nCách dùng tham khảo: Tham khảo liều khởi đầu và liều duy trì trên nhãn theo từng lần đi ngoài phân lỏng; luôn kết hợp bù nước và điện giải đầy đủ trong suốt thời gian bị tiêu chảy.\nLưu ý & Chống chỉ định: Không dùng cho trẻ nhỏ dưới độ tuổi khuyến cáo, không dùng khi tiêu chảy có sốt cao hoặc phân nhầy máu; ngừng ngay và khám bác sĩ nếu triệu chứng không giảm sau 48 giờ hoặc xuất hiện chướng bụng.\nBảo quản: Giữ nơi khô ráo dưới 30°C, tránh xa tầm với trẻ nhỏ.' WHERE id = 15;
UPDATE medicines SET description = 'Công dụng chính: Gói bột pha uống không kê đơn (OTC) bổ sung điện giải và kẽm giúp bù nước nhanh chóng, phục hồi cân bằng muối khoáng khi tiêu chảy, nôn ói hoặc ra nhiều mồ hôi.\nCách dùng tham khảo: Pha trọn vẹn 1 gói vào đúng lượng nước đun sôi để nguội ghi trên bao bì, khuấy tan hoàn toàn và uống từng ngụm nhỏ xuyên suốt trong ngày.\nLưu ý & Chống chỉ định: Pha đúng tỷ lệ nước hướng dẫn (không pha đặc hoặc đun sôi lại dung dịch đã pha); thận trọng ở người suy thận nặng hoặc nôn liên tục không uống được.\nBảo quản: Gói chưa mở để nơi khô ráo; dung dịch sau khi pha chỉ sử dụng trong vòng 24 giờ.' WHERE id = 16;
UPDATE medicines SET description = 'Công dụng chính: Thuốc kháng histamin thế hệ mới không kê đơn (OTC) chứa Loratadine 10mg giúp giảm triệu chứng viêm mũi dị ứng (hắt hơi, chảy nước mũi, ngứa mắt) và nổi mề đay.\nCách dùng tham khảo: Người lớn và trẻ từ 12 tuổi uống 1 viên/lần/ngày với nước lọc, ưu điểm ít gây buồn ngủ hơn các thuốc dị ứng thế hệ cũ.\nLưu ý & Chống chỉ định: Thận trọng ở người suy gan nặng, phụ nữ có thai hoặc đang cho con bú; ngừng thuốc vài ngày trước khi làm test dị ứng da nếu có chỉ định xét nghiệm.\nBảo quản: Bảo quản nơi khô thoáng dưới 30°C, tránh ẩm.' WHERE id = 17;
UPDATE medicines SET description = 'Công dụng chính: Thuốc kháng histamin không kê đơn (OTC) chứa Cetirizine 10mg giúp giảm nhanh các biểu hiện dị ứng theo mùa, sổ mũi, hắt hơi, ngứa mũi họng và mề đay mạn tính.\nCách dùng tham khảo: Người lớn và trẻ trên 12 tuổi uống 1 viên/ngày, nên uống vào buổi tối nếu nhận thấy cảm giác buồn ngủ nhẹ sau khi dùng thuốc.\nLưu ý & Chống chỉ định: Thận trọng khi lái xe hoặc vận hành máy móc; cần điều chỉnh liều hoặc hỏi ý kiến bác sĩ ở bệnh nhân suy thận. Sản phẩm áp dụng giới hạn mua trực tuyến tối đa 2 Hộp trong 30 ngày.\nBảo quản: Nơi khô ráo dưới 30°C, để nguyên trong vỉ đến lúc sử dụng.' WHERE id = 18;
UPDATE medicines SET description = 'Công dụng chính: Thuốc kê đơn (Rx) nhóm chẹn kênh canxi chứa Amlodipine 5mg, được bác sĩ chỉ định điều trị tăng huyết áp và dự phòng cơn đau thắt ngực ổn định.\nCách dùng tham khảo: Thuốc kê đơn — dùng đều đặn 1 lần mỗi ngày vào cùng khung giờ theo đúng liều lượng trên đơn thuốc; không tự ý ngưng thuốc đột ngột.\nLưu ý & Chống chỉ định: Có thể gây phù nhẹ mắt cá chân, đỏ bừng mặt hoặc chóng mặt lúc mới dùng; chống chỉ định khi tụt huyết áp nặng hoặc sốc tim. Hệ thống khóa bán trực tuyến đối với thuốc Rx.\nBảo quản: Nơi khô mát dưới 30°C, tránh ánh sáng.' WHERE id = 19;
UPDATE medicines SET description = 'Công dụng chính: Thuốc kê đơn (Rx) nhóm đối kháng thụ thể angiotensin II chứa Losartan 50mg giúp kiểm soát tăng huyết áp và bảo vệ chức năng thận ở một số nhóm bệnh nhân theo chỉ định y khoa.\nCách dùng tham khảo: Thuốc kê đơn — uống đúng liều lượng bác sĩ chỉ định hàng ngày, theo dõi huyết áp định kỳ và tái khám theo lịch hẹn.\nLưu ý & Chống chỉ định: Chống chỉ định tuyệt đối ở phụ nữ mang thai hoặc có dự định mang thai; thận trọng khi phối hợp với thuốc lợi tiểu giữ kali hay thuốc giảm đau NSAID. Không bán trực tuyến đối với thuốc kê đơn.\nBảo quản: Đựng trong vỉ kín nơi khô ráo dưới 30°C.' WHERE id = 20;
UPDATE medicines SET description = 'Công dụng chính: Dung dịch nhỏ mắt không kê đơn (OTC) giúp bổ sung độ ẩm tức thì, làm dịu cảm giác khô rát, mỏi mắt do dùng máy tính kéo dài, điều hòa hoặc bụi gió.\nCách dùng tham khảo: Nhỏ 1–2 giọt vào mỗi bên mắt khi thấy khô hoặc mỏi mắt; rửa tay sạch và tránh để đầu lọ chạm vào mí mắt hay bề mặt nhãn cầu khi nhỏ.\nLưu ý & Chống chỉ định: Không dùng nếu dung dịch đổi màu hoặc vẩn đục; tháo kính áp tròng mềm trước khi nhỏ trừ khi có hướng dẫn riêng, và khám chuyên khoa mắt nếu mắt đỏ đau kéo dài.\nBảo quản: Đậy nắp kín sau mỗi lần nhỏ; bỏ lọ sau 30 ngày kể từ lần mở nắp đầu tiên.' WHERE id = 21;
UPDATE medicines SET description = 'Công dụng chính: Thuốc kê đơn (Rx) dạng hỗn dịch xịt mũi chứa corticosteroid Fluticasone 50mcg giúp kiểm soát viêm niêm mạc mũi, nghẹt mũi và viêm mũi dị ứng mức độ vừa đến nặng.\nCách dùng tham khảo: Thuốc kê đơn — lắc nhẹ chai trước khi xịt và thực hiện đúng số nhát xịt vào mỗi bên mũi theo hướng dẫn của bác sĩ; giữ vệ sinh đầu vòi xịt sạch sẽ.\nLưu ý & Chống chỉ định: Không tự ý tăng liều hoặc dùng kéo dài không tái khám; báo cho bác sĩ nếu có chảy máu cam nhiều hoặc nhiễm nấm vùng mũi họng. Sản phẩm Rx bị chặn thanh toán trực tuyến.\nBảo quản: Bảo quản thẳng đứng ở nhiệt độ phòng 15–30°C, không làm đông lạnh.' WHERE id = 22;
UPDATE medicines SET description = 'Công dụng chính: Thuốc kê đơn (Rx) nhóm ức chế bơm proton (PPI) chứa Omeprazole 20mg, chỉ định điều trị trào ngược dạ dày thực quản, viêm loét dạ dày tá tràng theo đánh giá của bác sĩ.\nCách dùng tham khảo: Thuốc kê đơn — nuốt nguyên viên nang kháng dịch vị (không nhai hay nghiền vỡ hạt bên trong) trước bữa ăn sáng khoảng 30–60 phút theo đúng phác đồ kê đơn.\nLưu ý & Chống chỉ định: Dùng PPI kéo dài cần được bác sĩ theo dõi định kỳ; thận trọng khi dùng chung với Clopidogrel và không dùng để che lấp triệu chứng sụt cân hoặc nuốt nghẹn bất thường. Hệ thống không bán trực tuyến thuốc Rx.\nBảo quản: Đóng chặt nắp lọ chống ẩm ngay sau khi lấy thuốc, giữ dưới 25–30°C.' WHERE id = 23;
UPDATE medicines SET description = 'Công dụng chính: Thuốc kê đơn (Rx) dạng bình xịt định liều (MDI) chứa Salbutamol 100mcg giúp giãn phế quản nhanh trong xử trí cơn co thắt phế quản, hen suyễn hoặc COPD theo chỉ định bác sĩ.\nCách dùng tham khảo: Thuốc kê đơn — lắc kỹ bình xịt, hít sâu đồng bộ lúc ấn nhát xịt theo hướng dẫn kỹ thuật của nhân viên y tế; kiểm tra định kỳ số liều còn lại.\nLưu ý & Chống chỉ định: Có thể gây run tay nhẹ hoặc nhịp tim nhanh thoáng qua; nếu nhu cầu dùng bình cắt cơn tăng lên nhanh chóng, phải đi khám bác sĩ ngay để điều chỉnh phác đồ. Sản phẩm Rx không bán trực tuyến.\nBảo quản: Tránh nhiệt độ cao trên 30°C, không chọc thủng hoặc đốt bình nén ngay cả khi đã hết thuốc.' WHERE id = 24;
