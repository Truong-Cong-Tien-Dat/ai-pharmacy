-- MySQL dump 10.13  Distrib 8.0.46, for Linux (x86_64)
--
-- Host: 127.0.0.1    Database: ai_pharmacy
-- ------------------------------------------------------
-- Server version	8.0.46-0ubuntu0.24.04.4

/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!50503 SET NAMES utf8mb4 */;
/*!40103 SET @OLD_TIME_ZONE=@@TIME_ZONE */;
/*!40103 SET TIME_ZONE='+00:00' */;
/*!40014 SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0 */;
/*!40014 SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0 */;
/*!40101 SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO' */;
/*!40111 SET @OLD_SQL_NOTES=@@SQL_NOTES, SQL_NOTES=0 */;

--
-- Table structure for table `cart_items`
--

DROP TABLE IF EXISTS `cart_items`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `cart_items` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `cart_id` int unsigned NOT NULL,
  `medicine_id` int unsigned NOT NULL,
  `quantity` int NOT NULL DEFAULT '1',
  `price` decimal(15,2) NOT NULL DEFAULT '0.00',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_cart_items_medicine` (`cart_id`,`medicine_id`),
  KEY `fk_cart_items_medicine` (`medicine_id`),
  CONSTRAINT `fk_cart_items_cart` FOREIGN KEY (`cart_id`) REFERENCES `carts` (`id`) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT `fk_cart_items_medicine` FOREIGN KEY (`medicine_id`) REFERENCES `medicines` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=47 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `cart_items`
--

LOCK TABLES `cart_items` WRITE;
/*!40000 ALTER TABLE `cart_items` DISABLE KEYS */;
/*!40000 ALTER TABLE `cart_items` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `carts`
--

DROP TABLE IF EXISTS `carts`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `carts` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `user_id` int unsigned NOT NULL,
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_carts_user` (`user_id`),
  CONSTRAINT `fk_carts_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=5 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `carts`
--

LOCK TABLES `carts` WRITE;
/*!40000 ALTER TABLE `carts` DISABLE KEYS */;
INSERT INTO `carts` VALUES (1,3,'2026-10-02 14:12:38','2026-10-02 14:12:38');
/*!40000 ALTER TABLE `carts` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `inventory`
--

DROP TABLE IF EXISTS `inventory`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `inventory` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `medicine_id` int unsigned NOT NULL,
  `quantity` int NOT NULL DEFAULT '0',
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_inventory_medicine` (`medicine_id`),
  CONSTRAINT `fk_inventory_medicine` FOREIGN KEY (`medicine_id`) REFERENCES `medicines` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=34 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `inventory`
--

LOCK TABLES `inventory` WRITE;
/*!40000 ALTER TABLE `inventory` DISABLE KEYS */;
INSERT INTO `inventory` VALUES (1,1,249,'2026-12-16 22:16:18'),(2,2,178,'2026-12-16 22:16:18'),(3,3,95,'2026-10-02 14:12:38'),(4,4,13,'2026-12-16 20:32:57'),(5,5,120,'2026-10-02 14:12:38'),(6,6,57,'2026-12-16 22:16:18'),(7,7,43,'2026-12-16 20:35:37'),(8,8,300,'2026-10-02 14:12:38'),(9,9,210,'2026-10-02 14:12:38'),(10,10,160,'2026-10-02 14:12:38'),(11,11,89,'2026-12-16 22:16:46'),(12,12,75,'2026-10-02 14:12:38'),(13,13,130,'2026-10-02 14:12:38'),(14,14,200,'2026-10-02 14:12:38'),(15,15,110,'2026-10-02 14:12:38'),(16,16,85,'2026-10-02 14:12:38'),(17,17,238,'2026-12-14 07:51:51'),(18,18,189,'2026-12-16 22:16:18'),(19,19,60,'2026-12-16 20:32:26'),(20,20,50,'2026-10-02 14:12:38'),(21,21,140,'2026-10-02 14:12:38'),(22,22,35,'2026-10-02 14:12:38'),(23,23,86,'2026-12-14 07:51:51'),(24,24,26,'2026-10-02 14:12:38'),(27,26,80,'2026-12-17 12:04:04'),(28,27,80,'2026-12-17 12:04:04'),(29,28,80,'2026-12-17 12:04:04'),(30,29,80,'2026-12-17 12:04:04'),(31,30,80,'2026-12-17 12:04:04');
/*!40000 ALTER TABLE `inventory` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `medicine_categories`
--

DROP TABLE IF EXISTS `medicine_categories`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `medicine_categories` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `name` varchar(120) COLLATE utf8mb4_unicode_ci NOT NULL,
  `description` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_categories_name` (`name`)
) ENGINE=InnoDB AUTO_INCREMENT=9 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `medicine_categories`
--

LOCK TABLES `medicine_categories` WRITE;
/*!40000 ALTER TABLE `medicine_categories` DISABLE KEYS */;
INSERT INTO `medicine_categories` VALUES (1,'Giảm đau - Hạ sốt','Thuốc giảm đau, hạ sốt thông thường','2026-10-02 14:12:38'),(2,'Kháng sinh','Thuốc kháng sinh, cần kê đơn bác sĩ','2026-10-02 14:12:38'),(3,'Vitamin - Khoáng chất','Bổ sung vitamin và khoáng chất','2026-10-02 14:12:38'),(4,'Hô hấp','Thuốc điều trị bệnh hô hấp','2026-10-02 14:12:38'),(5,'Tiêu hóa','Thuốc hỗ trợ tiêu hóa, dạ dày','2026-10-02 14:12:38'),(6,'Dị ứng','Thuốc chống dị ứng, kháng histamin','2026-10-02 14:12:38'),(7,'Tim mạch - Huyết áp','Thuốc tim mạch và huyết áp','2026-10-02 14:12:38'),(8,'Mắt - Tai - Mũi','Thuốc nhỏ mắt, tai, mũi','2026-10-02 14:12:38');
/*!40000 ALTER TABLE `medicine_categories` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `medicines`
--

DROP TABLE IF EXISTS `medicines`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `medicines` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `category_id` int unsigned DEFAULT NULL,
  `name` varchar(200) COLLATE utf8mb4_unicode_ci NOT NULL,
  `generic_name` varchar(160) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `brand_name` varchar(120) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `dosage` varchar(60) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `unit` varchar(30) COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'Hộp',
  `packaging_spec` varchar(120) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `units_per_pack` int unsigned DEFAULT NULL,
  `blisters_per_pack` int unsigned DEFAULT NULL,
  `description` text COLLATE utf8mb4_unicode_ci,
  `price` decimal(15,2) NOT NULL DEFAULT '0.00',
  `image_url` varchar(500) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `search_key` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `sale_classification` enum('UNKNOWN','OTC','RX') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'UNKNOWN',
  `classification_source` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `classified_by` int unsigned DEFAULT NULL,
  `classified_at` datetime DEFAULT NULL,
  `dosage_form` varchar(80) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `online_sale_allowed` tinyint(1) NOT NULL DEFAULT '0',
  `purchase_limit_enabled` tinyint(1) NOT NULL DEFAULT '0',
  `max_purchase_quantity` int unsigned DEFAULT NULL,
  `purchase_limit_days` int unsigned DEFAULT NULL,
  `restriction_reason` varchar(500) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `policy_updated_by` int unsigned DEFAULT NULL,
  `policy_updated_at` datetime DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_medicines_category` (`category_id`),
  KEY `idx_medicines_active` (`is_active`),
  KEY `idx_medicines_search_key` (`search_key`),
  KEY `fk_medicines_classifier` (`classified_by`),
  KEY `fk_medicines_policy_actor` (`policy_updated_by`),
  FULLTEXT KEY `ft_medicines_name` (`name`,`generic_name`,`brand_name`),
  CONSTRAINT `fk_medicines_category` FOREIGN KEY (`category_id`) REFERENCES `medicine_categories` (`id`) ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT `fk_medicines_classifier` FOREIGN KEY (`classified_by`) REFERENCES `users` (`id`) ON DELETE SET NULL,
  CONSTRAINT `fk_medicines_policy_actor` FOREIGN KEY (`policy_updated_by`) REFERENCES `users` (`id`) ON DELETE SET NULL
) ENGINE=InnoDB AUTO_INCREMENT=31 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `medicines`
--

LOCK TABLES `medicines` WRITE;
/*!40000 ALTER TABLE `medicines` DISABLE KEYS */;
INSERT INTO `medicines` VALUES (1,1,'Paracetamol Stella 500mg','Paracetamol','Stella','500mg','Hộp','Hộp 10 vỉ x 10 viên',100,10,'Công dụng chính: Thuốc không kê đơn (OTC) chứa Paracetamol 500mg giúp giảm đau nhẹ đến vừa (đau đầu, đau răng, đau cơ khớp, đau bụng kinh) và hỗ trợ hạ sốt hiệu quả.\nCách dùng tham khảo: Người lớn và trẻ em từ 12 tuổi trở lên uống 1–2 viên mỗi 4–6 giờ khi cần, không quá 8 viên (4g Paracetamol) trong 24 giờ; đọc kỹ hướng dẫn sử dụng trên bao bì.\nLưu ý & Chống chỉ định: Thận trọng ở người suy gan, suy thận nặng hoặc người uống rượu bia thường xuyên; tránh dùng đồng thời với các chế phẩm khác có chứa Paracetamol để ngăn quá liều. Ngừng thuốc và hỏi bác sĩ nếu sốt cao kéo dài quá 3 ngày.\nBảo quản: Nơi khô ráo, nhiệt độ dưới 30°C, tránh ánh sáng trực tiếp và để xa tầm tay trẻ em.',40000.00,'/files/medicines/real_01_paracetamol_stella.jpg','paracetamol stella 500mg',1,'2026-10-02 14:12:38','2026-12-16 23:04:28','OTC','Danh mục thuốc không kê đơn V5.0',1,'2026-12-11 11:32:29','Viên nén',1,1,2,30,'Giới hạn mua trực tuyến theo chính sách V5.0 (30 ngày)',1,'2026-12-11 11:32:29'),(2,1,'Panadol Extra 500mg','Paracetamol','Panadol','500mg','Hộp','Hộp 15 vỉ x 12 viên',180,15,'Công dụng chính: Thuốc không kê đơn (OTC) phối hợp Paracetamol 500mg giúp hạ sốt nhanh và giảm các cơn đau đầu, đau nửa đầu, đau nhức cơ thể hiệu quả.\nCách dùng tham khảo: Uống 1–2 viên với nước lọc sau khi ăn nếu dạ dày nhạy cảm, khoảng cách tối thiểu giữa hai lần uống là 4–6 giờ và không vượt quá liều khuyến cáo hàng ngày.\nLưu ý & Chống chỉ định: Không dùng cho người mẫn cảm với Paracetamol hoặc người suy gan nặng; hạn chế đồ uống chứa cồn và caffeine khi đang sử dụng thuốc. Sản phẩm áp dụng giới hạn mua trực tuyến tối đa 2 Hộp trong 7 ngày.\nBảo quản: Giữ trong vỉ kín ở nơi thoáng mát dưới 30°C, tránh ẩm ướt.',35000.00,'/files/medicines/real_02_panadol_extra.jpg','panadol extra 500mg',1,'2026-10-02 14:12:38','2026-12-16 23:04:28','OTC','Danh mục thuốc không kê đơn V5.0',1,'2026-12-11 11:32:29','Viên nén',1,1,2,7,'Giới hạn mua trực tuyến tối đa 2 Hộp trong 7 ngày',1,'2026-12-11 11:32:29'),(3,1,'Paracetamol 650mg Effervescent','Paracetamol','Oxypara','650mg','Hộp','Hộp 5 vỉ x 4 viên sủi',20,5,'Công dụng chính: Viên sủi Paracetamol 650mg (OTC) tan nhanh trong nước, giúp hấp thu nhanh để hạ sốt và giảm đau cấp tính.\nCách dùng tham khảo: Hòa tan hoàn toàn 1 viên trong khoảng 150–200ml nước đun sôi để nguội trước khi uống; lặp lại sau mỗi 4–6 giờ nếu cần, tối đa 4g Paracetamol/ngày ở người trưởng thành.\nLưu ý & Chống chỉ định: Lưu ý hàm lượng natri trong viên sủi đối với người tăng huyết áp hoặc cần ăn nhạt; không dùng quá liều quy định hoặc phối hợp thêm thuốc cảm cúm chứa Paracetamol.\nBảo quản: Đóng kín tuýp/vỉ ngay sau khi lấy viên để tránh hút ẩm, bảo quản dưới 30°C.',45000.00,'/files/medicines/real_03_paracetamol_eff.jpg','paracetamol 650mg effervescent',1,'2026-10-02 14:12:38','2026-12-16 23:04:28','OTC','Danh mục thuốc không kê đơn V5.0',1,'2026-12-11 11:32:29','Viên sủi',1,1,2,30,'Giới hạn mua trực tuyến theo chính sách V5.0 (30 ngày)',1,'2026-12-11 11:32:29'),(4,2,'Amoxicillin ABC 500mg','Amoxicillin','ABC','500mg','Hộp','Hộp 10 vỉ x 10 viên',100,10,'Công dụng chính: Kháng sinh kê đơn (Rx) nhóm beta-lactam chứa Amoxicillin 500mg, được chỉ định điều trị các nhiễm khuẩn đường hô hấp, tai mũi họng, tiết niệu và da mô mềm do vi khuẩn nhạy cảm.\nCách dùng tham khảo: Thuốc kê đơn — chỉ sử dụng đúng liều lượng, số lần uống và đủ thời gian liệu trình do bác sĩ kê đơn; không tự ý ngừng thuốc giữa chừng.\nLưu ý & Chống chỉ định: Chống chỉ định tuyệt đối ở người có tiền sử dị ứng với Penicillin hoặc Cephalosporin; báo ngay cho bác sĩ nếu nổi mề đay, khó thở hoặc tiêu chảy kéo dài. Sản phẩm Rx không hỗ trợ thanh toán trực tuyến.\nBảo quản: Nơi khô ráo dưới 30°C, tránh ánh nắng trực tiếp và xa tầm tay trẻ em.',62000.00,'/files/medicines/real_04_amoxicillin_abc.jpg','amoxicillin abc 500mg',1,'2026-10-02 14:12:38','2026-12-16 23:04:28','RX','Danh mục thuốc kê đơn bắt buộc V5.0',1,'2026-12-11 11:32:29','Viên nang',0,0,NULL,NULL,'Thuốc kê đơn — không bán trực tuyến theo chính sách V5.0',1,'2026-12-11 11:32:29'),(5,2,'Amoxicillin XYZ 500mg','Amoxicillin','XYZ','500mg','Hộp','Hộp 2 vỉ x 10 viên',20,2,'Công dụng chính: Kháng sinh kê đơn (Rx) chứa hoạt chất Amoxicillin 500mg dạng viên nang dùng trong điều trị nhiễm khuẩn nhạy cảm như viêm xoang, viêm phế quản, viêm họng do vi khuẩn.\nCách dùng tham khảo: Thuốc kê đơn — dùng theo đúng đơn thuốc của bác sĩ; nuốt nguyên viên nang với nước lọc, có thể uống trước hoặc sau bữa ăn theo hướng dẫn y tế.\nLưu ý & Chống chỉ định: Không dùng cho người dị ứng kháng sinh nhóm beta-lactam hoặc bệnh nhân tăng bạch cầu đơn nhân nhiễm khuẩn; thận trọng ở người suy thận. Thuốc kê đơn không bán trực tuyến trên hệ thống.\nBảo quản: Để trong bao bì gốc nơi khô mát dưới 30°C.',58000.00,'/files/medicines/real_05_amoxicillin_xyz.jpg','amoxicillin xyz 500mg',1,'2026-10-02 14:12:38','2026-12-16 23:04:28','RX','Danh mục thuốc kê đơn bắt buộc V5.0',1,'2026-12-11 11:32:29','Viên nang',0,0,NULL,NULL,'Thuốc kê đơn — không bán trực tuyến theo chính sách V5.0',1,'2026-12-11 11:32:29'),(6,2,'Augmentin 625mg','Amoxicillin + Clavulanic acid','GSK','625mg','Hộp','Hộp 2 vỉ x 7 viên',14,2,'Công dụng chính: Kháng sinh kê đơn (Rx) phối hợp Amoxicillin và Acid Clavulanic 625mg giúp mở rộng phổ kháng khuẩn đối với các chủng vi khuẩn tiết beta-lactamase.\nCách dùng tham khảo: Thuốc kê đơn — sử dụng tuân thủ chặt chẽ chỉ định về liều dùng và khoảng cách giờ uống của bác sĩ (thường uống vào đầu bữa ăn để giảm kích ứng tiêu hóa).\nLưu ý & Chống chỉ định: Chống chỉ định ở người dị ứng Penicillin hoặc từng có tiền sử vàng da/rối loạn chức năng gan liên quan Amoxicillin-Clavulanate. Không tự mua hoặc dùng lại đơn cũ; hệ thống khóa thanh toán trực tuyến đối với thuốc Rx.\nBảo quản: Bảo quản nơi khô ráo dưới 25–30°C trong vỉ ép kín chống ẩm.',145000.00,'/files/medicines/real_06_augmentin_625.jpg','augmentin 625mg',1,'2026-10-02 14:12:38','2026-12-16 23:04:28','RX','Danh mục thuốc kê đơn bắt buộc V5.0',1,'2026-12-11 11:32:29','Viên nén bao phim',0,0,NULL,NULL,'Thuốc kê đơn — không bán trực tuyến theo chính sách V5.0',1,'2026-12-11 11:32:29'),(7,2,'Azithromycin 500mg','Azithromycin','Zithromax','500mg','Hộp','Hộp 1 vỉ x 6 viên',6,1,'Công dụng chính: Kháng sinh kê đơn (Rx) nhóm macrolid chứa Azithromycin 500mg, dùng trong điều trị nhiễm khuẩn hô hấp trên/dưới, viêm phổi cộng đồng hoặc nhiễm khuẩn da theo chẩn đoán bác sĩ.\nCách dùng tham khảo: Thuốc kê đơn — uống 1 lần mỗi ngày đúng số ngày theo đơn bác sĩ; đọc kỹ tờ hướng dẫn kèm theo để tránh tương tác với thuốc kháng acid chứa nhôm/magnesi.\nLưu ý & Chống chỉ định: Thận trọng ở người có bệnh lý gan mật, rối loạn nhịp tim hoặc kéo dài khoảng QT; ngừng thuốc và liên hệ cơ sở y tế nếu có phản ứng dị ứng nghiêm trọng. Sản phẩm Rx không hỗ trợ đặt mua trực tuyến.\nBảo quản: Nhiệt độ phòng dưới 30°C, tránh ẩm và ánh sáng.',98000.00,'/files/medicines/real_07_azithromycin_500.jpg','azithromycin 500mg',1,'2026-10-02 14:12:38','2026-12-16 23:04:28','RX','Danh mục thuốc kê đơn bắt buộc V5.0',1,'2026-12-11 11:32:29','Viên nén bao phim',0,0,NULL,NULL,'Thuốc kê đơn — không bán trực tuyến theo chính sách V5.0',1,'2026-12-11 11:32:29'),(8,3,'Vitamin C Stella 500mg','Vitamin C (Acid ascorbic)','Stella','500mg','Hộp','Hộp 10 vỉ x 10 viên',100,10,'Công dụng chính: Sản phẩm không kê đơn (OTC) bổ sung Vitamin C 500mg giúp tăng cường sức đề kháng, chống oxy hóa và hỗ trợ phục hồi sức khỏe khi mệt mỏi hoặc thiếu hụt vitamin C.\nCách dùng tham khảo: Người lớn uống 1 viên mỗi ngày sau bữa ăn sáng hoặc trưa với nhiều nước; không nên uống vào buổi tối muộn để tránh gây khó ngủ nhẹ ở người nhạy cảm.\nLưu ý & Chống chỉ định: Người có tiền sử sỏi thận oxalat, bệnh G6PD hoặc thừa sắt (thalassemia) cần hỏi ý kiến bác sĩ trước khi bổ sung liều cao; không dùng vượt quá nhu cầu khuyến nghị hàng ngày.\nBảo quản: Đựng trong hộp kín nơi khô ráo, tránh nắng và nhiệt độ trên 30°C.',35000.00,'/files/medicines/real_08_vitamin_c_500.jpg','vitamin c stella 500mg',1,'2026-10-02 14:12:38','2026-12-16 23:04:28','OTC','Danh mục thuốc không kê đơn V5.0',1,'2026-12-11 11:32:29','Viên nén',1,0,NULL,NULL,NULL,1,'2026-12-11 11:32:29'),(9,3,'Vitamin C 1000mg Effervescent','Vitamin C','C Eff','1000mg','Tuýp','Tuýp 20 viên sủi',20,NULL,'Công dụng chính: Viên sủi Vitamin C 1000mg (OTC) hỗ trợ nâng cao miễn dịch, giảm mệt mỏi và bù đắp nhu cầu Vitamin C tăng cao ở người lao động nặng hoặc mới ốm dậy.\nCách dùng tham khảo: Hòa tan 1 viên sủi trong 200ml nước mát vào buổi sáng sau ăn; chờ viên tan hết hoàn toàn trước khi uống.\nLưu ý & Chống chỉ định: Không dùng liều cao kéo dài ở người bị sỏi tiết niệu, loét dạ dày tá tràng tiến triển hoặc người cần hạn chế muối natri. Đọc kỹ thành phần nếu đang dùng các thực phẩm bổ sung vitamin khác.\nBảo quản: Đậy thật chặt nắp tuýp chống ẩm ngay sau khi dùng, để nơi khô mát.',48000.00,'/files/medicines/real_09_vitamin_c_1000_eff.jpg','vitamin c 1000mg effervescent',1,'2026-10-02 14:12:38','2026-12-16 23:04:28','OTC','Danh mục thuốc không kê đơn V5.0',1,'2026-12-11 11:32:29','Viên sủi',1,0,NULL,NULL,NULL,1,'2026-12-11 11:32:29'),(10,3,'Vitamin B1 100mg','Thiamine','B1','100mg','Hộp','Hộp 10 vỉ x 10 viên',100,10,'Công dụng chính: Sản phẩm không kê đơn (OTC) bổ sung Vitamin B1 (Thiamine) 100mg hỗ trợ chuyển hóa năng lượng, duy trì hoạt động hệ thần kinh và phòng ngừa thiếu hụt vitamin B1.\nCách dùng tham khảo: Uống 1 viên mỗi ngày hoặc theo khuyến nghị trên bao bì; nên uống sau bữa ăn với một cốc nước đầy.\nLưu ý & Chống chỉ định: Hiếm gặp phản ứng quá mẫn; thông báo cho dược sĩ/bác sĩ nếu đang điều trị bệnh lý mạn tính hoặc có tiền sử dị ứng với tá dược của thuốc.\nBảo quản: Nơi khô thoáng dưới 30°C, tránh ánh sáng trực tiếp.',25000.00,'/files/medicines/real_10_vitamin_b1_100.jpg','vitamin b1 100mg',1,'2026-10-02 14:12:38','2026-12-16 23:04:28','OTC','Danh mục thuốc không kê đơn V5.0',1,'2026-12-11 11:32:29','Viên nén',1,0,NULL,NULL,NULL,1,'2026-12-11 11:32:29'),(11,3,'Canxi + Vitamin D','Calcium + Cholecalciferol','Osteo','600mg','Hộp','Hộp 3 vỉ x 10 viên',30,3,'Công dụng chính: Sản phẩm không kê đơn (OTC) kết hợp Canxi và Vitamin D giúp hỗ trợ xương răng chắc khỏe, tăng hấp thu canxi ở người trưởng thành, phụ nữ mang thai hoặc người lớn tuổi có nguy cơ loãng xương.\nCách dùng tham khảo: Uống 1–2 viên mỗi ngày vào buổi sáng hoặc trưa cùng nhiều nước; tránh uống ngay trước khi đi ngủ hoặc dùng chung thời điểm với chế phẩm sắt.\nLưu ý & Chống chỉ định: Không dùng cho người tăng canxi huyết, tăng canxi niệu hoặc sỏi thận canxi nặng; uống đủ nước trong ngày khi bổ sung canxi.\nBảo quản: Để nơi khô ráo dưới 30°C, đậy kín bao bì sau mỗi lần sử dụng.',79000.00,'/files/medicines/real_11_canxi_vitamin_d.jpg','canxi + vitamin d',1,'2026-10-02 14:12:38','2026-12-16 23:04:28','OTC','Danh mục thuốc không kê đơn V5.0',1,'2026-12-11 11:32:29','Viên nén',1,1,3,30,'Giới hạn mua trực tuyến tối đa 3 Hộp trong 30 ngày',1,'2026-12-11 11:32:29'),(12,4,'Siro ho bổ phế','Dược liệu','Phế Phì',NULL,'Chai','Chai 125ml',NULL,NULL,'Công dụng chính: Siro dược liệu không kê đơn (OTC) giúp làm dịu cổ họng, hỗ trợ long đờm và giảm triệu chứng ho khan, ho có đờm nhẹ do thay đổi thời tiết.\nCách dùng tham khảo: Lắc kỹ chai trước khi dùng; đong đúng lượng bằng cốc chia vạch kèm theo theo độ tuổi ghi trên nhãn, uống sau ăn hoặc khi có cơn ho.\nLưu ý & Chống chỉ định: Thận trọng ở người đái tháo đường nếu siro có chứa đường; đưa trẻ đi khám nếu ho kèm sốt cao, khó thở hoặc kéo dài quá 5–7 ngày không cải thiện.\nBảo quản: Đóng chặt nắp sau khi mở, để nơi thoáng mát tránh nắng; dùng hết trong thời hạn khuyến cáo sau mở nắp.',55000.00,'/files/medicines/real_12_siro_ho_bo_phe.jpg','siro ho bổ phế',1,'2026-10-02 14:12:38','2026-12-16 23:04:28','OTC','Danh mục thuốc không kê đơn V5.0',1,'2026-12-11 11:32:29','Siro',1,0,NULL,NULL,NULL,1,'2026-12-11 11:32:29'),(13,4,'Paracetamol Sirup 60ml','Paracetamol','Stella',NULL,'Chai','Chai 60ml',NULL,NULL,'Công dụng chính: Siro Paracetamol không kê đơn (OTC) bào chế dạng dung dịch vị dễ uống, giúp hạ sốt và giảm đau nhẹ cho trẻ em theo cân nặng.\nCách dùng tham khảo: Lắc đều chai và dùng xi-lanh/cốc đong chuẩn xác theo cân nặng ghi trên hướng dẫn sử dụng (thường cách nhau 4–6 giờ/lần, tối đa 4 lần/24 giờ); không ước lượng bằng thìa gia đình.\nLưu ý & Chống chỉ định: Không tự ý phối hợp với thuốc hạ sốt đặt hậu môn hay chế phẩm chứa Paracetamol khác; đưa trẻ đi khám ngay nếu sốt trên 39°C, co giật hoặc lừ đừ.\nBảo quản: Nhiệt độ dưới 30°C, không làm đông đá, để xa tầm tay trẻ em.',38000.00,'/files/medicines/med_13_paracetamol_sirup.png','paracetamol sirup 60ml',1,'2026-10-02 14:12:38','2026-12-16 23:04:29','OTC','Danh mục thuốc không kê đơn V5.0',1,'2026-12-11 11:32:29','Siro',1,1,2,30,'Giới hạn mua trực tuyến theo chính sách V5.0 (30 ngày)',1,'2026-12-11 11:32:29'),(14,4,'Nước súc miệng Vitas','Sát khuẩn','Vitas',NULL,'Chai 250ml','Chai 250ml',NULL,NULL,'Công dụng chính: Dung dịch súc miệng sát khuẩn không kê đơn (OTC) hỗ trợ làm sạch khoang miệng, giảm mảng bám, khử mùi hôi miệng và bảo vệ nướu răng khỏe mạnh.\nCách dùng tham khảo: Ngậm khoảng 15–20ml dung dịch nguyên chất súc kỹ quanh khoang miệng trong 30 giây rồi nhổ bỏ, dùng 2 lần/ngày sau khi đánh răng.\nLưu ý & Chống chỉ định: Chỉ dùng để súc miệng, tuyệt đối không được nuốt; không dùng cho trẻ nhỏ dưới 6 tuổi chưa kiểm soát được phản xạ nhổ và tránh ăn uống ngay trong 30 phút sau khi súc.\nBảo quản: Để chai nơi mát dưới 30°C, tránh ánh sáng trực tiếp.',32000.00,'/files/medicines/real_14_nuoc_suc_mieng.jpg','nước súc miệng vitas',1,'2026-10-02 14:12:38','2026-12-16 23:04:29','OTC','Danh mục thuốc không kê đơn V5.0',1,'2026-12-11 11:32:29','Dung dịch',1,0,NULL,NULL,NULL,1,'2026-12-11 11:32:29'),(15,5,'Men tiêu hóa Imodium','Loperamide','Imodium','2mg','Hộp','Hộp 5 vỉ x 10 viên',50,5,'Công dụng chính: Thuốc không kê đơn (OTC) chứa Loperamide 2mg hỗ trợ làm giảm nhu động ruột, giúp kiểm soát triệu chứng tiêu chảy cấp tính không biến chứng ở người lớn.\nCách dùng tham khảo: Tham khảo liều khởi đầu và liều duy trì trên nhãn theo từng lần đi ngoài phân lỏng; luôn kết hợp bù nước và điện giải đầy đủ trong suốt thời gian bị tiêu chảy.\nLưu ý & Chống chỉ định: Không dùng cho trẻ nhỏ dưới độ tuổi khuyến cáo, không dùng khi tiêu chảy có sốt cao hoặc phân nhầy máu; ngừng ngay và khám bác sĩ nếu triệu chứng không giảm sau 48 giờ hoặc xuất hiện chướng bụng.\nBảo quản: Giữ nơi khô ráo dưới 30°C, tránh xa tầm với trẻ nhỏ.',42000.00,'/files/medicines/real_15_men_tieu_hoa.jpg','men tiêu hóa imodium',1,'2026-10-02 14:12:38','2026-12-16 23:04:29','OTC','Danh mục thuốc không kê đơn V5.0',1,'2026-12-11 11:32:29','Viên nang',1,1,2,30,'Giới hạn mua trực tuyến theo chính sách V5.0 (30 ngày)',1,'2026-12-11 11:32:29'),(16,5,'Gastrolyt-M','Oresol + Kẽm','Dom pharm',NULL,'Hộp','Hộp 20 gói bột pha',20,NULL,'Công dụng chính: Gói bột pha uống không kê đơn (OTC) bổ sung điện giải và kẽm giúp bù nước nhanh chóng, phục hồi cân bằng muối khoáng khi tiêu chảy, nôn ói hoặc ra nhiều mồ hôi.\nCách dùng tham khảo: Pha trọn vẹn 1 gói vào đúng lượng nước đun sôi để nguội ghi trên bao bì, khuấy tan hoàn toàn và uống từng ngụm nhỏ xuyên suốt trong ngày.\nLưu ý & Chống chỉ định: Pha đúng tỷ lệ nước hướng dẫn (không pha đặc hoặc đun sôi lại dung dịch đã pha); thận trọng ở người suy thận nặng hoặc nôn liên tục không uống được.\nBảo quản: Gói chưa mở để nơi khô ráo; dung dịch sau khi pha chỉ sử dụng trong vòng 24 giờ.',29000.00,'/files/medicines/real_16_gastrolyt_m.jpg','gastrolyt-m',1,'2026-10-02 14:12:38','2026-12-16 23:04:29','OTC','Danh mục thuốc không kê đơn V5.0',1,'2026-12-11 11:32:29','Bột pha uống',1,0,NULL,NULL,NULL,1,'2026-12-11 11:32:29'),(17,6,'Loratadine 10mg','Loratadine','Claritin','10mg','Hộp','Hộp 3 vỉ x 10 viên',30,3,'Công dụng chính: Thuốc kháng histamin thế hệ mới không kê đơn (OTC) chứa Loratadine 10mg giúp giảm triệu chứng viêm mũi dị ứng (hắt hơi, chảy nước mũi, ngứa mắt) và nổi mề đay.\nCách dùng tham khảo: Người lớn và trẻ từ 12 tuổi uống 1 viên/lần/ngày với nước lọc, ưu điểm ít gây buồn ngủ hơn các thuốc dị ứng thế hệ cũ.\nLưu ý & Chống chỉ định: Thận trọng ở người suy gan nặng, phụ nữ có thai hoặc đang cho con bú; ngừng thuốc vài ngày trước khi làm test dị ứng da nếu có chỉ định xét nghiệm.\nBảo quản: Bảo quản nơi khô thoáng dưới 30°C, tránh ẩm.',33000.00,'/files/medicines/real_17_loratadine_10.jpg','loratadine 10mg',1,'2026-10-02 14:12:38','2026-12-16 23:04:29','OTC','Danh mục thuốc không kê đơn V5.0',1,'2026-12-11 11:32:29','Viên nén',1,1,2,30,'Giới hạn mua trực tuyến theo chính sách V5.0 (30 ngày)',1,'2026-12-11 11:32:29'),(18,6,'Cetirizine 10mg','Cetirizine','Zyrtec','10mg','Hộp','Hộp 3 vỉ x 10 viên',30,3,'Công dụng chính: Thuốc kháng histamin không kê đơn (OTC) chứa Cetirizine 10mg giúp giảm nhanh các biểu hiện dị ứng theo mùa, sổ mũi, hắt hơi, ngứa mũi họng và mề đay mạn tính.\nCách dùng tham khảo: Người lớn và trẻ trên 12 tuổi uống 1 viên/ngày, nên uống vào buổi tối nếu nhận thấy cảm giác buồn ngủ nhẹ sau khi dùng thuốc.\nLưu ý & Chống chỉ định: Thận trọng khi lái xe hoặc vận hành máy móc; cần điều chỉnh liều hoặc hỏi ý kiến bác sĩ ở bệnh nhân suy thận. Sản phẩm áp dụng giới hạn mua trực tuyến tối đa 2 Hộp trong 30 ngày.\nBảo quản: Nơi khô ráo dưới 30°C, để nguyên trong vỉ đến lúc sử dụng.',27000.00,'/files/medicines/real_18_cetirizine_10.jpg','cetirizine 10mg',1,'2026-10-02 14:12:38','2026-12-16 23:04:29','OTC','Danh mục thuốc không kê đơn V5.0',1,'2026-12-11 11:32:29','Viên nén',1,1,2,30,'Giới hạn mua trực tuyến theo chính sách V5.0 (30 ngày)',1,'2026-12-11 11:32:29'),(19,7,'Amlodipine 5mg','Amlodipine','Norvasc','5mg','Hộp','Hộp 3 vỉ x 10 viên',30,3,'Công dụng chính: Thuốc kê đơn (Rx) nhóm chẹn kênh canxi chứa Amlodipine 5mg, được bác sĩ chỉ định điều trị tăng huyết áp và dự phòng cơn đau thắt ngực ổn định.\nCách dùng tham khảo: Thuốc kê đơn — dùng đều đặn 1 lần mỗi ngày vào cùng khung giờ theo đúng liều lượng trên đơn thuốc; không tự ý ngưng thuốc đột ngột.\nLưu ý & Chống chỉ định: Có thể gây phù nhẹ mắt cá chân, đỏ bừng mặt hoặc chóng mặt lúc mới dùng; chống chỉ định khi tụt huyết áp nặng hoặc sốc tim. Hệ thống khóa bán trực tuyến đối với thuốc Rx.\nBảo quản: Nơi khô mát dưới 30°C, tránh ánh sáng.',56000.00,'/files/medicines/real_19_amlodipine_5.jpg','amlodipine 5mg',1,'2026-10-02 14:12:38','2026-12-16 23:04:29','RX','Danh mục thuốc kê đơn bắt buộc V5.0',1,'2026-12-11 11:32:29','Viên nén',0,0,NULL,NULL,'Thuốc kê đơn — không bán trực tuyến theo chính sách V5.0',1,'2026-12-11 11:32:29'),(20,7,'Losartan 50mg','Losartan','Cozaar','50mg','Hộp','Hộp 3 vỉ x 10 viên',30,3,'Công dụng chính: Thuốc kê đơn (Rx) nhóm đối kháng thụ thể angiotensin II chứa Losartan 50mg giúp kiểm soát tăng huyết áp và bảo vệ chức năng thận ở một số nhóm bệnh nhân theo chỉ định y khoa.\nCách dùng tham khảo: Thuốc kê đơn — uống đúng liều lượng bác sĩ chỉ định hàng ngày, theo dõi huyết áp định kỳ và tái khám theo lịch hẹn.\nLưu ý & Chống chỉ định: Chống chỉ định tuyệt đối ở phụ nữ mang thai hoặc có dự định mang thai; thận trọng khi phối hợp với thuốc lợi tiểu giữ kali hay thuốc giảm đau NSAID. Không bán trực tuyến đối với thuốc kê đơn.\nBảo quản: Đựng trong vỉ kín nơi khô ráo dưới 30°C.',72000.00,'/files/medicines/real_20_losartan_50.jpg','losartan 50mg',1,'2026-10-02 14:12:38','2026-12-16 23:04:29','RX','Danh mục thuốc kê đơn bắt buộc V5.0',1,'2026-12-11 11:32:29','Viên nén bao phim',0,0,NULL,NULL,'Thuốc kê đơn — không bán trực tuyến theo chính sách V5.0',1,'2026-12-11 11:32:29'),(21,8,'Nước mắt nhân tạo','Carboxymethylcellulose','Refresh',NULL,'Chai 10ml','Chai 10ml',NULL,NULL,'Công dụng chính: Dung dịch nhỏ mắt không kê đơn (OTC) giúp bổ sung độ ẩm tức thì, làm dịu cảm giác khô rát, mỏi mắt do dùng máy tính kéo dài, điều hòa hoặc bụi gió.\nCách dùng tham khảo: Nhỏ 1–2 giọt vào mỗi bên mắt khi thấy khô hoặc mỏi mắt; rửa tay sạch và tránh để đầu lọ chạm vào mí mắt hay bề mặt nhãn cầu khi nhỏ.\nLưu ý & Chống chỉ định: Không dùng nếu dung dịch đổi màu hoặc vẩn đục; tháo kính áp tròng mềm trước khi nhỏ trừ khi có hướng dẫn riêng, và khám chuyên khoa mắt nếu mắt đỏ đau kéo dài.\nBảo quản: Đậy nắp kín sau mỗi lần nhỏ; bỏ lọ sau 30 ngày kể từ lần mở nắp đầu tiên.',45000.00,'/files/medicines/real_21_nuoc_mat_nhan_tao.jpg','nước mắt nhân tạo',1,'2026-10-02 14:12:38','2026-12-16 23:04:29','OTC','Danh mục thuốc không kê đơn V5.0',1,'2026-12-11 11:32:29','Dung dịch nhỏ mắt',1,0,NULL,NULL,NULL,1,'2026-12-11 11:32:29'),(22,8,'Xịt mũi Fluticasone','Fluticasone','Flonase','50mcg','Chai xịt','Chai xịt 120 liều',NULL,NULL,'Công dụng chính: Thuốc kê đơn (Rx) dạng hỗn dịch xịt mũi chứa corticosteroid Fluticasone 50mcg giúp kiểm soát viêm niêm mạc mũi, nghẹt mũi và viêm mũi dị ứng mức độ vừa đến nặng.\nCách dùng tham khảo: Thuốc kê đơn — lắc nhẹ chai trước khi xịt và thực hiện đúng số nhát xịt vào mỗi bên mũi theo hướng dẫn của bác sĩ; giữ vệ sinh đầu vòi xịt sạch sẽ.\nLưu ý & Chống chỉ định: Không tự ý tăng liều hoặc dùng kéo dài không tái khám; báo cho bác sĩ nếu có chảy máu cam nhiều hoặc nhiễm nấm vùng mũi họng. Sản phẩm Rx bị chặn thanh toán trực tuyến.\nBảo quản: Bảo quản thẳng đứng ở nhiệt độ phòng 15–30°C, không làm đông lạnh.',89000.00,'/files/medicines/real_22_xit_mui_fluticasone.jpg','xịt mũi fluticasone',1,'2026-10-02 14:12:38','2026-12-16 23:04:29','RX','Danh mục thuốc kê đơn bắt buộc V5.0',1,'2026-12-11 11:32:29','Hỗn dịch xịt mũi',0,0,NULL,NULL,'Thuốc kê đơn — không bán trực tuyến theo chính sách V5.0',1,'2026-12-11 11:32:29'),(23,5,'Omeprazole 20mg','Omeprazole','Prilosec','20mg','Hộp','Hộp 2 vỉ x 7 viên',14,2,'Công dụng chính: Thuốc kê đơn (Rx) nhóm ức chế bơm proton (PPI) chứa Omeprazole 20mg, chỉ định điều trị trào ngược dạ dày thực quản, viêm loét dạ dày tá tràng theo đánh giá của bác sĩ.\nCách dùng tham khảo: Thuốc kê đơn — nuốt nguyên viên nang kháng dịch vị (không nhai hay nghiền vỡ hạt bên trong) trước bữa ăn sáng khoảng 30–60 phút theo đúng phác đồ kê đơn.\nLưu ý & Chống chỉ định: Dùng PPI kéo dài cần được bác sĩ theo dõi định kỳ; thận trọng khi dùng chung với Clopidogrel và không dùng để che lấp triệu chứng sụt cân hoặc nuốt nghẹn bất thường. Hệ thống không bán trực tuyến thuốc Rx.\nBảo quản: Đóng chặt nắp lọ chống ẩm ngay sau khi lấy thuốc, giữ dưới 25–30°C.',45000.00,'/files/medicines/real_23_omeprazole_20.jpg','omeprazole 20mg',1,'2026-10-02 14:12:38','2026-12-16 23:04:29','RX','Danh mục thuốc kê đơn bắt buộc V5.0',1,'2026-12-11 11:32:29','Viên nang kháng dịch vị',0,0,NULL,NULL,'Thuốc kê đơn — không bán trực tuyến theo chính sách V5.0',1,'2026-12-11 11:32:29'),(24,4,'Salbutamol inhaler','Salbutamol','Ventolin','100mcg','Bình xịt','Bình xịt 200 liều',NULL,NULL,'Công dụng chính: Thuốc kê đơn (Rx) dạng bình xịt định liều (MDI) chứa Salbutamol 100mcg giúp giãn phế quản nhanh trong xử trí cơn co thắt phế quản, hen suyễn hoặc COPD theo chỉ định bác sĩ.\nCách dùng tham khảo: Thuốc kê đơn — lắc kỹ bình xịt, hít sâu đồng bộ lúc ấn nhát xịt theo hướng dẫn kỹ thuật của nhân viên y tế; kiểm tra định kỳ số liều còn lại.\nLưu ý & Chống chỉ định: Có thể gây run tay nhẹ hoặc nhịp tim nhanh thoáng qua; nếu nhu cầu dùng bình cắt cơn tăng lên nhanh chóng, phải đi khám bác sĩ ngay để điều chỉnh phác đồ. Sản phẩm Rx không bán trực tuyến.\nBảo quản: Tránh nhiệt độ cao trên 30°C, không chọc thủng hoặc đốt bình nén ngay cả khi đã hết thuốc.',89000.00,'/files/medicines/real_24_salbutamol_inhaler.jpg','salbutamol inhaler',1,'2026-10-02 14:12:38','2026-12-16 23:04:29','RX','Danh mục thuốc kê đơn bắt buộc V5.0',1,'2026-12-11 11:32:29','Bình xịt định liều',0,0,NULL,NULL,'Thuốc kê đơn — không bán trực tuyến theo chính sách V5.0',1,'2026-12-11 11:32:29'),(26,5,'NITIDINE 150mg','Nizatidin','NITIDINE','150mg','Hộp','Hộp 10 ống',10,NULL,'Công dụng chính: Thuốc kê đơn (Rx) chứa Nizatidin 150mg thuộc nhóm đối kháng thụ thể H2, giúp giảm tiết acid dịch vị trong điều trị loét dạ dày tá tràng và trào ngược dạ dày thực quản.\nCách dùng tham khảo: Thuốc kê đơn — dùng dung dịch uống theo đúng liều lượng và thời điểm bác sĩ chỉ định (thường uống trước bữa ăn).\nLưu ý & Chống chỉ định: Cần khám loại trừ nguy cơ ác tính đường tiêu hóa trước khi dùng; thận trọng ở người suy gan hoặc suy thận.\nBảo quản: Nơi khô mát dưới 30°C, tránh ánh sáng trực tiếp và để xa tầm tay trẻ em.',85000.00,'/files/medicines/nitidine-150mg.jpg','nitidine 150mg',1,'2026-12-17 12:04:03','2026-12-17 12:04:03','RX','Danh mục thuốc kê đơn bệnh viện (bổ sung demo)',NULL,NULL,'Dung dịch uống (ống)',0,0,NULL,NULL,'Thuốc kê đơn — không bán trực tuyến theo chính sách V5.0',NULL,NULL),(27,3,'Calcolife 65mg/ml; 10ml','Calci lactat pentahydrat','Calcolife','65mg/ml; 10ml','Hộp','Hộp 20 ống uống 10ml',20,NULL,'Công dụng chính: Sản phẩm không kê đơn (OTC) dạng ống uống chứa Calci lactat pentahydrat giúp bổ sung canxi dễ hấp thu, hỗ trợ phát triển hệ xương răng và phòng ngừa thiếu hụt canxi.\nCách dùng tham khảo: Bẻ ống uống trực tiếp vào buổi sáng hoặc trưa theo hướng dẫn trên bao bì; lắc nhẹ trước khi dùng.\nLưu ý & Chống chỉ định: Không dùng cho người tăng canxi huyết, tăng canxi niệu hoặc sỏi thận canxi; uống đủ nước trong ngày.\nBảo quản: Nơi khô ráo dưới 30°C, tránh ánh nắng trực tiếp và không làm đông đá.',120000.00,'/files/medicines/calcolife-65mg-ml.jpg','calcolife 65mg/ml; 10ml',1,'2026-12-17 12:04:04','2026-12-17 12:04:04','OTC','Danh mục thuốc không kê đơn (bổ sung demo)',NULL,NULL,'Dung dịch uống (ống)',1,0,NULL,NULL,NULL,NULL,NULL),(28,1,'Neosamin forte 500mg; 20mg','Glucosamin hydroclorid + Natri chondroitin sulfat','Neosamin forte','500mg; 20mg','Hộp','Hộp 3 vỉ x 10 viên',30,3,'Công dụng chính: Sản phẩm không kê đơn (OTC) kết hợp Glucosamin hydroclorid 500mg và Natri chondroitin sulfat 20mg hỗ trợ tái tạo mô sụn khớp, tăng tiết dịch khớp và giảm đau nhức do thoái hóa khớp.\nCách dùng tham khảo: Uống 1 viên/lần, ngày 2 lần sau bữa ăn cùng nước lọc; duy trì đều đặn theo liệu trình.\nLưu ý & Chống chỉ định: Thận trọng ở người dị ứng hải sản (tôm, cua) hoặc đang dùng thuốc chống đông máu; không dùng cho phụ nữ có thai.\nBảo quản: Để trong vỉ kín nơi khô thoáng dưới 30°C, tránh ẩm.',185000.00,'/files/medicines/neosamin-forte.jpg','neosamin forte 500mg; 20mg',1,'2026-12-17 12:04:04','2026-12-17 12:04:04','OTC','Danh mục thuốc không kê đơn (bổ sung demo)',NULL,NULL,'Viên nén',1,0,NULL,NULL,NULL,NULL,NULL),(29,1,'Eu-dexfen 25mg Oral Solution','Dexketoprofen','Eu-dexfen','25mg','Hộp','Hộp 10 gói',10,NULL,'Công dụng chính: Thuốc kê đơn (Rx) nhóm kháng viêm không steroid (NSAID) chứa Dexketoprofen 25mg dạng gói dung dịch uống giúp giảm nhanh đau cấp tính mức độ nhẹ đến trung bình (đau cơ xương khớp, đau răng, đau bụng kinh).\nCách dùng tham khảo: Thuốc kê đơn — uống trực tiếp từng gói theo đúng liều bác sĩ chỉ định; ưu tiên uống cùng hoặc ngay sau bữa ăn để giảm kích ứng dạ dày.\nLưu ý & Chống chỉ định: Không dùng cho người tiền sử loét dạ dày tá tràng tiến triển, hen suyễn nhạy cảm NSAID, suy thận nặng hoặc phụ nữ mang thai 3 tháng cuối.\nBảo quản: Bảo quản gói nguyên vẹn ở nhiệt độ dưới 30°C, tránh ánh sáng.',110000.00,'/files/medicines/eu-dexfen-25mg.jpg','eu-dexfen 25mg oral solution',1,'2026-12-17 12:04:04','2026-12-17 12:04:04','RX','Danh mục thuốc kê đơn bệnh viện (bổ sung demo)',NULL,NULL,'Dung dịch uống (gói)',0,0,NULL,NULL,'Thuốc kê đơn — không bán trực tuyến theo chính sách V5.0',NULL,NULL),(30,8,'VertiCare 500mg','Acetylleucine','VertiCare','500mg','Hộp','Hộp 3 vỉ x 10 viên',30,3,'Công dụng chính: Thuốc kê đơn (Rx) chứa hoạt chất Acetylleucine 500mg dùng điều trị triệu chứng chóng mặt, hoa mắt và rối loạn chức năng tiền đình theo chỉ định bác sĩ.\nCách dùng tham khảo: Thuốc kê đơn — uống nguyên viên với nước vào bữa ăn theo đúng liều lượng và thời gian bác sĩ kê toa.\nLưu ý & Chống chỉ định: Không tự ý tăng giảm liều; thận trọng khi lái xe hoặc vận hành máy móc nếu vẫn còn cảm giác choáng váng, không dùng cho người mẫn cảm với thành phần thuốc.\nBảo quản: Nơi khô ráo, nhiệt độ dưới 30°C, tránh ẩm và ánh nắng trực tiếp.',95000.00,'/files/medicines/verticare-500mg.png','verticare 500mg',1,'2026-12-17 12:04:04','2026-12-17 12:04:04','RX','Danh mục thuốc kê đơn bệnh viện (bổ sung demo)',NULL,NULL,'Viên nén',0,0,NULL,NULL,'Thuốc kê đơn — không bán trực tuyến theo chính sách V5.0',NULL,NULL);
/*!40000 ALTER TABLE `medicines` ENABLE KEYS */;
UNLOCK TABLES;
/*!50003 SET @saved_cs_client      = @@character_set_client */ ;
/*!50003 SET @saved_cs_results     = @@character_set_results */ ;
/*!50003 SET @saved_col_connection = @@collation_connection */ ;
/*!50003 SET character_set_client  = utf8mb4 */ ;
/*!50003 SET character_set_results = utf8mb4 */ ;
/*!50003 SET collation_connection  = utf8mb4_0900_ai_ci */ ;
/*!50003 SET @saved_sql_mode       = @@sql_mode */ ;
/*!50003 SET sql_mode              = 'ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION' */ ;
DELIMITER ;;
/*!50003 CREATE*/ /*!50017 DEFINER=`root`@`localhost`*/ /*!50003 TRIGGER `normalize_medicine_search_key` BEFORE INSERT ON `medicines` FOR EACH ROW BEGIN
  SET NEW.search_key = LOWER(TRIM(NEW.name));
END */;;
DELIMITER ;
/*!50003 SET sql_mode              = @saved_sql_mode */ ;
/*!50003 SET character_set_client  = @saved_cs_client */ ;
/*!50003 SET character_set_results = @saved_cs_results */ ;
/*!50003 SET collation_connection  = @saved_col_connection */ ;
/*!50003 SET @saved_cs_client      = @@character_set_client */ ;
/*!50003 SET @saved_cs_results     = @@character_set_results */ ;
/*!50003 SET @saved_col_connection = @@collation_connection */ ;
/*!50003 SET character_set_client  = utf8mb4 */ ;
/*!50003 SET character_set_results = utf8mb4 */ ;
/*!50003 SET collation_connection  = utf8mb4_0900_ai_ci */ ;
/*!50003 SET @saved_sql_mode       = @@sql_mode */ ;
/*!50003 SET sql_mode              = 'ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION' */ ;
DELIMITER ;;
/*!50003 CREATE*/ /*!50017 DEFINER=`root`@`localhost`*/ /*!50003 TRIGGER `normalize_medicine_search_key_update` BEFORE UPDATE ON `medicines` FOR EACH ROW BEGIN
  IF NOT (NEW.name <=> OLD.name) THEN
    SET NEW.search_key = LOWER(TRIM(NEW.name));
  END IF;
END */;;
DELIMITER ;
/*!50003 SET sql_mode              = @saved_sql_mode */ ;
/*!50003 SET character_set_client  = @saved_cs_client */ ;
/*!50003 SET character_set_results = @saved_cs_results */ ;
/*!50003 SET collation_connection  = @saved_col_connection */ ;

--
-- Table structure for table `order_items`
--

DROP TABLE IF EXISTS `order_items`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `order_items` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `order_id` int unsigned NOT NULL,
  `medicine_id` int unsigned DEFAULT NULL,
  `medicine_name` varchar(200) COLLATE utf8mb4_unicode_ci NOT NULL,
  `quantity` int NOT NULL DEFAULT '1',
  `unit_price` decimal(15,2) NOT NULL DEFAULT '0.00',
  `total_price` decimal(15,2) NOT NULL DEFAULT '0.00',
  `unit_snapshot` varchar(30) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `classification_snapshot` enum('UNKNOWN','OTC','RX') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'UNKNOWN',
  PRIMARY KEY (`id`),
  KEY `idx_order_items_order` (`order_id`),
  KEY `idx_order_items_medicine` (`medicine_id`),
  KEY `idx_order_items_medicine_order` (`medicine_id`,`order_id`),
  CONSTRAINT `fk_order_items_medicine` FOREIGN KEY (`medicine_id`) REFERENCES `medicines` (`id`) ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT `fk_order_items_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=57 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `order_items`
--

LOCK TABLES `order_items` WRITE;
/*!40000 ALTER TABLE `order_items` DISABLE KEYS */;
INSERT INTO `order_items` VALUES (32,21,19,'Amlodipine 5mg',2,56000.00,112000.00,'Hộp','UNKNOWN'),(33,22,19,'Amlodipine 5mg',2,56000.00,112000.00,'Hộp','UNKNOWN'),(34,22,23,'Omeprazole 20mg',2,45000.00,90000.00,'Hộp','UNKNOWN'),(35,22,17,'Loratadine 10mg',2,33000.00,66000.00,'Hộp','UNKNOWN'),(39,26,19,'Amlodipine 5mg',1,56000.00,56000.00,'Hộp','UNKNOWN'),(40,27,4,'Amoxicillin ABC 500mg',2,62000.00,124000.00,'Hộp','UNKNOWN'),(41,28,6,'Augmentin 625mg',1,145000.00,145000.00,'Hộp','UNKNOWN'),(42,29,7,'Azithromycin 500mg',2,98000.00,196000.00,'Hộp','UNKNOWN'),(48,33,24,'Salbutamol inhaler',1,89000.00,89000.00,'Bình xịt','UNKNOWN'),(49,33,20,'Losartan 50mg',1,72000.00,72000.00,'Hộp','UNKNOWN'),(50,33,21,'Nước mắt nhân tạo',1,45000.00,45000.00,'Chai 10ml','UNKNOWN'),(51,33,6,'Augmentin 625mg',1,145000.00,145000.00,'Hộp','UNKNOWN'),(52,34,1,'Paracetamol Stella 500mg',1,40000.00,40000.00,'Hộp','UNKNOWN'),(53,34,2,'Panadol Extra 500mg',2,35000.00,70000.00,'Hộp','UNKNOWN'),(54,34,6,'Augmentin 625mg',2,145000.00,290000.00,'Hộp','UNKNOWN'),(55,34,18,'Cetirizine 10mg',1,27000.00,27000.00,'Hộp','UNKNOWN'),(56,35,11,'Canxi + Vitamin D',1,79000.00,79000.00,'Hộp','UNKNOWN');
/*!40000 ALTER TABLE `order_items` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `orders`
--

DROP TABLE IF EXISTS `orders`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `orders` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `user_id` int unsigned NOT NULL,
  `prescription_id` int unsigned DEFAULT NULL,
  `status` enum('DRAFT','PENDING_PAYMENT','PENDING_CONFIRMATION','PREPARING','SHIPPING','DELIVERED','CANCELLED') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'DRAFT',
  `total_amount` decimal(15,2) NOT NULL DEFAULT '0.00',
  `recipient_name` varchar(120) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `recipient_phone` varchar(32) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `shipping_address` text COLLATE utf8mb4_unicode_ci,
  `issue_status` enum('NONE','OPEN','RESOLVED') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'NONE',
  `issue_report_text` text COLLATE utf8mb4_unicode_ci,
  `issue_reported_at` datetime DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_orders_prescription` (`prescription_id`),
  KEY `idx_orders_user` (`user_id`),
  KEY `idx_orders_status` (`status`),
  KEY `idx_orders_prescription` (`prescription_id`),
  KEY `idx_orders_user_status_created` (`user_id`,`status`,`created_at`),
  KEY `idx_orders_issue_status` (`issue_status`),
  CONSTRAINT `fk_orders_prescription` FOREIGN KEY (`prescription_id`) REFERENCES `prescriptions` (`id`) ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT `fk_orders_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=36 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `orders`
--

LOCK TABLES `orders` WRITE;
/*!40000 ALTER TABLE `orders` DISABLE KEYS */;
INSERT INTO `orders` VALUES (21,3,NULL,'DELIVERED',112000.00,'Nguyễn Văn A','0900000003','789 Hai Bà Trưng, Quận 3, TP.HCM','NONE',NULL,NULL,'2026-12-12 12:56:54','2026-12-16 20:47:00'),(22,3,21,'DELIVERED',268000.00,'Nguyễn Văn A','0900000003','789 Hai Bà Trưng, Quận 3, TP.HCM','NONE',NULL,NULL,'2026-12-14 07:51:45','2026-12-16 20:47:00'),(26,3,NULL,'DELIVERED',56000.00,'Nguyễn Văn A','0900000003','789 Hai Bà Trưng, Quận 3, TP.HCM','NONE',NULL,NULL,'2026-12-16 20:32:00','2026-12-16 22:18:02'),(27,3,NULL,'DELIVERED',124000.00,'Nguyễn Văn A','0900000003','789 Hai Bà Trưng, Quận 3, TP.HCM','NONE',NULL,NULL,'2026-12-16 20:32:45','2026-12-16 20:47:00'),(28,3,NULL,'DELIVERED',145000.00,'Nguyễn Văn A','0900000003','789 Hai Bà Trưng, Quận 3, TP.HCM','NONE',NULL,NULL,'2026-12-16 20:35:04','2026-12-16 22:18:02'),(29,3,NULL,'DELIVERED',196000.00,'Nguyễn Văn A','0900000003','789 Hai Bà Trưng, Quận 3, TP.HCM','NONE',NULL,NULL,'2026-12-16 20:35:37','2026-12-16 22:17:59'),(33,3,25,'DRAFT',351000.00,'Nguyễn Văn A','09000000000','789 Hai Bà Trưng, Quận 3, TP.HCM','NONE',NULL,NULL,'2026-12-16 22:13:33','2026-12-16 22:13:33'),(34,3,27,'DELIVERED',427000.00,'Nguyễn Văn A','09000000000','789 Hai Bà Trưng, Quận 3, TP.HCM','NONE',NULL,NULL,'2026-12-16 22:15:41','2026-12-16 22:18:00'),(35,3,NULL,'DELIVERED',79000.00,'Nguyễn Văn A','09000000011','789 Hai Bà Trưng, Quận 3, TP.HCM','RESOLVED','tôi vẫn chưa nhận được hàng .','2026-12-16 22:18:27','2026-12-16 22:16:44','2026-12-16 22:18:46');
/*!40000 ALTER TABLE `orders` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `payments`
--

DROP TABLE IF EXISTS `payments`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `payments` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `order_id` int unsigned NOT NULL,
  `method` varchar(32) COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'MOCK',
  `amount` decimal(15,2) NOT NULL DEFAULT '0.00',
  `status` enum('PENDING','SUCCESS','FAILED') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'PENDING',
  `transaction_code` varchar(64) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_payments_order` (`order_id`),
  KEY `idx_payments_tx_code` (`transaction_code`),
  CONSTRAINT `fk_payments_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=30 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `payments`
--

LOCK TABLES `payments` WRITE;
/*!40000 ALTER TABLE `payments` DISABLE KEYS */;
INSERT INTO `payments` VALUES (17,21,'MOCK',112000.00,'SUCCESS','MOCK17970550231716430','2026-12-12 12:57:03','2026-12-12 12:57:03'),(18,22,'MOCK',268000.00,'SUCCESS','MOCK17972095112912552','2026-12-14 07:51:51','2026-12-14 07:51:51'),(22,26,'QR',56000.00,'SUCCESS','QR26_17974279201253329','2026-12-16 20:32:00','2026-12-16 20:32:26'),(23,27,'QR',124000.00,'SUCCESS','QR27_17974279652261663','2026-12-16 20:32:45','2026-12-16 20:32:57'),(24,28,'COD',145000.00,'SUCCESS','COD28_17974281044822322','2026-12-16 20:35:04','2026-12-16 22:18:02'),(25,29,'COD',196000.00,'SUCCESS','COD29_17974281374849558','2026-12-16 20:35:37','2026-12-16 22:17:59'),(28,34,'QR',427000.00,'SUCCESS','QR34_17974341416105421','2026-12-16 22:15:41','2026-12-16 22:16:18'),(29,35,'QR',79000.00,'SUCCESS','QR35_17974342043765604','2026-12-16 22:16:44','2026-12-16 22:16:46');
/*!40000 ALTER TABLE `payments` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `prescription_items`
--

DROP TABLE IF EXISTS `prescription_items`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `prescription_items` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `prescription_id` int unsigned NOT NULL,
  `detected_name` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `detected_quantity` int DEFAULT NULL,
  `medicine_id` int unsigned DEFAULT NULL,
  `match_score` decimal(5,4) DEFAULT NULL,
  `confirmed_quantity` int DEFAULT NULL,
  `status` enum('MATCHED','PARTIAL_MATCH','NOT_FOUND','CONFIRMED','REJECTED') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'NOT_FOUND',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `detected_strength` varchar(80) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `detected_unit` varchar(30) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `detected_form` varchar(80) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `raw_text` text COLLATE utf8mb4_unicode_ci,
  `bbox_json` json DEFAULT NULL,
  `warnings_json` json DEFAULT NULL,
  `match_status` enum('MATCHED','PARTIAL_MATCH','NOT_FOUND') COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_rx_items_prescription` (`prescription_id`),
  KEY `idx_rx_items_medicine` (`medicine_id`),
  CONSTRAINT `fk_rx_items_medicine` FOREIGN KEY (`medicine_id`) REFERENCES `medicines` (`id`) ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT `fk_rx_items_prescription` FOREIGN KEY (`prescription_id`) REFERENCES `prescriptions` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=134 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `prescription_items`
--

LOCK TABLES `prescription_items` WRITE;
/*!40000 ALTER TABLE `prescription_items` DISABLE KEYS */;
INSERT INTO `prescription_items` VALUES (10,4,'so rượng Ceffxim 200ma viên',47,NULL,NULL,NULL,'NOT_FOUND','2026-12-12 09:38:48','2026-12-12 09:38:48',NULL,'Viên',NULL,'1 | so rượng\nCeffxim 200ma viên | Viên | 47 Viên\nPROPOLITIONALISTS','[72, 252, 891, 326]','[]','NOT_FOUND'),(11,4,'Losartan some wcó định giờ',37,NULL,NULL,NULL,'NOT_FOUND','2026-12-12 09:38:48','2026-12-12 09:38:48',NULL,'Viên',NULL,'2\nLosartan some wcó định giờ | Viên | vien | 37\n030100000000039','[66, 315, 840, 390]','[]','NOT_FOUND'),(12,4,'Salbutamol inhaler Binn',1,NULL,NULL,NULL,'NOT_FOUND','2026-12-12 09:38:48','2026-12-12 09:38:48',NULL,'Bình',NULL,'3 | Salbutamol inhaler\nXịt 1-2 nhát khi khó thở, cách tối thiểu 4 giờ | Binn | 1 Bình\nAnticologists','[67, 380, 879, 454]','[]','NOT_FOUND'),(13,4,'Augmentin 625mg',1,NULL,NULL,NULL,'NOT_FOUND','2026-12-12 09:38:48','2026-12-12 09:38:48','625mg','Viên',NULL,'4\nAugmentin 625mg 1 viên | Họp | 3','[64, 444, 824, 517]','[]','NOT_FOUND'),(14,4,'Cetirizine 10mg',3,18,0.8255,NULL,'PARTIAL_MATCH','2026-12-12 09:38:48','2026-12-12 09:38:48','10mg','Hộp',NULL,'5 | Cetirizine 10mg\nHọp | 3 Hộp','[63, 508, 867, 582]','[]','PARTIAL_MATCH'),(15,5,'so rượng Ceffxim 200ma viên',47,NULL,NULL,NULL,'NOT_FOUND','2026-12-12 09:39:37','2026-12-12 09:39:37',NULL,'Viên',NULL,'1 | so rượng\nCeffxim 200ma viên | Viên | 47 Viên\nPROPOLITIONALISTS','[72, 252, 891, 326]','[]','NOT_FOUND'),(16,5,'Losartan some wcó định giờ',37,NULL,NULL,NULL,'NOT_FOUND','2026-12-12 09:39:37','2026-12-12 09:39:37',NULL,'Viên',NULL,'2\nLosartan some wcó định giờ | Viên | vien | 37\n030100000000039','[66, 315, 840, 390]','[]','NOT_FOUND'),(17,5,'Salbutamol inhaler Binn',1,NULL,NULL,NULL,'NOT_FOUND','2026-12-12 09:39:37','2026-12-12 09:39:37',NULL,'Bình',NULL,'3 | Salbutamol inhaler\nXịt 1-2 nhát khi khó thở, cách tối thiểu 4 giờ | Binn | 1 Bình\nAnticologists','[67, 380, 879, 454]','[]','NOT_FOUND'),(18,5,'Augmentin 625mg',1,NULL,NULL,NULL,'NOT_FOUND','2026-12-12 09:39:37','2026-12-12 09:39:37','625mg','Viên',NULL,'4\nAugmentin 625mg 1 viên | Họp | 3','[64, 444, 824, 517]','[]','NOT_FOUND'),(19,5,'Cetirizine 10mg',3,18,0.8255,NULL,'PARTIAL_MATCH','2026-12-12 09:39:37','2026-12-12 09:39:37','10mg','Hộp',NULL,'5 | Cetirizine 10mg\nHọp | 3 Hộp','[63, 508, 867, 582]','[]','PARTIAL_MATCH'),(60,15,'Cetirizine 10mg',3,18,1.0000,3,'CONFIRMED','2026-12-13 17:40:46','2026-12-13 17:41:23','10mg','Hộp',NULL,'1 | Cetirizine 10mg | Hộp | 3\nCách dùng: Uống 1 viên/ngày vào buổi tối','[57, 262, 861, 314]','[]','MATCHED'),(61,15,'Vitamin C Stella 500mg',1,8,1.0000,1,'CONFIRMED','2026-12-13 17:40:46','2026-12-13 17:41:23','500mg','Hộp',NULL,'2 | Vitamin C Stella 500mg | Hộp | 1\nCách dùng: Uống 1 viên sau ăn sáng','[57, 335, 860, 389]','[]','MATCHED'),(62,15,'Losartan 50mg',1,20,1.0000,1,'CONFIRMED','2026-12-13 17:40:46','2026-12-13 17:41:23','50mg','Hộp',NULL,'3 | Losartan 50mg | Hộp | 1\nCách dùng: Theo chỉ định điều trị tăng huyết','[57, 410, 860, 464]','[]','MATCHED'),(63,16,'Cetirizine 10mg',3,18,1.0000,NULL,'MATCHED','2026-12-13 17:41:55','2026-12-13 17:41:55','10mg','Hộp',NULL,'1 | Cetirizine 10mg | Hộp | 3 | Tối 1 viên','[48, 242, 688, 271]','[]','MATCHED'),(64,16,'Canxi % Vitamin D',45,NULL,NULL,NULL,'NOT_FOUND','2026-12-13 17:41:55','2026-12-13 17:41:55',NULL,'Viên',NULL,'2 | Canxi % Vitamin D | Viên | 45 | Uống 1v buổi sáng với nh','[44, 286, 803, 315]','[]','NOT_FOUND'),(65,16,'Losartan 50mg',6,NULL,NULL,NULL,'NOT_FOUND','2026-12-13 17:41:55','2026-12-13 17:41:55','50mg','Vỉ',NULL,'3 | Losartan 50mg | Vi | 6 | Sáng 1v cố định giờ','[45, 330, 764, 359]','[]','NOT_FOUND'),(66,16,'Augmentin 625mg',3,NULL,NULL,NULL,'NOT_FOUND','2026-12-13 17:41:55','2026-12-13 17:41:55','625mg','Vỉ',NULL,'4 | Augmentin 625mg | Vỉ | 3 | Sáng 1v tối lv ngay đầu bữa ăn','[44, 374, 858, 402]','[]','NOT_FOUND'),(67,16,'Nước mắt nhân tạo',3,NULL,NULL,NULL,'NOT_FOUND','2026-12-13 17:41:55','2026-12-13 17:41:55',NULL,'Chai',NULL,'5 | Nước mắt nhân tạo | Chai | 3 | Nhỏ mỗi bên mắt 1-2 giọt, ngày 3-4 lần','[43, 418, 919, 447]','[]','NOT_FOUND'),(68,17,'Paracetamol Stella 500mg',1,1,1.0000,NULL,'MATCHED','2026-12-14 07:45:29','2026-12-14 07:45:29','500mg','Hộp',NULL,'1. Paracetamol Stella 500mg | SL: 1 Hộp\nCách dùng: Ngày uống 2 lần, mỗi lần 1 viên sau ăn','[47, 223, 914, 271]','[]','MATCHED'),(69,17,'Panadol Extra 500mg',2,2,1.0000,NULL,'MATCHED','2026-12-14 07:45:29','2026-12-14 07:45:29','500mg','Hộp',NULL,'2. Panadol Extra 500mg | 2 Hộp\nCách dùng: Uống 1 viên/lần khi đau đầu hoặc sốt','[45, 288, 915, 337]','[]','MATCHED'),(70,17,'Augmentin 625mg',2,6,1.0000,NULL,'MATCHED','2026-12-14 07:45:29','2026-12-14 07:45:29','625mg','Hộp',NULL,'3. Augmentin 625mg | SL: 2 Hộp\nCách dùng: Ngày uống 2 lần, mỗi lần 1 viên sau ăn','[48, 355, 915, 402]','[]','MATCHED'),(71,17,'Cetirizine 10mg',NULL,18,1.0000,NULL,'MATCHED','2026-12-14 07:45:29','2026-12-14 07:45:29','10mg',NULL,NULL,'4. Cetirizine 10mg\nCách dùng: Uống 1 viên vào buổi tối khi dị ứng','[49, 422, 423, 469]','[\"QUANTITY_UNCERTAIN\"]','MATCHED'),(72,18,'Cetirizine 10mg',3,18,1.0000,3,'CONFIRMED','2026-12-14 07:46:48','2026-12-14 07:47:01','10mg','Hộp',NULL,'1 | Cetirizine 10mg | Hộp | 3\nCách dùng: Uống 1 viên/ngày vào buổi tối','[57, 262, 861, 314]','[]','MATCHED'),(73,18,'Vitamin C Stella 500mg',1,8,1.0000,1,'CONFIRMED','2026-12-14 07:46:48','2026-12-14 07:47:01','500mg','Hộp',NULL,'2 | Vitamin C Stella 500mg | Hộp | 1\nCách dùng: Uống 1 viên sau ăn sáng','[57, 335, 860, 389]','[]','MATCHED'),(74,18,'Losartan 50mg',1,20,1.0000,1,'CONFIRMED','2026-12-14 07:46:48','2026-12-14 07:47:01','50mg','Hộp',NULL,'3 | Losartan 50mg | Hộp | 1\nCách dùng: Theo chỉ định điều trị tăng huyết','[57, 410, 860, 464]','[]','MATCHED'),(75,19,'Salbutamol inhaler',1,NULL,NULL,NULL,'NOT_FOUND','2026-12-14 07:47:42','2026-12-14 07:47:42',NULL,'Bình',NULL,'1 | Salbutamol inhaler | Bình | 1\nHD sử dụng: Xịt 1 nhát khi lên con hen','[56, 254, 811, 300]','[]','NOT_FOUND'),(76,19,'Losartan 50mg',1,20,1.0000,NULL,'MATCHED','2026-12-14 07:47:42','2026-12-14 07:47:42','50mg','Hộp',NULL,'2 | Losartan 50mg | Hộp | 1\nUống 1v buổi sáng hằng ngày','[55, 317, 813, 364]','[]','MATCHED'),(77,19,'Hapacol 650mg',2,NULL,NULL,NULL,'NOT_FOUND','2026-12-14 07:47:42','2026-12-14 07:47:42','650mg','Vỉ',NULL,'3 | Hapacol 650mg | Vi | 2\nHD sử dụng: ngày uống 2-3 lần mỗi lần 1v','[56, 381, 815, 429]','[]','NOT_FOUND'),(78,19,'Nước mắt nhân tạo',1,NULL,NULL,NULL,'NOT_FOUND','2026-12-14 07:47:42','2026-12-14 07:47:42',NULL,'Chai',NULL,'5 | Nước mắt nhân tạo | Chai | 1\nNhỏ mắt 3 lần/ngày','[54, 509, 813, 556]','[]','NOT_FOUND'),(79,19,'Augmentin 625mg',35,NULL,NULL,NULL,'NOT_FOUND','2026-12-14 07:47:42','2026-12-14 07:47:42','625mg','Viên',NULL,'6 | Augmentin 625mg | Viên | 35 Viên\nSáng 1v tối 1v ngay đầu bữa ăn','[53, 574, 871, 621]','[]','NOT_FOUND'),(80,20,'convong',30,NULL,NULL,NULL,'NOT_FOUND','2026-12-14 07:50:03','2026-12-14 07:50:03',NULL,'Ống',NULL,'convong\n2000000000000000000 | x 30 ống','[45, 469, 706, 548]','[]','NOT_FOUND'),(81,20,'Dexketoprofen Eu-dexfen 35mmonous',NULL,NULL,NULL,NULL,'NOT_FOUND','2026-12-14 07:50:03','2026-12-14 07:50:03',NULL,NULL,NULL,'4/ Dexketoprofen Eu-dexfen 35mmonous','[42, 519, 697, 605]','[\"QUANTITY_UNCERTAIN\"]','NOT_FOUND'),(82,20,'Dexketoprofen Eu-dexfen 25mg Oral Solution 25mg',10,NULL,NULL,NULL,'NOT_FOUND','2026-12-14 07:50:03','2026-12-14 07:50:03','25mg','Gói',NULL,'4/Dexketoprofen Eu-dexfen 25mg Oral Solution 25mg | x 10 gói','[53, 584, 686, 651]','[]','NOT_FOUND'),(83,20,'Yinyocein Letrofam 10 mắng ? chiếu) sau án',20,NULL,NULL,NULL,'NOT_FOUND','2026-12-14 07:50:03','2026-12-14 07:50:03',NULL,'viên',NULL,'5// Yinyocein Letrofam 10 mắng ? chiếu) sau án | x 20 viên','[51, 638, 690, 702]','[]','NOT_FOUND'),(84,20,'G\' Asytvilleucine Tanganil 500mg 500mly sau Ấn',20,NULL,NULL,NULL,'NOT_FOUND','2026-12-14 07:50:03','2026-12-14 07:50:03','500mg','viên',NULL,'G\' Asytvilleucine Tanganil 500mg 500mly sau Ấn | x 20 viên','[51, 691, 686, 751]','[]','NOT_FOUND'),(85,21,'Paracetamol Stella 500mg',53,NULL,NULL,NULL,'REJECTED','2026-12-14 07:51:11','2026-12-14 07:51:39','500mg','Viên',NULL,'1/Paracetamol Stella 500mg | x 53 viên\nNgày uống 2 lần, mỗi lần 1 viên sau ăn','[45, 303, 934, 353]','[]','NOT_FOUND'),(86,21,'Amlodipine 5mg',2,19,1.0000,2,'CONFIRMED','2026-12-14 07:51:11','2026-12-14 07:51:39','5mg','Hộp',NULL,'2/Amlodipine 5mg | x 02 hộp\nUống 1 viên vào buổi sáng theo chỉ định','[42, 363, 930, 413]','[]','MATCHED'),(87,21,'Omeprazole 20mg',2,23,1.0000,2,'CONFIRMED','2026-12-14 07:51:11','2026-12-14 07:51:39','20mg','Hộp',NULL,'3/Omeprazole 20mg | x 02 hộp\nUống 1 viên trước ăn sáng 30 phút','[43, 422, 932, 470]','[]','MATCHED'),(88,21,'A Augmentin 625m3 làn, mỗi lần 1 viên sau ăn',1,NULL,NULL,NULL,'REJECTED','2026-12-14 07:51:11','2026-12-14 07:51:39',NULL,'viên',NULL,'A Augmentin 625m3 làn, mỗi lần 1 viên sau ăn | x 1 hộp','[36, 481, 924, 534]','[]','NOT_FOUND'),(89,21,'Loratadine 10mg',2,17,1.0000,2,'CONFIRMED','2026-12-14 07:51:11','2026-12-14 07:51:39','10mg','Hộp',NULL,'5/Loratadine 10mg | x 02 hộp\nUống 1 viên/ngày vào buổi tối','[42, 546, 929, 596]','[]','MATCHED'),(90,22,'Salbutamol inhaler',1,NULL,NULL,NULL,'NOT_FOUND','2026-12-16 21:40:34','2026-12-16 21:40:34',NULL,'Bình',NULL,'1 | Salbutamol inhaler | Bình | 1\nHD sử dụng: Xịt 1 nhát khi lên con hen','[56, 254, 811, 300]','[]','NOT_FOUND'),(91,22,'Losartan 50mg',1,20,1.0000,NULL,'MATCHED','2026-12-16 21:40:34','2026-12-16 21:40:34','50mg','Hộp',NULL,'2 | Losartan 50mg | Hộp | 1\nUống 1v buổi sáng hằng ngày','[55, 317, 813, 364]','[]','MATCHED'),(92,22,'Hapacol 650mg',2,NULL,NULL,NULL,'NOT_FOUND','2026-12-16 21:40:34','2026-12-16 21:40:34','650mg','Vỉ',NULL,'3 | Hapacol 650mg | Vi | 2\nHD sử dụng: ngày uống 2-3 lần mỗi lần 1v','[56, 381, 815, 429]','[]','NOT_FOUND'),(93,22,'Nước mắt nhân tạo',1,NULL,NULL,NULL,'NOT_FOUND','2026-12-16 21:40:34','2026-12-16 21:40:34',NULL,'Chai',NULL,'5 | Nước mắt nhân tạo | Chai | 1\nNhỏ mắt 3 lần/ngày','[54, 509, 813, 556]','[]','NOT_FOUND'),(94,22,'Augmentin 625mg',35,NULL,NULL,NULL,'NOT_FOUND','2026-12-16 21:40:34','2026-12-16 21:40:34','625mg','Viên',NULL,'6 | Augmentin 625mg | Viên | 35 Viên\nSáng 1v tối 1v ngay đầu bữa ăn','[53, 574, 871, 621]','[]','NOT_FOUND'),(95,23,'Cetirizine 10mg',3,18,1.0000,NULL,'MATCHED','2026-12-16 21:43:13','2026-12-16 21:43:13','10mg','Hộp',NULL,'1 | Cetirizine 10mg | Hộp | 3 | Tối 1 viên','[48, 242, 688, 271]','[]','MATCHED'),(96,23,'Canxi % Vitamin D',45,NULL,NULL,NULL,'NOT_FOUND','2026-12-16 21:43:13','2026-12-16 21:43:13',NULL,'Viên',NULL,'2 | Canxi % Vitamin D | Viên | 45 | Uống 1v buổi sáng với nh','[44, 286, 803, 315]','[]','NOT_FOUND'),(97,23,'Losartan 50mg',6,NULL,NULL,NULL,'NOT_FOUND','2026-12-16 21:43:13','2026-12-16 21:43:13','50mg','Vỉ',NULL,'3 | Losartan 50mg | Vi | 6 | Sáng 1v cố định giờ','[45, 330, 764, 359]','[]','NOT_FOUND'),(98,23,'Augmentin 625mg',3,NULL,NULL,NULL,'NOT_FOUND','2026-12-16 21:43:13','2026-12-16 21:43:13','625mg','Vỉ',NULL,'4 | Augmentin 625mg | Vỉ | 3 | Sáng 1v tối lv ngay đầu bữa ăn','[44, 374, 858, 402]','[]','NOT_FOUND'),(99,23,'Nước mắt nhân tạo',3,NULL,NULL,NULL,'NOT_FOUND','2026-12-16 21:43:13','2026-12-16 21:43:13',NULL,'Chai',NULL,'5 | Nước mắt nhân tạo | Chai | 3 | Nhỏ mỗi bên mắt 1-2 giọt, ngày 3-4 lần','[43, 418, 919, 447]','[]','NOT_FOUND'),(100,24,'Cetirizine 10mg',3,18,1.0000,NULL,'MATCHED','2026-12-16 21:47:45','2026-12-16 21:47:45','10mg','Hộp',NULL,'1 | Cetirizine 10mg | Hộp | 3 | Tối 1 viên','[48, 242, 688, 271]','[]','MATCHED'),(101,24,'Canxi % Vitamin D',45,NULL,NULL,NULL,'NOT_FOUND','2026-12-16 21:47:45','2026-12-16 21:47:45',NULL,'Viên',NULL,'2 | Canxi % Vitamin D | Viên | 45 | Uống 1v buổi sáng với nh','[44, 286, 803, 315]','[]','NOT_FOUND'),(102,24,'Losartan 50mg',6,NULL,NULL,NULL,'NOT_FOUND','2026-12-16 21:47:45','2026-12-16 21:47:45','50mg','Vỉ',NULL,'3 | Losartan 50mg | Vi | 6 | Sáng 1v cố định giờ','[45, 330, 764, 359]','[]','NOT_FOUND'),(103,24,'Augmentin 625mg',3,NULL,NULL,NULL,'NOT_FOUND','2026-12-16 21:47:45','2026-12-16 21:47:45','625mg','Vỉ',NULL,'4 | Augmentin 625mg | Vỉ | 3 | Sáng 1v tối lv ngay đầu bữa ăn','[44, 374, 858, 402]','[]','NOT_FOUND'),(104,24,'Nước mắt nhân tạo',3,NULL,NULL,NULL,'NOT_FOUND','2026-12-16 21:47:45','2026-12-16 21:47:45',NULL,'Chai',NULL,'5 | Nước mắt nhân tạo | Chai | 3 | Nhỏ mỗi bên mắt 1-2 giọt, ngày 3-4 lần','[43, 418, 919, 447]','[]','NOT_FOUND'),(105,25,'Salbutamol inhaler',1,24,1.0000,1,'CONFIRMED','2026-12-16 22:11:51','2026-12-16 22:13:31',NULL,'Bình',NULL,'1 | Salbutamol inhaler | Bình | 1\nHD sử dụng: Xịt 1 nhát khi lên con hen','[56, 254, 811, 300]','[]','MATCHED'),(106,25,'Losartan 50mg',1,20,1.0000,1,'CONFIRMED','2026-12-16 22:11:51','2026-12-16 22:13:31','50mg','Hộp',NULL,'2 | Losartan 50mg | Hộp | 1\nUống 1v buổi sáng hằng ngày','[55, 317, 813, 364]','[]','MATCHED'),(107,25,'Hapacol 650mg',2,NULL,NULL,NULL,'REJECTED','2026-12-16 22:11:51','2026-12-16 22:13:31','650mg','Vỉ',NULL,'3 | Hapacol 650mg | Vi | 2\nHD sử dụng: ngày uống 2-3 lần mỗi lần 1v','[56, 381, 815, 429]','[]','NOT_FOUND'),(108,25,'Nước mắt nhân tạo',1,21,1.0000,1,'CONFIRMED','2026-12-16 22:11:51','2026-12-16 22:13:31',NULL,'Chai',NULL,'5 | Nước mắt nhân tạo | Chai | 1\nNhỏ mắt 3 lần/ngày','[54, 509, 813, 556]','[]','MATCHED'),(109,25,'Augmentin 625mg',35,6,1.0000,1,'CONFIRMED','2026-12-16 22:11:51','2026-12-16 22:13:31','625mg','Viên',NULL,'6 | Augmentin 625mg | Viên | 35 Viên\nSáng 1v tối 1v ngay đầu bữa ăn','[53, 574, 871, 621]','[]','PARTIAL_MATCH'),(110,26,'Cetirizine 10mg',3,18,1.0000,NULL,'MATCHED','2026-12-16 22:14:18','2026-12-16 22:14:18','10mg','Hộp',NULL,'1 | Cetirizine 10mg | Hộp | 3 | Tối 1 viên','[48, 242, 688, 271]','[]','MATCHED'),(111,26,'Canxi % Vitamin D',45,NULL,1.0000,NULL,'PARTIAL_MATCH','2026-12-16 22:14:18','2026-12-16 22:14:18',NULL,'Viên',NULL,'2 | Canxi % Vitamin D | Viên | 45 | Uống 1v buổi sáng với nh','[44, 286, 803, 315]','[]','PARTIAL_MATCH'),(112,26,'Losartan 50mg',6,NULL,1.0000,NULL,'PARTIAL_MATCH','2026-12-16 22:14:18','2026-12-16 22:14:18','50mg','Vỉ',NULL,'3 | Losartan 50mg | Vi | 6 | Sáng 1v cố định giờ','[45, 330, 764, 359]','[]','PARTIAL_MATCH'),(113,26,'Augmentin 625mg',3,NULL,1.0000,NULL,'PARTIAL_MATCH','2026-12-16 22:14:18','2026-12-16 22:14:18','625mg','Vỉ',NULL,'4 | Augmentin 625mg | Vỉ | 3 | Sáng 1v tối lv ngay đầu bữa ăn','[44, 374, 858, 402]','[]','PARTIAL_MATCH'),(114,26,'Nước mắt nhân tạo',3,21,1.0000,NULL,'MATCHED','2026-12-16 22:14:18','2026-12-16 22:14:18',NULL,'Chai',NULL,'5 | Nước mắt nhân tạo | Chai | 3 | Nhỏ mỗi bên mắt 1-2 giọt, ngày 3-4 lần','[43, 418, 919, 447]','[]','MATCHED'),(115,27,'Paracetamol Stella 500mg',1,1,1.0000,1,'CONFIRMED','2026-12-16 22:15:06','2026-12-16 22:15:39','500mg','Hộp',NULL,'1. Paracetamol Stella 500mg | SL: 1 Hộp\nCách dùng: Ngày uống 2 lần, mỗi lần 1 viên sau ăn','[47, 223, 914, 271]','[]','MATCHED'),(116,27,'Panadol Extra 500mg',2,2,1.0000,2,'CONFIRMED','2026-12-16 22:15:06','2026-12-16 22:15:39','500mg','Hộp',NULL,'2. Panadol Extra 500mg | 2 Hộp\nCách dùng: Uống 1 viên/lần khi đau đầu hoặc sốt','[45, 288, 915, 337]','[]','MATCHED'),(117,27,'Augmentin 625mg',2,6,1.0000,2,'CONFIRMED','2026-12-16 22:15:06','2026-12-16 22:15:39','625mg','Hộp',NULL,'3. Augmentin 625mg | SL: 2 Hộp\nCách dùng: Ngày uống 2 lần, mỗi lần 1 viên sau ăn','[48, 355, 915, 402]','[]','MATCHED'),(118,27,'Cetirizine 10mg',NULL,18,1.0000,1,'CONFIRMED','2026-12-16 22:15:06','2026-12-16 22:15:39','10mg',NULL,NULL,'4. Cetirizine 10mg\nCách dùng: Uống 1 viên vào buổi tối khi dị ứng','[49, 422, 423, 469]','[\"QUANTITY_UNCERTAIN\"]','MATCHED'),(119,28,'Salbutamol inhaler',1,24,1.0000,NULL,'MATCHED','2026-12-16 22:32:08','2026-12-16 22:32:08',NULL,'Bình',NULL,'1 | Salbutamol inhaler | Bình | 1\nHD sử dụng: Xịt 1 nhát khi lên con hen','[56, 254, 811, 300]','[]','MATCHED'),(120,28,'Losartan 50mg',1,20,1.0000,NULL,'MATCHED','2026-12-16 22:32:08','2026-12-16 22:32:08','50mg','Hộp',NULL,'2 | Losartan 50mg | Hộp | 1\nUống 1v buổi sáng hằng ngày','[55, 317, 813, 364]','[]','MATCHED'),(121,28,'Hapacol 650mg',2,NULL,NULL,NULL,'NOT_FOUND','2026-12-16 22:32:08','2026-12-16 22:32:08','650mg','Vỉ',NULL,'3 | Hapacol 650mg | Vi | 2\nHD sử dụng: ngày uống 2-3 lần mỗi lần 1v','[56, 381, 815, 429]','[]','NOT_FOUND'),(122,28,'Nước mắt nhân tạo',1,21,1.0000,NULL,'MATCHED','2026-12-16 22:32:08','2026-12-16 22:32:08',NULL,'Chai',NULL,'5 | Nước mắt nhân tạo | Chai | 1\nNhỏ mắt 3 lần/ngày','[54, 509, 813, 556]','[]','MATCHED'),(123,28,'Augmentin 625mg',35,NULL,1.0000,NULL,'PARTIAL_MATCH','2026-12-16 22:32:08','2026-12-16 22:32:08','625mg','Viên',NULL,'6 | Augmentin 625mg | Viên | 35 Viên\nSáng 1v tối 1v ngay đầu bữa ăn','[53, 574, 871, 621]','[]','PARTIAL_MATCH'),(124,29,'Paracetamol Stella 500mg',53,NULL,1.0000,NULL,'PARTIAL_MATCH','2026-12-16 22:52:07','2026-12-16 22:52:07','500mg','Viên',NULL,'1/Paracetamol Stella 500mg | x 53 viên\nNgày uống 2 lần, mỗi lần 1 viên sau ăn','[45, 303, 934, 353]','[]','PARTIAL_MATCH'),(125,29,'Amlodipine 5mg',2,19,1.0000,NULL,'MATCHED','2026-12-16 22:52:07','2026-12-16 22:52:07','5mg','Hộp',NULL,'2/Amlodipine 5mg | x 02 hộp\nUống 1 viên vào buổi sáng theo chỉ định','[42, 363, 930, 413]','[]','MATCHED'),(126,29,'Omeprazole 20mg',2,23,1.0000,NULL,'MATCHED','2026-12-16 22:52:07','2026-12-16 22:52:07','20mg','Hộp',NULL,'3/Omeprazole 20mg | x 02 hộp\nUống 1 viên trước ăn sáng 30 phút','[43, 422, 932, 470]','[]','MATCHED'),(127,29,'A Augmentin 625m3 làn, mỗi lần 1 viên sau ăn',1,NULL,NULL,NULL,'NOT_FOUND','2026-12-16 22:52:07','2026-12-16 22:52:07',NULL,'viên',NULL,'A Augmentin 625m3 làn, mỗi lần 1 viên sau ăn | x 1 hộp','[36, 481, 924, 534]','[]','NOT_FOUND'),(128,29,'Loratadine 10mg',2,17,1.0000,NULL,'MATCHED','2026-12-16 22:52:07','2026-12-16 22:52:07','10mg','Hộp',NULL,'5/Loratadine 10mg | x 02 hộp\nUống 1 viên/ngày vào buổi tối','[42, 546, 929, 596]','[]','MATCHED'),(129,30,'Paracetamol Stella 500mg',53,1,1.0000,1,'CONFIRMED','2026-12-16 23:17:19','2026-12-16 23:18:49','500mg','Viên',NULL,'1/Paracetamol Stella 500mg | x 53 viên\nNgày uống 2 lần, mỗi lần 1 viên sau ăn','[45, 303, 934, 353]','[]','PARTIAL_MATCH'),(130,30,'Amlodipine 5mg',2,19,1.0000,2,'CONFIRMED','2026-12-16 23:17:19','2026-12-16 23:18:49','5mg','Hộp',NULL,'2/Amlodipine 5mg | x 02 hộp\nUống 1 viên vào buổi sáng theo chỉ định','[42, 363, 930, 413]','[]','MATCHED'),(131,30,'Omeprazole 20mg',2,23,1.0000,2,'CONFIRMED','2026-12-16 23:17:19','2026-12-16 23:18:49','20mg','Hộp',NULL,'3/Omeprazole 20mg | x 02 hộp\nUống 1 viên trước ăn sáng 30 phút','[43, 422, 932, 470]','[]','MATCHED'),(132,30,'A Augmentin 625m3 làn, mỗi lần 1 viên sau ăn',1,NULL,NULL,NULL,'REJECTED','2026-12-16 23:17:19','2026-12-16 23:18:49',NULL,'viên',NULL,'A Augmentin 625m3 làn, mỗi lần 1 viên sau ăn | x 1 hộp','[36, 481, 924, 534]','[]','NOT_FOUND'),(133,30,'Loratadine 10mg',2,17,1.0000,2,'CONFIRMED','2026-12-16 23:17:19','2026-12-16 23:18:49','10mg','Hộp',NULL,'5/Loratadine 10mg | x 02 hộp\nUống 1 viên/ngày vào buổi tối','[42, 546, 929, 596]','[]','MATCHED');
/*!40000 ALTER TABLE `prescription_items` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `prescription_review_audit`
--

DROP TABLE IF EXISTS `prescription_review_audit`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `prescription_review_audit` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `prescription_id` int unsigned NOT NULL,
  `content_version` int unsigned NOT NULL,
  `actor_user_id` int unsigned NOT NULL,
  `actor_role` enum('USER','ADMIN','PHARMACIST') COLLATE utf8mb4_unicode_ci NOT NULL,
  `decision` enum('PENDING_REVIEW','APPROVED','REJECTED','NEEDS_CLARIFICATION') COLLATE utf8mb4_unicode_ci NOT NULL,
  `reason` varchar(1000) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_review_audit_prescription` (`prescription_id`,`created_at`),
  KEY `fk_review_audit_actor` (`actor_user_id`),
  CONSTRAINT `fk_review_audit_actor` FOREIGN KEY (`actor_user_id`) REFERENCES `users` (`id`) ON DELETE RESTRICT,
  CONSTRAINT `fk_review_audit_prescription` FOREIGN KEY (`prescription_id`) REFERENCES `prescriptions` (`id`) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `prescription_review_audit`
--

LOCK TABLES `prescription_review_audit` WRITE;
/*!40000 ALTER TABLE `prescription_review_audit` DISABLE KEYS */;
/*!40000 ALTER TABLE `prescription_review_audit` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `prescriptions`
--

DROP TABLE IF EXISTS `prescriptions`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `prescriptions` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `user_id` int unsigned NOT NULL,
  `image_url` varchar(500) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `status` enum('UPLOADED','PROCESSING','PROCESSED','CONFIRMED','FAILED') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'UPLOADED',
  `error_message` varchar(500) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `review_status` enum('NOT_REQUIRED','PENDING_REVIEW','APPROVED','REJECTED','NEEDS_CLARIFICATION') COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'PENDING_REVIEW',
  `content_version` int unsigned NOT NULL DEFAULT '1',
  `reviewed_version` int unsigned DEFAULT NULL,
  `reviewed_by` int unsigned DEFAULT NULL,
  `reviewed_at` datetime DEFAULT NULL,
  `review_reason` varchar(1000) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `ai_schema_version` varchar(16) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `ai_engine` varchar(120) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `ai_warnings` json DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_prescriptions_user` (`user_id`),
  KEY `idx_prescriptions_status` (`status`),
  KEY `fk_prescriptions_reviewer` (`reviewed_by`),
  CONSTRAINT `fk_prescriptions_reviewer` FOREIGN KEY (`reviewed_by`) REFERENCES `users` (`id`) ON DELETE SET NULL,
  CONSTRAINT `fk_prescriptions_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=31 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `prescriptions`
--

LOCK TABLES `prescriptions` WRITE;
/*!40000 ALTER TABLE `prescriptions` DISABLE KEYS */;
INSERT INTO `prescriptions` VALUES (4,3,'storage/prescriptions/1797043115779_c41f431a.jpg','PROCESSED',NULL,'2026-12-12 09:38:35','2026-12-12 09:38:48','PENDING_REVIEW',1,NULL,NULL,NULL,NULL,'2.0','vietocr','[]'),(5,3,'storage/prescriptions/1797043168335_03226b9a.jpg','PROCESSED',NULL,'2026-12-12 09:39:28','2026-12-12 09:39:37','PENDING_REVIEW',1,NULL,NULL,NULL,NULL,'2.0','vietocr','[]'),(15,3,'storage/prescriptions/1797158438349_53dd5827.jpg','CONFIRMED',NULL,'2026-12-13 17:40:38','2026-12-13 17:41:23','PENDING_REVIEW',2,NULL,NULL,NULL,NULL,'2.0','vietocr','[]'),(16,3,'storage/prescriptions/1797158507521_062975bb.jpg','PROCESSED',NULL,'2026-12-13 17:41:47','2026-12-13 17:41:55','PENDING_REVIEW',1,NULL,NULL,NULL,NULL,'2.0','vietocr','[]'),(17,3,'storage/prescriptions/1797209115491_5452c88f.jpg','PROCESSED',NULL,'2026-12-14 07:45:15','2026-12-14 07:45:29','PENDING_REVIEW',1,NULL,NULL,NULL,NULL,'2.0','vietocr','[]'),(18,3,'storage/prescriptions/1797209200501_dab4014a.jpg','CONFIRMED',NULL,'2026-12-14 07:46:40','2026-12-14 07:47:01','PENDING_REVIEW',2,NULL,NULL,NULL,NULL,'2.0','vietocr','[]'),(19,3,'storage/prescriptions/1797209253055_96a2869b.jpg','PROCESSED',NULL,'2026-12-14 07:47:33','2026-12-14 07:47:42','PENDING_REVIEW',1,NULL,NULL,NULL,NULL,'2.0','vietocr','[]'),(20,3,'storage/prescriptions/1797209390858_74db4a37.jpg','PROCESSED',NULL,'2026-12-14 07:49:50','2026-12-14 07:50:03','PENDING_REVIEW',1,NULL,NULL,NULL,NULL,'2.0','vietocr','[]'),(21,3,'storage/prescriptions/1797209460848_8405448a.jpg','CONFIRMED',NULL,'2026-12-14 07:51:00','2026-12-14 07:51:39','PENDING_REVIEW',2,NULL,NULL,NULL,NULL,'2.0','vietocr','[]'),(22,3,'storage/prescriptions/1797432021805_5fea64eb.jpg','PROCESSED',NULL,'2026-12-16 21:40:21','2026-12-16 21:40:34','PENDING_REVIEW',1,NULL,NULL,NULL,NULL,'2.0','vietocr','[]'),(23,3,'storage/prescriptions/1797432187125_c5000a3d.jpg','PROCESSED',NULL,'2026-12-16 21:43:07','2026-12-16 21:43:13','PENDING_REVIEW',1,NULL,NULL,NULL,NULL,'2.0','vietocr','[]'),(24,3,'storage/prescriptions/1797432459153_d506aea1.jpg','PROCESSED',NULL,'2026-12-16 21:47:39','2026-12-16 21:47:45','PENDING_REVIEW',1,NULL,NULL,NULL,NULL,'2.0','vietocr','[]'),(25,3,'storage/prescriptions/1797433901028_522d7f80.jpg','CONFIRMED',NULL,'2026-12-16 22:11:41','2026-12-16 22:13:31','PENDING_REVIEW',2,NULL,NULL,NULL,NULL,'2.0','vietocr','[]'),(26,3,'storage/prescriptions/1797434051335_ebdf8459.jpg','PROCESSED',NULL,'2026-12-16 22:14:11','2026-12-16 22:14:18','PENDING_REVIEW',1,NULL,NULL,NULL,NULL,'2.0','vietocr','[]'),(27,3,'storage/prescriptions/1797434097172_8a0fe3e2.jpg','CONFIRMED',NULL,'2026-12-16 22:14:57','2026-12-16 22:15:39','PENDING_REVIEW',2,NULL,NULL,NULL,NULL,'2.0','vietocr','[]'),(28,3,'storage/prescriptions/1797435118533_225d03e1.jpg','PROCESSED',NULL,'2026-12-16 22:31:58','2026-12-16 22:32:08','PENDING_REVIEW',1,NULL,NULL,NULL,NULL,'2.0','vietocr','[]'),(29,3,'storage/prescriptions/1797436317983_3e332822.jpg','PROCESSED',NULL,'2026-12-16 22:51:57','2026-12-16 22:52:07','PENDING_REVIEW',1,NULL,NULL,NULL,NULL,'2.0','vietocr','[]'),(30,3,'storage/prescriptions/1797437830302_f9c2bf4d.jpg','CONFIRMED',NULL,'2026-12-16 23:17:10','2026-12-16 23:18:49','PENDING_REVIEW',2,NULL,NULL,NULL,NULL,'2.0','vietocr','[]');
/*!40000 ALTER TABLE `prescriptions` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `refresh_tokens`
--

DROP TABLE IF EXISTS `refresh_tokens`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `refresh_tokens` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `user_id` int unsigned NOT NULL,
  `token_hash` char(64) COLLATE utf8mb4_unicode_ci NOT NULL,
  `expires_at` datetime NOT NULL,
  `revoked_at` datetime DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_refresh_tokens_hash` (`token_hash`),
  KEY `idx_refresh_tokens_user` (`user_id`),
  CONSTRAINT `fk_refresh_tokens_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=98 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `refresh_tokens`
--

LOCK TABLES `refresh_tokens` WRITE;
/*!40000 ALTER TABLE `refresh_tokens` DISABLE KEYS */;
INSERT INTO `refresh_tokens` VALUES (37,3,'33a8236c2298685f33cf3a3784009fec083908531487d5c58aa1790316be8aa0','2026-12-18 04:33:33',NULL,'2026-12-11 11:33:32'),(38,3,'d682cef66de7274955d5797223c9470a5f3335165e7f759dd0e4e2f3c9c68f5d','2026-12-18 04:33:43',NULL,'2026-12-11 11:33:43'),(39,1,'78d77cf9118dd61b9fa711e38455ecbfb9418ab928f7165ff8dbbd081b62c79f','2026-12-18 04:33:45',NULL,'2026-12-11 11:33:45'),(40,3,'282c3f02cf1d6394b15ee2eb4d374cd0bf83e6bfe91d7a38c1dbd0c7d4f4dcb7','2026-12-18 04:37:58',NULL,'2026-12-11 11:37:58'),(41,3,'56d67fb938845b58d0b0b2a63711a6cff8d39936b05a0ba75bf9fac884ba6883','2026-12-18 04:38:35',NULL,'2026-12-11 11:38:34'),(42,3,'f671748ff9c2681e95f41ea4d2b0f717843da50b431b2f60ae7effc5889b3d1f','2026-12-19 02:01:29','2026-12-12 10:05:35','2026-12-12 09:01:28'),(43,3,'5d104d7a36645072c570fa122d051f274c27bec727f4924b3a1b4980f8691710','2026-12-19 02:18:47',NULL,'2026-12-12 09:18:47'),(44,3,'7ad78ec5f7672d7cb3f6a8e671891144291c55c41cea12eed25c174936d4da53','2026-12-19 02:21:44',NULL,'2026-12-12 09:21:44'),(45,3,'3f9c6b74741597e9c242ff783e7ebe7a5c4577a3fba13a1bc4246f91600007b6','2026-12-19 02:28:21',NULL,'2026-12-12 09:28:21'),(46,3,'76ae25784662905ccb63d9b0e1b1614b840e29910803696a27918c7c7cb5f860','2026-12-19 02:30:18',NULL,'2026-12-12 09:30:18'),(47,3,'3e4bdcd2ca22318e5c3d6e715b6010ae40c29518b340ba63582fdb540d8a914f','2026-12-19 02:32:11',NULL,'2026-12-12 09:32:10'),(48,3,'c0b73ec26cb251c52446af12cfefc184db893b013ba50a6d856d31d627ebbb32','2026-12-19 03:01:37',NULL,'2026-12-12 10:01:37'),(49,3,'7dc1b3e5564d0c007b4bdf4b788817a7f2bcc1d014c6d0c91995ee58190c374e','2026-12-19 03:01:48',NULL,'2026-12-12 10:01:48'),(50,3,'25611b128033439540ac8c4331c7123e7269046779f6a659a543cbc1e96f24da','2026-12-19 03:01:58',NULL,'2026-12-12 10:01:57'),(51,3,'a9a87606311ca5067b9e014b30ca8e7100c52013adcff35f02475ba03852c60a','2026-12-19 03:05:35','2026-12-12 12:56:10','2026-12-12 10:05:35'),(52,3,'e2c861dbed00fe9145fe4df5860cd59a67297a3b1bfa27f50ba10c34d4cf6bd8','2026-12-19 03:15:01',NULL,'2026-12-12 10:15:00'),(53,3,'98e63da020341f69b92a5ccc17cecc795f354a1ce1acbbb3ae4b9c16fe6ecbb8','2026-12-19 03:15:13',NULL,'2026-12-12 10:15:13'),(54,3,'a1b3a5c6ca9b49c383c4ce4d88912ecd5245d6f9a4cf8d7a4cacda68b9e152a4','2026-12-19 03:33:19',NULL,'2026-12-12 10:33:19'),(55,3,'a699c77580d7117ffba69e558c0f4ded9f4d976c38429583d16b982fe3128303','2026-12-19 03:34:23',NULL,'2026-12-12 10:34:22'),(56,3,'319d1b7a0c16eef592f21cb6b5c763ca2c92b6cf7bd3962d0d084ee4d68505e3','2026-12-19 03:35:39',NULL,'2026-12-12 10:35:39'),(57,3,'bf939e24deb57eca6412ce8174f36b3c7ec6e266f457dd05b55a0eeaf1c1c680','2026-12-19 03:36:51',NULL,'2026-12-12 10:36:50'),(58,3,'963dbdf0ea50c092b82230f730b44a5d4c3ece23f30a1830de252fb1510acfe5','2026-12-19 03:37:27',NULL,'2026-12-12 10:37:26'),(59,3,'174b3e6b4247e5dcc5a80de9e17c70cf5ec3f0bd9d6e579842032ba50f9ec249','2026-12-19 03:39:02',NULL,'2026-12-12 10:39:02'),(60,3,'ba2f9f7c978e6c9ae742e7d16ead3a2ce3e5b9e98218b76b5622a8c02b45f3a8','2026-12-19 03:41:43',NULL,'2026-12-12 10:41:43'),(61,3,'f0faa4c0c6fa5b6f1c9db5ad080e54b061c168481524071274c62a4c4956f9b8','2026-12-19 03:41:52',NULL,'2026-12-12 10:41:52'),(62,3,'9a0d65456ef34955cf320d2c39e7e302c4a315283f3d858aa1d0309d8f4f4691','2026-12-19 03:45:11',NULL,'2026-12-12 10:45:10'),(63,3,'cd58901f680a5c514651dc5788c964dff2ade8d77f095ea3d1fdb52b5bfd5031','2026-12-19 03:45:20',NULL,'2026-12-12 10:45:19'),(64,3,'1f8e10c9cef934ce447d77199e1bccabae4fdba3f9bf5967b2e1a2c1f2be2e7b','2026-12-19 05:30:35',NULL,'2026-12-12 12:30:35'),(65,3,'22abc822884b769bf35ed1d8eb69146e3469d61a9cdfa34dc5cb39afbd8f7771','2026-12-19 05:30:45',NULL,'2026-12-12 12:30:44'),(66,3,'b074da00d551af2dce756f368bd6d05e5d97b9489c48b06c8b08dc500b4df931','2026-12-19 05:35:00',NULL,'2026-12-12 12:35:00'),(67,3,'42c898ddc4141b21dc26372e2ff7b2698f592b2ceca80add338accafc9c06df5','2026-12-19 05:35:10',NULL,'2026-12-12 12:35:09'),(68,3,'708f28d839f4188d580d089cc3affe28159992212d5d8c4cce64c5b0810e33a4','2026-12-19 05:38:48',NULL,'2026-12-12 12:38:48'),(69,3,'2c2f5f9719ee136fad5cf355a39170d78cc0f6ae20a399ef4ed816539c6cb409','2026-12-19 05:39:42',NULL,'2026-12-12 12:39:42'),(70,3,'22595886429b8c55082084b09370453f40d2a1462aff25c996d984d248f2b632','2026-12-19 05:41:05',NULL,'2026-12-12 12:41:04'),(71,3,'91bdf2723515a0a8fb021403e5de0d104cc91efea7f2437b2930b7411895519f','2026-12-19 05:42:36',NULL,'2026-12-12 12:42:36'),(72,3,'dff9fa1a63c88ae015db115c234619d68a42a160c0a4b61db1314659db389263','2026-12-19 05:43:52',NULL,'2026-12-12 12:43:52'),(73,3,'a030c9c0e67b00caba53fa906dba0d755473b8a48a9a65c39626c1360b9f66c8','2026-12-19 05:46:43',NULL,'2026-12-12 12:46:43'),(74,3,'2319b032500a154cf9f32dbc5093236c69dbb5b6fb4d842e42827d83754d4d39','2026-12-19 05:49:33',NULL,'2026-12-12 12:49:33'),(75,3,'6d4c41e1ee134e562b484d50b286b990e8db76a4ba215b01d36ef1d7ce05f6e1','2026-12-19 05:54:34',NULL,'2026-12-12 12:54:33'),(76,3,'343d2be588992dc39c688822b5dc73a86239e4f873c4b3b33478cfcd1cc5f3bc','2026-12-19 05:56:10','2026-12-12 12:58:07','2026-12-12 12:56:10'),(77,1,'22c5328f46d79d40505230575d8ec970d80d14ddd86c6bea676f2e23c4094963','2026-12-19 05:58:36','2026-12-12 13:00:08','2026-12-12 12:58:36'),(78,3,'0e1dc058ebc224425f913d885bb5c6a35f79f9c57a09cd2fcd9685d61b7bbe25','2026-12-20 10:39:15','2026-12-13 17:42:40','2026-12-13 17:39:15'),(79,1,'b97e4339daccfb3dd5b6b73afc90f412816159de63349955df285590b8c9c918','2026-12-20 10:43:07','2026-12-13 17:44:41','2026-12-13 17:43:06'),(80,3,'fa6f61b082252ef159aa9f9cb07f91858602d9063feea877454cfd57982b77e9','2026-12-21 00:25:02','2026-12-14 07:25:19','2026-12-14 07:25:01'),(81,3,'c4ea4095af1f2765657640ae3918a710bcf51e861db64080f909fb50d9165372','2026-12-21 00:25:46','2026-12-16 20:31:30','2026-12-14 07:25:46'),(82,1,'221a1db31f4a017d276344c8c79b2df438a88ddbf9b4e8047cc46f3304a9dee5','2026-12-21 00:26:26',NULL,'2026-12-14 07:26:26'),(83,3,'4f3cf4bdba7e2eb951ff91234109d7bf2af6bc10c21fd326180129a9b5c6ae41','2026-12-23 13:27:24',NULL,'2026-12-16 20:27:23'),(84,1,'ab94974bdc53c3e693f2cdf168c63d3174ae7de7af5ee73314c5180bd2523608','2026-12-23 13:27:25',NULL,'2026-12-16 20:27:25'),(85,3,'1faf9afe89a9ef87d7b1ac1cf4d8aaa92c2e6213d4b3873670ac73ccd05326e4','2026-12-23 13:31:31','2026-12-16 21:38:49','2026-12-16 20:31:30'),(86,1,'004e95ef625e69181d9f12f7c42149651cdb10da7f23e9ca08b3a8904d683a60','2026-12-23 13:34:06','2026-12-16 21:39:30','2026-12-16 20:34:06'),(87,3,'38c9e86491fc0eb3f162fc98a7dcbb0ec79db8b7c9fc2f5ea1ab6bbe34992ea7','2026-12-23 13:46:11',NULL,'2026-12-16 20:46:11'),(91,3,'50807146e41031743ae8c8b3908006798eeaae71c11033e36ac0677a68b4d310','2026-12-23 14:38:49','2026-12-16 22:45:52','2026-12-16 21:38:49'),(92,1,'99d23d91d49098b26a13b7f8bf5bcc8125ca5379ecf9ae9b8ca0645e3a3efda3','2026-12-23 14:39:31','2026-12-16 22:46:52','2026-12-16 21:39:30'),(93,3,'f77fc25825aba8c4d9f0d1bce8daaa1cc6cfc919e7a4f8cacfed1ef6fe8a094d','2026-12-23 15:45:52','2026-12-16 23:56:07','2026-12-16 22:45:52'),(94,1,'8c807977d8629369a0f893cd14109de506546fb69a0de5267c43868e4f1ae5db','2026-12-23 15:46:53',NULL,'2026-12-16 22:46:52'),(95,1,'b5a787e896cfad10dc1e98908ad90fc34513f7a23076b12cbce0254372d0cbd0','2026-12-23 16:39:53',NULL,'2026-12-16 23:39:52'),(96,1,'562b388a931f96230e29af63809b0676993d99f8c26731a75213bffb9c172960','2026-12-23 16:40:13',NULL,'2026-12-16 23:40:13'),(97,3,'340cc2477c260f700ff5419774857921d4008bc9c88fec914a82aee6958bbf40','2026-12-23 16:56:07',NULL,'2026-12-16 23:56:07');
/*!40000 ALTER TABLE `refresh_tokens` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `roles`
--

DROP TABLE IF EXISTS `roles`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `roles` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `name` varchar(32) COLLATE utf8mb4_unicode_ci NOT NULL,
  `description` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_roles_name` (`name`)
) ENGINE=InnoDB AUTO_INCREMENT=4 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `roles`
--

LOCK TABLES `roles` WRITE;
/*!40000 ALTER TABLE `roles` DISABLE KEYS */;
INSERT INTO `roles` VALUES (1,'USER','Khách hàng'),(2,'ADMIN','Quản trị viên'),(3,'PHARMACIST','Dược sĩ');
/*!40000 ALTER TABLE `roles` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `users`
--

DROP TABLE IF EXISTS `users`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `users` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `full_name` varchar(120) COLLATE utf8mb4_unicode_ci NOT NULL,
  `email` varchar(160) COLLATE utf8mb4_unicode_ci NOT NULL,
  `password_hash` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `phone` varchar(32) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `address` text COLLATE utf8mb4_unicode_ci,
  `role_id` int unsigned NOT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_users_email` (`email`),
  KEY `idx_users_role` (`role_id`),
  CONSTRAINT `fk_users_role` FOREIGN KEY (`role_id`) REFERENCES `roles` (`id`) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=9 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `users`
--

LOCK TABLES `users` WRITE;
/*!40000 ALTER TABLE `users` DISABLE KEYS */;
INSERT INTO `users` VALUES (1,'Quản trị hệ thống','admin@aipharmacy.vn','pbkdf2_sha256$210000$148114ad306ef70c1dd287481eb8beec$1f812669e0b6bedd69c44026013ac342a749065d4b7a51ac18659c1a9cb73832','0900000001','123 Nguyễn Huệ, Quận 1, TP.HCM',2,1,'2026-10-02 14:12:38','2026-10-02 14:12:43'),(2,'Dược sĩ Lan','pharmacist@aipharmacy.vn','pbkdf2_sha256$210000$c1a2e46712c33a70f9fa842838390ce4$b4509a4bc4e7606c368a0af59bf509134e6caba3e70c32a47d3a1832231ff943','0900000002','456 Lê Lợi, Quận 1, TP.HCM',3,1,'2026-10-02 14:12:38','2026-10-02 14:12:43'),(3,'Nguyễn Văn A','user@aipharmacy.vn','pbkdf2_sha256$210000$4d0c4f00d2146fa6abfa8f142697ffd9$82ae1e796fce862963f1c25dafab38e90c5d4076951e0d4571d9a2c91de7c4e7','09000000000','789 Hai Bà Trưng, Quận 3, TP.HCM',1,1,'2026-10-02 14:12:38','2026-12-16 21:01:19');
/*!40000 ALTER TABLE `users` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Dumping routines for database 'ai_pharmacy'
--
/*!40103 SET TIME_ZONE=@OLD_TIME_ZONE */;

/*!40101 SET SQL_MODE=@OLD_SQL_MODE */;
/*!40014 SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS */;
/*!40014 SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS */;
/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
/*!40111 SET SQL_NOTES=@OLD_SQL_NOTES */;

-- Dump completed on 2026-12-17 12:14:33
