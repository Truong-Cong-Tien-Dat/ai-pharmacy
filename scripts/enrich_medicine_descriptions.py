#!/usr/bin/env python3
"""Enrich all 24 medicine descriptions on ai_pharmacy and keep db/seed.sql &
db/migrations/004_v5_catalog_policies_and_images.sql synchronized."""

from __future__ import annotations

import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

DESCRIPTIONS: dict[int, str] = {
    1: (
        "Công dụng chính: Thuốc không kê đơn (OTC) chứa Paracetamol 500mg giúp giảm đau nhẹ đến vừa (đau đầu, đau răng, đau cơ khớp, đau bụng kinh) và hỗ trợ hạ sốt hiệu quả.\n"
        "Cách dùng tham khảo: Người lớn và trẻ em từ 12 tuổi trở lên uống 1–2 viên mỗi 4–6 giờ khi cần, không quá 8 viên (4g Paracetamol) trong 24 giờ; đọc kỹ hướng dẫn sử dụng trên bao bì.\n"
        "Lưu ý & Chống chỉ định: Thận trọng ở người suy gan, suy thận nặng hoặc người uống rượu bia thường xuyên; tránh dùng đồng thời với các chế phẩm khác có chứa Paracetamol để ngăn quá liều. Ngừng thuốc và hỏi bác sĩ nếu sốt cao kéo dài quá 3 ngày.\n"
        "Bảo quản: Nơi khô ráo, nhiệt độ dưới 30°C, tránh ánh sáng trực tiếp và để xa tầm tay trẻ em."
    ),
    2: (
        "Công dụng chính: Thuốc không kê đơn (OTC) phối hợp Paracetamol 500mg giúp hạ sốt nhanh và giảm các cơn đau đầu, đau nửa đầu, đau nhức cơ thể hiệu quả.\n"
        "Cách dùng tham khảo: Uống 1–2 viên với nước lọc sau khi ăn nếu dạ dày nhạy cảm, khoảng cách tối thiểu giữa hai lần uống là 4–6 giờ và không vượt quá liều khuyến cáo hàng ngày.\n"
        "Lưu ý & Chống chỉ định: Không dùng cho người mẫn cảm với Paracetamol hoặc người suy gan nặng; hạn chế đồ uống chứa cồn và caffeine khi đang sử dụng thuốc. Sản phẩm áp dụng giới hạn mua trực tuyến tối đa 2 Hộp trong 7 ngày.\n"
        "Bảo quản: Giữ trong vỉ kín ở nơi thoáng mát dưới 30°C, tránh ẩm ướt."
    ),
    3: (
        "Công dụng chính: Viên sủi Paracetamol 650mg (OTC) tan nhanh trong nước, giúp hấp thu nhanh để hạ sốt và giảm đau cấp tính.\n"
        "Cách dùng tham khảo: Hòa tan hoàn toàn 1 viên trong khoảng 150–200ml nước đun sôi để nguội trước khi uống; lặp lại sau mỗi 4–6 giờ nếu cần, tối đa 4g Paracetamol/ngày ở người trưởng thành.\n"
        "Lưu ý & Chống chỉ định: Lưu ý hàm lượng natri trong viên sủi đối với người tăng huyết áp hoặc cần ăn nhạt; không dùng quá liều quy định hoặc phối hợp thêm thuốc cảm cúm chứa Paracetamol.\n"
        "Bảo quản: Đóng kín tuýp/vỉ ngay sau khi lấy viên để tránh hút ẩm, bảo quản dưới 30°C."
    ),
    4: (
        "Công dụng chính: Kháng sinh kê đơn (Rx) nhóm beta-lactam chứa Amoxicillin 500mg, được chỉ định điều trị các nhiễm khuẩn đường hô hấp, tai mũi họng, tiết niệu và da mô mềm do vi khuẩn nhạy cảm.\n"
        "Cách dùng tham khảo: Thuốc kê đơn — chỉ sử dụng đúng liều lượng, số lần uống và đủ thời gian liệu trình do bác sĩ kê đơn; không tự ý ngừng thuốc giữa chừng.\n"
        "Lưu ý & Chống chỉ định: Chống chỉ định tuyệt đối ở người có tiền sử dị ứng với Penicillin hoặc Cephalosporin; báo ngay cho bác sĩ nếu nổi mề đay, khó thở hoặc tiêu chảy kéo dài. Sản phẩm Rx không hỗ trợ thanh toán trực tuyến.\n"
        "Bảo quản: Nơi khô ráo dưới 30°C, tránh ánh nắng trực tiếp và xa tầm tay trẻ em."
    ),
    5: (
        "Công dụng chính: Kháng sinh kê đơn (Rx) chứa hoạt chất Amoxicillin 500mg dạng viên nang dùng trong điều trị nhiễm khuẩn nhạy cảm như viêm xoang, viêm phế quản, viêm họng do vi khuẩn.\n"
        "Cách dùng tham khảo: Thuốc kê đơn — dùng theo đúng đơn thuốc của bác sĩ; nuốt nguyên viên nang với nước lọc, có thể uống trước hoặc sau bữa ăn theo hướng dẫn y tế.\n"
        "Lưu ý & Chống chỉ định: Không dùng cho người dị ứng kháng sinh nhóm beta-lactam hoặc bệnh nhân tăng bạch cầu đơn nhân nhiễm khuẩn; thận trọng ở người suy thận. Thuốc kê đơn không bán trực tuyến trên hệ thống.\n"
        "Bảo quản: Để trong bao bì gốc nơi khô mát dưới 30°C."
    ),
    6: (
        "Công dụng chính: Kháng sinh kê đơn (Rx) phối hợp Amoxicillin và Acid Clavulanic 625mg giúp mở rộng phổ kháng khuẩn đối với các chủng vi khuẩn tiết beta-lactamase.\n"
        "Cách dùng tham khảo: Thuốc kê đơn — sử dụng tuân thủ chặt chẽ chỉ định về liều dùng và khoảng cách giờ uống của bác sĩ (thường uống vào đầu bữa ăn để giảm kích ứng tiêu hóa).\n"
        "Lưu ý & Chống chỉ định: Chống chỉ định ở người dị ứng Penicillin hoặc từng có tiền sử vàng da/rối loạn chức năng gan liên quan Amoxicillin-Clavulanate. Không tự mua hoặc dùng lại đơn cũ; hệ thống khóa thanh toán trực tuyến đối với thuốc Rx.\n"
        "Bảo quản: Bảo quản nơi khô ráo dưới 25–30°C trong vỉ ép kín chống ẩm."
    ),
    7: (
        "Công dụng chính: Kháng sinh kê đơn (Rx) nhóm macrolid chứa Azithromycin 500mg, dùng trong điều trị nhiễm khuẩn hô hấp trên/dưới, viêm phổi cộng đồng hoặc nhiễm khuẩn da theo chẩn đoán bác sĩ.\n"
        "Cách dùng tham khảo: Thuốc kê đơn — uống 1 lần mỗi ngày đúng số ngày theo đơn bác sĩ; đọc kỹ tờ hướng dẫn kèm theo để tránh tương tác với thuốc kháng acid chứa nhôm/magnesi.\n"
        "Lưu ý & Chống chỉ định: Thận trọng ở người có bệnh lý gan mật, rối loạn nhịp tim hoặc kéo dài khoảng QT; ngừng thuốc và liên hệ cơ sở y tế nếu có phản ứng dị ứng nghiêm trọng. Sản phẩm Rx không hỗ trợ đặt mua trực tuyến.\n"
        "Bảo quản: Nhiệt độ phòng dưới 30°C, tránh ẩm và ánh sáng."
    ),
    8: (
        "Công dụng chính: Sản phẩm không kê đơn (OTC) bổ sung Vitamin C 500mg giúp tăng cường sức đề kháng, chống oxy hóa và hỗ trợ phục hồi sức khỏe khi mệt mỏi hoặc thiếu hụt vitamin C.\n"
        "Cách dùng tham khảo: Người lớn uống 1 viên mỗi ngày sau bữa ăn sáng hoặc trưa với nhiều nước; không nên uống vào buổi tối muộn để tránh gây khó ngủ nhẹ ở người nhạy cảm.\n"
        "Lưu ý & Chống chỉ định: Người có tiền sử sỏi thận oxalat, bệnh G6PD hoặc thừa sắt (thalassemia) cần hỏi ý kiến bác sĩ trước khi bổ sung liều cao; không dùng vượt quá nhu cầu khuyến nghị hàng ngày.\n"
        "Bảo quản: Đựng trong hộp kín nơi khô ráo, tránh nắng và nhiệt độ trên 30°C."
    ),
    9: (
        "Công dụng chính: Viên sủi Vitamin C 1000mg (OTC) hỗ trợ nâng cao miễn dịch, giảm mệt mỏi và bù đắp nhu cầu Vitamin C tăng cao ở người lao động nặng hoặc mới ốm dậy.\n"
        "Cách dùng tham khảo: Hòa tan 1 viên sủi trong 200ml nước mát vào buổi sáng sau ăn; chờ viên tan hết hoàn toàn trước khi uống.\n"
        "Lưu ý & Chống chỉ định: Không dùng liều cao kéo dài ở người bị sỏi tiết niệu, loét dạ dày tá tràng tiến triển hoặc người cần hạn chế muối natri. Đọc kỹ thành phần nếu đang dùng các thực phẩm bổ sung vitamin khác.\n"
        "Bảo quản: Đậy thật chặt nắp tuýp chống ẩm ngay sau khi dùng, để nơi khô mát."
    ),
    10: (
        "Công dụng chính: Sản phẩm không kê đơn (OTC) bổ sung Vitamin B1 (Thiamine) 100mg hỗ trợ chuyển hóa năng lượng, duy trì hoạt động hệ thần kinh và phòng ngừa thiếu hụt vitamin B1.\n"
        "Cách dùng tham khảo: Uống 1 viên mỗi ngày hoặc theo khuyến nghị trên bao bì; nên uống sau bữa ăn với một cốc nước đầy.\n"
        "Lưu ý & Chống chỉ định: Hiếm gặp phản ứng quá mẫn; thông báo cho dược sĩ/bác sĩ nếu đang điều trị bệnh lý mạn tính hoặc có tiền sử dị ứng với tá dược của thuốc.\n"
        "Bảo quản: Nơi khô thoáng dưới 30°C, tránh ánh sáng trực tiếp."
    ),
    11: (
        "Công dụng chính: Sản phẩm không kê đơn (OTC) kết hợp Canxi và Vitamin D giúp hỗ trợ xương răng chắc khỏe, tăng hấp thu canxi ở người trưởng thành, phụ nữ mang thai hoặc người lớn tuổi có nguy cơ loãng xương.\n"
        "Cách dùng tham khảo: Uống 1–2 viên mỗi ngày vào buổi sáng hoặc trưa cùng nhiều nước; tránh uống ngay trước khi đi ngủ hoặc dùng chung thời điểm với chế phẩm sắt.\n"
        "Lưu ý & Chống chỉ định: Không dùng cho người tăng canxi huyết, tăng canxi niệu hoặc sỏi thận canxi nặng; uống đủ nước trong ngày khi bổ sung canxi.\n"
        "Bảo quản: Để nơi khô ráo dưới 30°C, đậy kín bao bì sau mỗi lần sử dụng."
    ),
    12: (
        "Công dụng chính: Siro dược liệu không kê đơn (OTC) giúp làm dịu cổ họng, hỗ trợ long đờm và giảm triệu chứng ho khan, ho có đờm nhẹ do thay đổi thời tiết.\n"
        "Cách dùng tham khảo: Lắc kỹ chai trước khi dùng; đong đúng lượng bằng cốc chia vạch kèm theo theo độ tuổi ghi trên nhãn, uống sau ăn hoặc khi có cơn ho.\n"
        "Lưu ý & Chống chỉ định: Thận trọng ở người đái tháo đường nếu siro có chứa đường; đưa trẻ đi khám nếu ho kèm sốt cao, khó thở hoặc kéo dài quá 5–7 ngày không cải thiện.\n"
        "Bảo quản: Đóng chặt nắp sau khi mở, để nơi thoáng mát tránh nắng; dùng hết trong thời hạn khuyến cáo sau mở nắp."
    ),
    13: (
        "Công dụng chính: Siro Paracetamol không kê đơn (OTC) bào chế dạng dung dịch vị dễ uống, giúp hạ sốt và giảm đau nhẹ cho trẻ em theo cân nặng.\n"
        "Cách dùng tham khảo: Lắc đều chai và dùng xi-lanh/cốc đong chuẩn xác theo cân nặng ghi trên hướng dẫn sử dụng (thường cách nhau 4–6 giờ/lần, tối đa 4 lần/24 giờ); không ước lượng bằng thìa gia đình.\n"
        "Lưu ý & Chống chỉ định: Không tự ý phối hợp với thuốc hạ sốt đặt hậu môn hay chế phẩm chứa Paracetamol khác; đưa trẻ đi khám ngay nếu sốt trên 39°C, co giật hoặc lừ đừ.\n"
        "Bảo quản: Nhiệt độ dưới 30°C, không làm đông đá, để xa tầm tay trẻ em."
    ),
    14: (
        "Công dụng chính: Dung dịch súc miệng sát khuẩn không kê đơn (OTC) hỗ trợ làm sạch khoang miệng, giảm mảng bám, khử mùi hôi miệng và bảo vệ nướu răng khỏe mạnh.\n"
        "Cách dùng tham khảo: Ngậm khoảng 15–20ml dung dịch nguyên chất súc kỹ quanh khoang miệng trong 30 giây rồi nhổ bỏ, dùng 2 lần/ngày sau khi đánh răng.\n"
        "Lưu ý & Chống chỉ định: Chỉ dùng để súc miệng, tuyệt đối không được nuốt; không dùng cho trẻ nhỏ dưới 6 tuổi chưa kiểm soát được phản xạ nhổ và tránh ăn uống ngay trong 30 phút sau khi súc.\n"
        "Bảo quản: Để chai nơi mát dưới 30°C, tránh ánh sáng trực tiếp."
    ),
    15: (
        "Công dụng chính: Thuốc không kê đơn (OTC) chứa Loperamide 2mg hỗ trợ làm giảm nhu động ruột, giúp kiểm soát triệu chứng tiêu chảy cấp tính không biến chứng ở người lớn.\n"
        "Cách dùng tham khảo: Tham khảo liều khởi đầu và liều duy trì trên nhãn theo từng lần đi ngoài phân lỏng; luôn kết hợp bù nước và điện giải đầy đủ trong suốt thời gian bị tiêu chảy.\n"
        "Lưu ý & Chống chỉ định: Không dùng cho trẻ nhỏ dưới độ tuổi khuyến cáo, không dùng khi tiêu chảy có sốt cao hoặc phân nhầy máu; ngừng ngay và khám bác sĩ nếu triệu chứng không giảm sau 48 giờ hoặc xuất hiện chướng bụng.\n"
        "Bảo quản: Giữ nơi khô ráo dưới 30°C, tránh xa tầm với trẻ nhỏ."
    ),
    16: (
        "Công dụng chính: Gói bột pha uống không kê đơn (OTC) bổ sung điện giải và kẽm giúp bù nước nhanh chóng, phục hồi cân bằng muối khoáng khi tiêu chảy, nôn ói hoặc ra nhiều mồ hôi.\n"
        "Cách dùng tham khảo: Pha trọn vẹn 1 gói vào đúng lượng nước đun sôi để nguội ghi trên bao bì, khuấy tan hoàn toàn và uống từng ngụm nhỏ xuyên suốt trong ngày.\n"
        "Lưu ý & Chống chỉ định: Pha đúng tỷ lệ nước hướng dẫn (không pha đặc hoặc đun sôi lại dung dịch đã pha); thận trọng ở người suy thận nặng hoặc nôn liên tục không uống được.\n"
        "Bảo quản: Gói chưa mở để nơi khô ráo; dung dịch sau khi pha chỉ sử dụng trong vòng 24 giờ."
    ),
    17: (
        "Công dụng chính: Thuốc kháng histamin thế hệ mới không kê đơn (OTC) chứa Loratadine 10mg giúp giảm triệu chứng viêm mũi dị ứng (hắt hơi, chảy nước mũi, ngứa mắt) và nổi mề đay.\n"
        "Cách dùng tham khảo: Người lớn và trẻ từ 12 tuổi uống 1 viên/lần/ngày với nước lọc, ưu điểm ít gây buồn ngủ hơn các thuốc dị ứng thế hệ cũ.\n"
        "Lưu ý & Chống chỉ định: Thận trọng ở người suy gan nặng, phụ nữ có thai hoặc đang cho con bú; ngừng thuốc vài ngày trước khi làm test dị ứng da nếu có chỉ định xét nghiệm.\n"
        "Bảo quản: Bảo quản nơi khô thoáng dưới 30°C, tránh ẩm."
    ),
    18: (
        "Công dụng chính: Thuốc kháng histamin không kê đơn (OTC) chứa Cetirizine 10mg giúp giảm nhanh các biểu hiện dị ứng theo mùa, sổ mũi, hắt hơi, ngứa mũi họng và mề đay mạn tính.\n"
        "Cách dùng tham khảo: Người lớn và trẻ trên 12 tuổi uống 1 viên/ngày, nên uống vào buổi tối nếu nhận thấy cảm giác buồn ngủ nhẹ sau khi dùng thuốc.\n"
        "Lưu ý & Chống chỉ định: Thận trọng khi lái xe hoặc vận hành máy móc; cần điều chỉnh liều hoặc hỏi ý kiến bác sĩ ở bệnh nhân suy thận. Sản phẩm áp dụng giới hạn mua trực tuyến tối đa 2 Hộp trong 30 ngày.\n"
        "Bảo quản: Nơi khô ráo dưới 30°C, để nguyên trong vỉ đến lúc sử dụng."
    ),
    19: (
        "Công dụng chính: Thuốc kê đơn (Rx) nhóm chẹn kênh canxi chứa Amlodipine 5mg, được bác sĩ chỉ định điều trị tăng huyết áp và dự phòng cơn đau thắt ngực ổn định.\n"
        "Cách dùng tham khảo: Thuốc kê đơn — dùng đều đặn 1 lần mỗi ngày vào cùng khung giờ theo đúng liều lượng trên đơn thuốc; không tự ý ngưng thuốc đột ngột.\n"
        "Lưu ý & Chống chỉ định: Có thể gây phù nhẹ mắt cá chân, đỏ bừng mặt hoặc chóng mặt lúc mới dùng; chống chỉ định khi tụt huyết áp nặng hoặc sốc tim. Hệ thống khóa bán trực tuyến đối với thuốc Rx.\n"
        "Bảo quản: Nơi khô mát dưới 30°C, tránh ánh sáng."
    ),
    20: (
        "Công dụng chính: Thuốc kê đơn (Rx) nhóm đối kháng thụ thể angiotensin II chứa Losartan 50mg giúp kiểm soát tăng huyết áp và bảo vệ chức năng thận ở một số nhóm bệnh nhân theo chỉ định y khoa.\n"
        "Cách dùng tham khảo: Thuốc kê đơn — uống đúng liều lượng bác sĩ chỉ định hàng ngày, theo dõi huyết áp định kỳ và tái khám theo lịch hẹn.\n"
        "Lưu ý & Chống chỉ định: Chống chỉ định tuyệt đối ở phụ nữ mang thai hoặc có dự định mang thai; thận trọng khi phối hợp với thuốc lợi tiểu giữ kali hay thuốc giảm đau NSAID. Không bán trực tuyến đối với thuốc kê đơn.\n"
        "Bảo quản: Đựng trong vỉ kín nơi khô ráo dưới 30°C."
    ),
    21: (
        "Công dụng chính: Dung dịch nhỏ mắt không kê đơn (OTC) giúp bổ sung độ ẩm tức thì, làm dịu cảm giác khô rát, mỏi mắt do dùng máy tính kéo dài, điều hòa hoặc bụi gió.\n"
        "Cách dùng tham khảo: Nhỏ 1–2 giọt vào mỗi bên mắt khi thấy khô hoặc mỏi mắt; rửa tay sạch và tránh để đầu lọ chạm vào mí mắt hay bề mặt nhãn cầu khi nhỏ.\n"
        "Lưu ý & Chống chỉ định: Không dùng nếu dung dịch đổi màu hoặc vẩn đục; tháo kính áp tròng mềm trước khi nhỏ trừ khi có hướng dẫn riêng, và khám chuyên khoa mắt nếu mắt đỏ đau kéo dài.\n"
        "Bảo quản: Đậy nắp kín sau mỗi lần nhỏ; bỏ lọ sau 30 ngày kể từ lần mở nắp đầu tiên."
    ),
    22: (
        "Công dụng chính: Thuốc kê đơn (Rx) dạng hỗn dịch xịt mũi chứa corticosteroid Fluticasone 50mcg giúp kiểm soát viêm niêm mạc mũi, nghẹt mũi và viêm mũi dị ứng mức độ vừa đến nặng.\n"
        "Cách dùng tham khảo: Thuốc kê đơn — lắc nhẹ chai trước khi xịt và thực hiện đúng số nhát xịt vào mỗi bên mũi theo hướng dẫn của bác sĩ; giữ vệ sinh đầu vòi xịt sạch sẽ.\n"
        "Lưu ý & Chống chỉ định: Không tự ý tăng liều hoặc dùng kéo dài không tái khám; báo cho bác sĩ nếu có chảy máu cam nhiều hoặc nhiễm nấm vùng mũi họng. Sản phẩm Rx bị chặn thanh toán trực tuyến.\n"
        "Bảo quản: Bảo quản thẳng đứng ở nhiệt độ phòng 15–30°C, không làm đông lạnh."
    ),
    23: (
        "Công dụng chính: Thuốc kê đơn (Rx) nhóm ức chế bơm proton (PPI) chứa Omeprazole 20mg, chỉ định điều trị trào ngược dạ dày thực quản, viêm loét dạ dày tá tràng theo đánh giá của bác sĩ.\n"
        "Cách dùng tham khảo: Thuốc kê đơn — nuốt nguyên viên nang kháng dịch vị (không nhai hay nghiền vỡ hạt bên trong) trước bữa ăn sáng khoảng 30–60 phút theo đúng phác đồ kê đơn.\n"
        "Lưu ý & Chống chỉ định: Dùng PPI kéo dài cần được bác sĩ theo dõi định kỳ; thận trọng khi dùng chung với Clopidogrel và không dùng để che lấp triệu chứng sụt cân hoặc nuốt nghẹn bất thường. Hệ thống không bán trực tuyến thuốc Rx.\n"
        "Bảo quản: Đóng chặt nắp lọ chống ẩm ngay sau khi lấy thuốc, giữ dưới 25–30°C."
    ),
    24: (
        "Công dụng chính: Thuốc kê đơn (Rx) dạng bình xịt định liều (MDI) chứa Salbutamol 100mcg giúp giãn phế quản nhanh trong xử trí cơn co thắt phế quản, hen suyễn hoặc COPD theo chỉ định bác sĩ.\n"
        "Cách dùng tham khảo: Thuốc kê đơn — lắc kỹ bình xịt, hít sâu đồng bộ lúc ấn nhát xịt theo hướng dẫn kỹ thuật của nhân viên y tế; kiểm tra định kỳ số liều còn lại.\n"
        "Lưu ý & Chống chỉ định: Có thể gây run tay nhẹ hoặc nhịp tim nhanh thoáng qua; nếu nhu cầu dùng bình cắt cơn tăng lên nhanh chóng, phải đi khám bác sĩ ngay để điều chỉnh phác đồ. Sản phẩm Rx không bán trực tuyến.\n"
        "Bảo quản: Tránh nhiệt độ cao trên 30°C, không chọc thủng hoặc đốt bình nén ngay cả khi đã hết thuốc."
    ),
}


def sql_escape(text: str) -> str:
    return text.replace("\\", "\\\\").replace("'", "''").replace("\n", "\\n")


def main() -> None:
    env = {}
    for line in (ROOT / "backend/.env").read_text().splitlines():
        if "=" in line and not line.strip().startswith("#"):
            k, v = line.split("=", 1)
            env[k.strip()] = v.strip().strip('"').strip("'")

    cmd = [
        "mysql",
        "--protocol=tcp",
        f"-h{env.get('MYSQL_HOST', '127.0.0.1')}",
        f"-P{env.get('MYSQL_PORT', '3306')}",
        f"-u{env['MYSQL_USER']}",
        f"-p{env['MYSQL_PASSWORD']}",
        "ai_pharmacy",
        "--batch",
        "--skip-column-names",
    ]
    assert subprocess.run(cmd + ["-e", "SELECT DATABASE()"], capture_output=True, text=True, check=True).stdout.strip() == "ai_pharmacy"

    sql_lines = [f"UPDATE medicines SET description = '{sql_escape(desc)}' WHERE id = {med_id};" for med_id, desc in sorted(DESCRIPTIONS.items())]
    sql_blob = "\n".join(sql_lines)
    subprocess.run(cmd, input=sql_blob, text=True, capture_output=True, check=True)
    print(f"Updated descriptions for {len(DESCRIPTIONS)} medicines in ai_pharmacy.")

    # Verify DB state
    counts = subprocess.run(
        cmd + ["-e", "SELECT COUNT(*), MIN(CHAR_LENGTH(description)), MAX(CHAR_LENGTH(description)) FROM medicines;"],
        capture_output=True, text=True, check=True
    ).stdout.strip()
    print("DB description check (count, min_len, max_len):", counts)

    # Sync db/migrations/004_v5_catalog_policies_and_images.sql
    mig_path = ROOT / "db/migrations/004_v5_catalog_policies_and_images.sql"
    mig_text = mig_path.read_text()
    marker = "-- Mô tả chi tiết sản phẩm V5.0"
    if marker in mig_text:
        mig_text = mig_text.split(marker)[0].rstrip()
    mig_text = mig_text + "\n\n" + marker + "\n" + sql_blob + "\n"
    mig_path.write_text(mig_text)
    print(f"Synchronized {mig_path}")

    # Sync db/seed.sql so base seed also carries rich descriptions
    import re
    seed_path = ROOT / "db/seed.sql"
    seed_text = seed_path.read_text()
    for med_id, desc in sorted(DESCRIPTIONS.items()):
        escaped = sql_escape(desc)
        pattern = re.compile(
            rf"(\(\s*{med_id},\s*\d+,\s*'[^']+',\s*(?:'[^']*'|NULL),\s*(?:'[^']*'|NULL),\s*(?:'[^']*'|NULL),\s*'[^']+',\s*\n\s*)'(?:[^'\\]|\\.)*'(,\s*\d+,\s*'/files/medicines/[^']+',\s*1\))"
        )
        seed_text, count = pattern.subn(lambda m: f"{m.group(1)}'{escaped}'{m.group(2)}", seed_text, count=1)
        assert count == 1, f"Failed to sync description in db/seed.sql for id={med_id}"
    seed_path.write_text(seed_text)
    print(f"Synchronized {seed_path}")


if __name__ == "__main__":
    main()
