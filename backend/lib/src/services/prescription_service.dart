/// Nghiệp vụ đơn thuốc: upload -> AI -> matching -> kho -> xác nhận
/// -> draft order (mục 8, 22, 47, 48, 54).
///
/// Nguyên tắc bất di bất dịch (mục 10, 63):
///   AI đọc đơn  ->  Backend khớp thuốc + kiểm tra kho  ->  User xác nhận.
library;

import 'dart:io';
import 'dart:convert';

import '../db/database.dart';
import '../models/enums.dart';
import '../utils/medicine_matcher.dart';
import '../utils/response.dart';
import 'ai_service_client.dart';

/// Một dòng trong kết quả matching đã sẵn sàng hiển thị cho user
/// (mục 12 – màn hình xác nhận kết quả AI).
class PrescriptionItemResult {
  const PrescriptionItemResult({
    required this.id,
    required this.detectedName,
    required this.detectedQuantity,
    required this.confirmedQuantity,
    required this.status,
    this.medicineId,
    this.medicineName,
    this.price,
    this.stock,
    this.matchScore,
    this.unit,
    this.imageUrl,
    this.suggestions = const [],
    this.rawText,
    this.detectedStrength,
    this.detectedUnit,
    this.detectedForm,
    this.bbox,
    this.warnings = const [],
    this.saleClassification = 'UNKNOWN',
    this.onlineSaleAllowed = false,
  });

  final int id;
  final String detectedName;
  final int? detectedQuantity;
  final int? confirmedQuantity;
  final PrescriptionItemStatus status;

  final int? medicineId;
  final String? medicineName;
  final double? price;
  final int? stock;
  final double? matchScore;
  final String? unit;
  final String? imageUrl;
  final String? rawText;
  final String? detectedStrength;
  final String? detectedUnit;
  final String? detectedForm;
  final List<dynamic>? bbox;
  final List<String> warnings;
  final String saleClassification;
  final bool onlineSaleAllowed;

  /// Sản phẩm tương tự khi không khớp chính xác (mục 12).
  final List<MatchCandidate> suggestions;

  bool get isMatched =>
      status == PrescriptionItemStatus.matched ||
      status == PrescriptionItemStatus.confirmed;

  bool get isRejected => status == PrescriptionItemStatus.rejected;

  /// Kho không đủ số lượng yêu cầu (mục 49).
  bool get exceedsStock {
    final want = confirmedQuantity ?? detectedQuantity;
    final have = stock ?? 0;
    return want != null && have > 0 && want > have;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'detected_name': detectedName,
    'detected_quantity': detectedQuantity,
    'confirmed_quantity': confirmedQuantity,
    'status': status.value,
    'medicine_id': medicineId,
    'medicine_name': medicineName,
    'price': price,
    'stock': stock,
    'unit': unit,
    'image_url': imageUrl,
    'match_score': matchScore,
    'exceeds_stock': exceedsStock,
    'is_matched': isMatched,
    'suggestions': suggestions.map((s) => s.toJson()).toList(),
    'raw_text': rawText,
    'detected_strength': detectedStrength,
    'detected_unit': detectedUnit,
    'detected_form': detectedForm,
    'bbox': bbox,
    'warnings': warnings,
    'sale_classification': saleClassification,
    'online_sale_allowed': onlineSaleAllowed,
  };
}

class PrescriptionDetail {
  const PrescriptionDetail({
    required this.id,
    required this.userId,
    required this.status,
    required this.imageUrl,
    required this.errorMessage,
    required this.createdAt,
    required this.items,
    this.reviewStatus = 'PENDING_REVIEW',
    this.contentVersion = 1,
    this.reviewedVersion,
    this.reviewReason,
  });

  final int id;
  final int userId;
  final PrescriptionStatus status;
  final String? imageUrl;
  final String? errorMessage;
  final String createdAt;
  final List<PrescriptionItemResult> items;
  final String reviewStatus;
  final int contentVersion;
  final int? reviewedVersion;
  final String? reviewReason;

  String get prescriptionNo => 'RX${id.toString().padLeft(5, '0')}';

  /// Tổng tạm tính của các dòng đã khớp & còn hàng (mục 13).
  double get estimatedTotal {
    var sum = 0.0;
    for (final item in items) {
      if (!item.isMatched || item.isRejected) continue;
      if (item.exceedsStock) continue;
      final qty = item.confirmedQuantity ?? item.detectedQuantity;
      if (qty == null) continue;
      sum += (item.price ?? 0) * qty;
    }
    return double.parse(sum.toStringAsFixed(2));
  }

  int get matchedCount => items
      .where((i) => i.isMatched && !i.isRejected && !i.exceedsStock)
      .length;

  int get availableCount => items.where((i) => !i.isRejected).length;

  Map<String, dynamic> toJson() => {
    'id': id,
    'prescription_no': prescriptionNo,
    'user_id': userId,
    'status': status.value,
    'image_url': imageUrl == null ? null : '/api/v1/prescriptions/$id/image',
    'error_message': errorMessage,
    'matched_count': matchedCount,
    'available_count': availableCount,
    'estimated_total': estimatedTotal,
    'items': items.map((i) => i.toJson()).toList(),
    'review_status': reviewStatus,
    'content_version': contentVersion,
    'reviewed_version': reviewedVersion,
    'review_reason': reviewReason,
    'created_at': createdAt,
  };
}

class PrescriptionService {
  const PrescriptionService({
    required Database db,
    required AiServiceClient aiClient,
    MedicineMatcher matcher = const MedicineMatcher(),
  }) : _db = db,
       _aiClient = aiClient,
       _matcher = matcher;

  final Database _db;
  final AiServiceClient _aiClient;
  final MedicineMatcher _matcher;

  /// Bước 1-3 (mục 54): tạo bản ghi prescription rồi gọi AI.
  ///
  /// Trả về ngay sau khi lưu ảnh với trạng thái PROCESSING; kết quả AI được
  /// xử lý đồng bộ trong cùng request để MVP đơn giản, sau đó ghi vào
  /// prescription_items (bước 5).
  Future<int> createFromImage({
    required int userId,
    required String imagePath,
    required String imageUrl,
  }) async {
    final created = await _db.query(
      '''
      INSERT INTO prescriptions (user_id, image_url, status)
      VALUES (?, ?, 'PROCESSING')
      ''',
      [userId, imageUrl],
    );
    final prescriptionId = created.insertedId;

    // Chạy AI, lưu kết quả. Lỗi AI -> status FAILED, không làm sập request.
    await _processScan(prescriptionId);
    return prescriptionId;
  }

  /// Gọi AI Service -> lưu prescription_items -> khớp thuốc -> kiểm tra kho.
  Future<void> _processScan(int prescriptionId) async {
    final prescription = await _db.query(
      'SELECT id, image_url FROM prescriptions WHERE id = ?',
      [prescriptionId],
    );
    if (prescription.isEmpty) return;

    final imagePath = prescription.first['image_url'] as String?;
    if (imagePath == null || imagePath.isEmpty) {
      await _markFailed(prescriptionId, 'Không tìm thấy ảnh đơn thuốc');
      return;
    }

    // image_url lưu đường dẫn tương đối trên server.
    final resolvedPath = _resolveLocalPath(imagePath);

    late final AiScanResult result;
    try {
      result = await _aiClient.scanPrescription(imagePath: resolvedPath);
    } on AiServiceException catch (e) {
      await _markFailed(prescriptionId, e.message);
      return;
    } catch (e) {
      await _markFailed(prescriptionId, 'Lỗi khi gọi AI Service: $e');
      return;
    }

    if (result.isEmpty) {
      await _markFailed(
        prescriptionId,
        'AI không nhận diện được thuốc nào trong ảnh. '
        'Vui lòng chụp rõ, chính giữa khung hình.',
      );
      return;
    }

    // Bước 5-8: lưu dữ liệu thô, khớp thuốc, kiểm tra tồn kho.
    for (final detected in result.medicines) {
      final match = detected.name.isEmpty
          ? const MatchResult(status: MatchStatus.notFound)
          : await _matchMedicine(
              detected.name,
              strength: detected.strength,
              unit: detected.unit,
              dosageForm: detected.dosageForm,
            );
      final itemStatus = match.candidate == null
          ? PrescriptionItemStatus.notFound
          : PrescriptionItemStatus.fromMatchValue(match.status.value);

      await _db.query(
        '''
        INSERT INTO prescription_items
          (prescription_id, detected_name, detected_quantity, medicine_id,
           match_score, confirmed_quantity, status, detected_strength,
           detected_unit, detected_form, raw_text, bbox_json, warnings_json,
           match_status)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          prescriptionId,
          detected.name,
          detected.quantity,
          match.candidate?.medicineId,
          match.candidate?.score,
          null,
          itemStatus.value,
          detected.strength,
          detected.unit,
          detected.dosageForm,
          detected.rawText,
          detected.bbox == null ? null : jsonEncode(detected.bbox),
          jsonEncode(detected.warnings),
          itemStatus.value,
        ],
      );
    }

    await _db.query(
      'UPDATE prescriptions SET status = ?, ai_schema_version = ?, ai_engine = ?, ai_warnings = ? WHERE id = ?',
      [
        PrescriptionStatus.processed.value,
        result.schemaVersion,
        result.engine,
        jsonEncode(result.warnings),
        prescriptionId,
      ],
    );
  }

  Future<void> _markFailed(int prescriptionId, String message) async {
    await _db.query(
      'UPDATE prescriptions SET status = ?, error_message = ? WHERE id = ?',
      [PrescriptionStatus.failed.value, message, prescriptionId],
    );
  }

  /// Bước 6-7 (mục 54): tìm và tính match_score cho tên AI đọc được.
  Future<MatchResult> _matchMedicine(
    String detectedName, {
    String? strength,
    String? unit,
    String? dosageForm,
  }) async {
    const candidateLimit = 5;

    // Ứng viên rộng: tên, hoạt chất, hãng. Sau đó backend tự chấm điểm —
    // AI không bao giờ tự quyết định thuốc nào sẽ bán (mục 10).
    final keyword = '%${_matcher.normalize(detectedName)}%';
    final likeResult = await _db.query(
      '''
      SELECT m.id, m.name, m.generic_name, m.brand_name, m.dosage,
             m.unit, m.dosage_form, m.sale_classification, m.online_sale_allowed,
             m.price, COALESCE(i.quantity, 0) AS stock
      FROM medicines m
      LEFT JOIN inventory i ON i.medicine_id = m.id
      WHERE m.is_active = 1
        AND (m.search_key LIKE ? OR LOWER(m.name) LIKE ?)
      LIMIT 50
      ''',
      [keyword, keyword],
    );

    // Nếu tên khớp ít, mở rộng tìm theo hoạt chất.
    var candidates = likeResult.rowMaps.toList();

    if (candidates.isEmpty) {
      final generic = _extractGeneric(detectedName);
      if (generic.isNotEmpty) {
        final genericResult = await _db.query(
          '''
          SELECT m.id, m.name, m.generic_name, m.brand_name, m.dosage,
                 m.unit, m.dosage_form, m.sale_classification, m.online_sale_allowed,
                 m.price, COALESCE(i.quantity, 0) AS stock
          FROM medicines m
          LEFT JOIN inventory i ON i.medicine_id = m.id
          WHERE m.is_active = 1 AND LOWER(m.generic_name) LIKE ?
          LIMIT 50
          ''',
          ['%$generic%'],
        );
        candidates = genericResult.rowMaps.toList();
      }
    }

    final scored = <MatchCandidate>[];
    for (final row in candidates) {
      if (strength != null &&
          strength.isNotEmpty &&
          _matcher.normalize(strength) !=
              _matcher.normalize((row['dosage'] ?? '').toString())) {
        continue;
      }
      if (unit != null &&
          unit.isNotEmpty &&
          _matcher.normalize(unit) !=
              _matcher.normalize((row['unit'] ?? '').toString())) {
        continue;
      }
      if (dosageForm != null &&
          dosageForm.isNotEmpty &&
          _matcher.normalize(dosageForm) !=
              _matcher.normalize((row['dosage_form'] ?? '').toString())) {
        continue;
      }
      final name = row['name'] as String;
      final generic = row['generic_name'] as String?;
      final brand = row['brand_name'] as String?;

      // Điểm tổng hợp có trọng số, ưu tiên hoạt chất + liều vì đó là
      // thông tin quyết định cùng hay không phải cùng một thuốc.
      final nameScore = _matcher.score(detectedName, name);
      final genericScore = _matcher.genericScore(detectedName, generic);
      final brandScore = _matcher.brandScore(detectedName, brand);
      final dosageScore = _dosageScore(detectedName, row['dosage'] as String?);

      final weighted =
          (genericScore * 0.35) +
          (nameScore * 0.30) +
          (dosageScore * 0.20) +
          (brandScore * 0.15);
      // Khi tên thuốc trên đơn khớp trực tiếp tên thuốc trong kho (>= 0.90) và
      // đã qua bộ lọc hàm lượng + đơn vị bán ở trên, không bị hạ điểm vì thiếu
      // tên hãng (brand) hay hoạt chất tiếng Anh in kèm trên đơn.
      final total =
          nameScore >= 0.90 && nameScore > weighted ? nameScore : weighted;

      scored.add(
        MatchCandidate(
          medicineId: row['id'] as int,
          name: name,
          genericName: generic,
          brandName: brand,
          dosage: row['dosage'] as String?,
          score: double.parse(total.clamp(0.0, 1.0).toStringAsFixed(4)),
          price: (row['price'] as num?)?.toDouble() ?? 0,
          stock: (row['stock'] as int?) ?? 0,
          saleClassification:
              (row['sale_classification'] as String?) ?? 'UNKNOWN',
          onlineSaleAllowed:
              ((row['online_sale_allowed'] as num?)?.toInt() ?? 0) == 1,
        ),
      );
    }

    scored.sort((a, b) => b.score.compareTo(a.score));

    if (scored.isEmpty) {
      return const MatchResult(status: MatchStatus.notFound);
    }

    final best = scored.first;
    return MatchResult(
      candidate: best,
      status: _matcher.classify(best.score),
      alternatives: scored.skip(1).take(candidateLimit).toList(),
    );
  }

  /// Lấy chi tiết đơn thuốc kèm các dòng đã khớp.
  Future<PrescriptionDetail?> findById(int id, {int? userId}) async {
    final result = await _db.query(
      '''
      SELECT p.id, p.user_id, p.image_url, p.status, p.error_message,
             p.review_status, p.content_version, p.reviewed_version,
             p.review_reason,
             p.created_at
      FROM prescriptions p
      ${userId != null ? 'WHERE p.id = ? AND p.user_id = ?' : 'WHERE p.id = ?'}
      ''',
      userId != null ? [id, userId] : [id],
    );
    if (result.isEmpty) return null;

    final row = result.firstRow!;
    final items = await _itemsOf(id);

    return PrescriptionDetail(
      id: row['id'] as int,
      userId: row['user_id'] as int,
      status: PrescriptionStatus.fromValue(row['status'] as String?),
      imageUrl: row['image_url'] as String?,
      errorMessage: row['error_message'] as String?,
      createdAt: row['created_at']?.toString() ?? '',
      items: items,
      reviewStatus: row['review_status'] as String? ?? 'PENDING_REVIEW',
      contentVersion: (row['content_version'] as num?)?.toInt() ?? 1,
      reviewedVersion: (row['reviewed_version'] as num?)?.toInt(),
      reviewReason: row['review_reason'] as String?,
    );
  }

  Future<List<PrescriptionDetail>> listOf(int userId) async {
    final result = await _db.query(
      'SELECT id FROM prescriptions WHERE user_id = ? ORDER BY created_at DESC',
      [userId],
    );

    final details = <PrescriptionDetail>[];
    for (final row in result.rowMaps) {
      final detail = await findById(row['id'] as int, userId: userId);
      if (detail != null) details.add(detail);
    }
    return details;
  }

  /// Danh sách đơn thuốc cho admin (mục 57 – xem kết quả scan).
  Future<List<PrescriptionDetail>> listAll({
    String? status,
    int limit = 50,
  }) async {
    final result = await _db.query(
      '''
      SELECT id FROM prescriptions
      ${status != null ? 'WHERE status = ?' : ''}
      ORDER BY created_at DESC
      LIMIT ?
      ''',
      status != null ? [status, limit] : [limit],
    );

    final details = <PrescriptionDetail>[];
    for (final row in result.rowMaps) {
      final detail = await findById(row['id'] as int);
      if (detail != null) details.add(detail);
    }
    return details;
  }

  Future<List<PrescriptionItemResult>> _itemsOf(int prescriptionId) async {
    final result = await _db.query(
      '''
      SELECT pi.id, pi.detected_name, pi.detected_quantity,
             pi.confirmed_quantity, pi.status, pi.medicine_id, pi.match_score,
             pi.raw_text, pi.detected_strength, pi.detected_unit,
             pi.detected_form, pi.bbox_json, pi.warnings_json,
             m.name AS medicine_name, m.price, m.unit, m.image_url,
             m.sale_classification, m.online_sale_allowed,
             COALESCE(i.quantity, 0) AS stock
      FROM prescription_items pi
      LEFT JOIN medicines m ON m.id = pi.medicine_id
      LEFT JOIN inventory i ON i.medicine_id = m.id
      WHERE pi.prescription_id = ?
      ORDER BY pi.id ASC
      ''',
      [prescriptionId],
    );

    final items = <PrescriptionItemResult>[];
    for (final row in result.rowMaps) {
      final map = row;
      final detectedName = map['detected_name'] as String;

      final item = PrescriptionItemResult(
        id: map['id'] as int,
        detectedName: detectedName,
        detectedQuantity: (map['detected_quantity'] as num?)?.toInt(),
        confirmedQuantity: map['confirmed_quantity'] as int?,
        status: PrescriptionItemStatus.fromValue(map['status'] as String?),
        medicineId: map['medicine_id'] as int?,
        medicineName: map['medicine_name'] as String?,
        price: (map['price'] as num?)?.toDouble(),
        stock: (map['stock'] as int?) ?? 0,
        unit: map['unit'] as String?,
        imageUrl: map['image_url'] as String?,
        matchScore: (map['match_score'] as num?)?.toDouble(),
        rawText: map['raw_text'] as String?,
        detectedStrength: map['detected_strength'] as String?,
        detectedUnit: map['detected_unit'] as String?,
        detectedForm: map['detected_form'] as String?,
        bbox: map['bbox_json'] == null
            ? null
            : jsonDecode(map['bbox_json'].toString()) as List,
        warnings: map['warnings_json'] == null
            ? const []
            : List<String>.from(
                jsonDecode(map['warnings_json'].toString()) as List,
              ),
        saleClassification:
            (map['sale_classification'] as String?) ?? 'UNKNOWN',
        onlineSaleAllowed:
            ((map['online_sale_allowed'] as num?)?.toInt() ?? 0) == 1,
      );

      // Dòng chưa khớp được -> gợi ý sản phẩm tương tự cho user chọn
      // (mục 12: "Sản phẩm tương tự").
      if (item.isMatched || item.isRejected) {
        items.add(item);
        continue;
      }

      final match = await _matchMedicine(detectedName);
      items.add(
        PrescriptionItemResult(
          id: item.id,
          detectedName: item.detectedName,
          detectedQuantity: item.detectedQuantity,
          confirmedQuantity: item.confirmedQuantity,
          status: item.status,
          medicineId: item.medicineId,
          medicineName: item.medicineName,
          price: item.price,
          stock: item.stock,
          unit: item.unit,
          imageUrl: item.imageUrl,
          matchScore: item.matchScore,
          rawText: item.rawText,
          detectedStrength: item.detectedStrength,
          detectedUnit: item.detectedUnit,
          detectedForm: item.detectedForm,
          bbox: item.bbox,
          warnings: item.warnings,
          saleClassification: item.saleClassification,
          onlineSaleAllowed: item.onlineSaleAllowed,
          suggestions: [
            if (match.candidate != null) match.candidate!,
            ...match.alternatives,
          ],
        ),
      );
    }
    return items;
  }

  /// Bước 10 (mục 54): user chỉnh sửa / chọn thuốc / bỏ thuốc, rồi xác nhận.
  ///
  /// `items` là danh sách user gửi lên sau khi xem màn hình xác nhận.
  /// Ngay cả match_score = 1.0 vẫn phải qua bước này (mục 48).
  Future<PrescriptionDetail> confirm({
    required int prescriptionId,
    required int userId,
    required List<ConfirmItemInput> items,
  }) async {
    if (items.map((item) => item.itemId).toSet().length != items.length) {
      throw AppException.badRequest(
        'Dòng xác nhận bị trùng',
        code: 'DUPLICATE_ITEM',
      );
    }
    await _db.transaction((tx) async {
      final prescriptions = await tx.query(
        'SELECT status, review_status FROM prescriptions WHERE id = ? AND user_id = ? FOR UPDATE',
        [prescriptionId, userId],
      );
      if (prescriptions.isEmpty) {
        throw AppException.notFound('Không tìm thấy đơn thuốc');
      }
      final status = PrescriptionStatus.fromValue(
        prescriptions.first['status'] as String?,
      );
      final clarifying = status == PrescriptionStatus.confirmed &&
          const ['NEEDS_CLARIFICATION', 'REJECTED']
              .contains(prescriptions.first['review_status']);
      if (status != PrescriptionStatus.processed && !clarifying) {
        throw AppException.conflict(
          'Đơn thuốc chưa sẵn sàng xác nhận',
          code: 'INVALID_PRESCRIPTION_STATUS',
        );
      }
      final ownedItems = await tx.query(
        '''SELECT id, detected_name, detected_strength, detected_unit,
                  detected_form FROM prescription_items
           WHERE prescription_id = ? FOR UPDATE''',
        [prescriptionId],
      );
      final sourceById = {
        for (final row in ownedItems.rowMaps) row['id'] as int: row,
      };
      final ownedIds = ownedItems.rowMaps
          .map((row) => row['id'] as int)
          .toSet();
      final submittedIds = items.map((item) => item.itemId).toSet();
      if (ownedIds.isEmpty ||
          ownedIds.length != submittedIds.length ||
          !ownedIds.containsAll(submittedIds)) {
        throw AppException.badRequest(
          'Danh sách dòng xác nhận không thuộc đơn thuốc hoặc chưa đầy đủ',
          code: 'INVALID_CONFIRMATION_ITEMS',
        );
      }
      for (final input in items) {
        if (input.medicineId == null) {
          await tx.query(
            'UPDATE prescription_items SET status = ?, medicine_id = NULL, confirmed_quantity = NULL WHERE id = ? AND prescription_id = ?',
            [
              PrescriptionItemStatus.rejected.value,
              input.itemId,
              prescriptionId,
            ],
          );
          continue;
        }
        if (input.quantity <= 0) {
          throw AppException.badRequest('Số lượng phải lớn hơn 0');
        }
        final medicine = await tx.query(
          'SELECT id, name, dosage, unit, dosage_form, is_active FROM medicines WHERE id = ?',
          [input.medicineId],
        );
        if (medicine.isEmpty) {
          throw AppException.notFound('Sản phẩm không tồn tại');
        }
        if (((medicine.first['is_active'] as int?) ?? 1) != 1) {
          throw AppException.badRequest(
            'Sản phẩm đã ngừng kinh doanh',
            code: 'MEDICINE_INACTIVE',
          );
        }
        final source = sourceById[input.itemId]!;
        final product = medicine.first;
        final sourceName = (source['detected_name'] ?? '').toString().trim();
        if (sourceName.isEmpty ||
            _matcher.score(sourceName, (product['name'] ?? '').toString()) <
                0.70) {
          throw AppException.conflict(
            'Sản phẩm được chọn không khớp tên thuốc trên đơn',
            code: 'MEDICINE_IDENTITY_MISMATCH',
          );
        }
        for (final pair in [
          (source['detected_strength'], product['dosage']),
          (source['detected_unit'], product['unit']),
          (source['detected_form'], product['dosage_form']),
        ]) {
          final detected = pair.$1?.toString().trim();
          if (detected != null &&
              detected.isNotEmpty &&
              _matcher.normalize(detected) !=
                  _matcher.normalize(pair.$2?.toString() ?? '')) {
            throw AppException.conflict(
              'Hàm lượng, dạng bào chế hoặc đơn vị không khớp',
              code: 'MEDICINE_DETAILS_MISMATCH',
            );
          }
        }
        await tx.query(
          'UPDATE prescription_items SET medicine_id = ?, confirmed_quantity = ?, status = ? WHERE id = ? AND prescription_id = ?',
          [
            input.medicineId,
            input.quantity,
            PrescriptionItemStatus.confirmed.value,
            input.itemId,
            prescriptionId,
          ],
        );
      }
      await tx.query(
        '''UPDATE prescriptions SET status = ?,
           review_status = 'PENDING_REVIEW', content_version = content_version + 1,
           reviewed_version = NULL, reviewed_by = NULL, reviewed_at = NULL,
           review_reason = NULL WHERE id = ? AND user_id = ?''',
        [PrescriptionStatus.confirmed.value, prescriptionId, userId],
      );
      if (clarifying) {
        final orderRows = await tx.query(
          'SELECT id, status FROM orders WHERE prescription_id = ? AND user_id = ? FOR UPDATE',
          [prescriptionId, userId],
        );
        if (orderRows.isNotEmpty) {
          final order = orderRows.first;
          if (order['status'] != 'DRAFT') {
            throw AppException.conflict(
              'Đơn mua đã đổi trạng thái, không thể sửa lựa chọn',
              code: 'ORDER_NOT_EDITABLE',
            );
          }
          final lines = await tx.query(
            '''SELECT pi.medicine_id, pi.confirmed_quantity, m.name,
                      m.price, m.unit, m.sale_classification, m.is_active,
                      COALESCE(i.quantity, 0) AS stock
               FROM prescription_items pi
               JOIN medicines m ON m.id = pi.medicine_id
               LEFT JOIN inventory i ON i.medicine_id = m.id
               WHERE pi.prescription_id = ? AND pi.status = 'CONFIRMED' ''',
            [prescriptionId],
          );
          if (lines.isEmpty) {
            throw AppException.conflict('Đơn mua không thể rỗng', code: 'EMPTY_ORDER');
          }
          var total = 0.0;
          for (final line in lines.rowMaps) {
            final qty = (line['confirmed_quantity'] as num?)?.toInt() ?? 0;
            final stock = (line['stock'] as num?)?.toInt() ?? 0;
            if (qty <= 0 || qty > stock || line['is_active'] != 1) {
              throw AppException.unprocessable(
                'Thuốc không đủ tồn hoặc đã ngừng bán',
                code: 'INSUFFICIENT_STOCK',
              );
            }
            total += qty * (line['price'] as num).toDouble();
          }
          await tx.query('DELETE FROM order_items WHERE order_id = ?', [order['id']]);
          for (final line in lines.rowMaps) {
            final qty = (line['confirmed_quantity'] as num).toInt();
            final price = (line['price'] as num).toDouble();
            await tx.query(
              '''INSERT INTO order_items
                 (order_id, medicine_id, medicine_name, quantity,
                  unit_price, total_price, unit_snapshot, classification_snapshot)
                 VALUES (?, ?, ?, ?, ?, ?, ?, ?)''',
              [order['id'], line['medicine_id'], line['name'], qty,
               price, qty * price, line['unit'], line['sale_classification']],
            );
          }
          await tx.query(
            'UPDATE orders SET total_amount = ? WHERE id = ?',
            [total, order['id']],
          );
        }
      }
    });

    final updated = await findById(prescriptionId, userId: userId);
    return updated!;
  }

  Future<PrescriptionDetail> review({
    required int prescriptionId,
    required int pharmacistId,
    required int contentVersion,
    required String decision,
    String? reason,
  }) async {
    if (!const [
      'APPROVED',
      'REJECTED',
      'NEEDS_CLARIFICATION',
    ].contains(decision)) {
      throw AppException.badRequest(
        'Quyết định không hợp lệ',
        code: 'INVALID_REVIEW_DECISION',
      );
    }
    if (decision != 'APPROVED' && (reason == null || reason.trim().isEmpty)) {
      throw AppException.badRequest(
        'Cần ghi lý do',
        code: 'REVIEW_REASON_REQUIRED',
      );
    }
    await _db.transaction((tx) async {
      final result = await tx.query(
        'SELECT status, review_status, content_version, image_url FROM prescriptions WHERE id = ? FOR UPDATE',
        [prescriptionId],
      );
      if (result.isEmpty)
        throw AppException.notFound('Không tìm thấy đơn thuốc');
      final row = result.first;
      if (row['status'] != 'CONFIRMED') {
        throw AppException.conflict(
          'Đơn thuốc chưa được xác nhận',
          code: 'INVALID_PRESCRIPTION_STATUS',
        );
      }
      final version = (row['content_version'] as num?)?.toInt();
      if (version != contentVersion) {
        throw AppException.conflict(
          'Nội dung đơn thuốc đã thay đổi',
          code: 'REVIEW_VERSION_MISMATCH',
        );
      }
      if (row['review_status'] == 'APPROVED') {
        throw AppException.conflict(
          'Đơn thuốc đã được duyệt',
          code: 'ALREADY_REVIEWED',
        );
      }
      if (decision == 'APPROVED') {
        final image = row['image_url'] as String?;
        if (image == null || image.isEmpty ||
            !await File(_resolveLocalPath(image)).exists()) {
          throw AppException.conflict(
            'Không có ảnh gốc để dược sĩ đối chiếu',
            code: 'PRESCRIPTION_IMAGE_REQUIRED',
          );
        }
        final items = await tx.query(
          '''SELECT pi.id, pi.confirmed_quantity, m.is_active,
                    m.sale_classification
             FROM prescription_items pi
             LEFT JOIN medicines m ON m.id = pi.medicine_id
             WHERE pi.prescription_id = ? AND pi.status = 'CONFIRMED' ''',
          [prescriptionId],
        );
        if (items.isEmpty ||
            items.rowMaps.any(
              (item) =>
                  (item['confirmed_quantity'] as num? ?? 0) <= 0 ||
                  item['is_active'] != 1 ||
                  item['sale_classification'] == null ||
                  item['sale_classification'] == 'UNKNOWN',
            )) {
          throw AppException.conflict(
            'Dòng thuốc chưa đủ điều kiện để duyệt',
            code: 'REVIEW_ITEMS_INVALID',
          );
        }
      }
      await tx.query(
        '''UPDATE prescriptions SET review_status = ?, reviewed_version = ?,
           reviewed_by = ?, reviewed_at = NOW(), review_reason = ? WHERE id = ?''',
        [
          decision,
          decision == 'APPROVED' ? contentVersion : null,
          pharmacistId,
          reason,
          prescriptionId,
        ],
      );
      await tx.query(
        '''INSERT INTO prescription_review_audit
           (prescription_id, content_version, actor_user_id, actor_role, decision, reason)
           VALUES (?, ?, ?, 'PHARMACIST', ?, ?)''',
        [prescriptionId, contentVersion, pharmacistId, decision, reason],
      );
    });
    return (await findById(prescriptionId))!;
  }

  Future<void> delete(int prescriptionId, int userId) async {
    await _db.query(
      'DELETE FROM prescriptions WHERE id = ? AND user_id = ?',
      [prescriptionId, userId],
    );
  }

  /// Chuyển `image_url` đã lưu (đường dẫn tương đối) thành đường dẫn tuyệt đối.
  String _resolveLocalPath(String imageUrl) {
    if (imageUrl.startsWith('/')) return imageUrl;
    if (imageUrl.startsWith('http://') || imageUrl.startsWith('https://')) {
      return imageUrl;
    }
    final base = Directory.current.path;
    return '$base/$imageUrl';
  }

  /// Cắt phần liều/dosage ra khỏi chuỗi để tìm hoạt chất.
  String _extractGeneric(String detected) {
    // Chuẩn hoá trước, không thì "Paracetamol500mg" là MỘT token duy nhất vì
    // OCR dính chữ, bị bộ lọc đơn vị liều loại sạch và còn rỗng — thuốc có
    // thật trong danh mục cũng không tìm được.
    final tokens = _matcher.normalize(detected).split(RegExp(r'\s+'));
    final filtered = tokens.where((t) {
      final lower = t.toLowerCase();
      return !lower.endsWith('mg') &&
          !lower.endsWith('g') &&
          !lower.endsWith('ml') &&
          !lower.endsWith('iu') &&
          !lower.endsWith('mcg') &&
          !lower.endsWith('mcg/ml');
    });
    return filtered.join(' ').trim();
  }

  /// So liều: nếu cả hai có cùng đơn vị và cùng giá trị -> điểm 1.
  double _dosageScore(String detected, String? dosage) {
    if (dosage == null || dosage.isEmpty) return 0;
    final detectedDosage = _matcher.normalize(detected);
    final dbDosage = _matcher.normalize(dosage);

    if (detectedDosage.contains(dbDosage)) return 1.0;
    if (dbDosage.contains(detectedDosage) && detectedDosage.isNotEmpty) {
      return 1.0;
    }
    // Cùng số nhưng khác đơn vị -> 0.6, cùng đơn vị nhưng khác số -> 0.3.
    final detectedNumbers = RegExp(
      r'(\d+(?:\.\d+)?)',
    ).allMatches(detectedDosage).map((m) => m.group(1)!).toSet();
    final dbNumbers = RegExp(
      r'(\d+(?:\.\d+)?)',
    ).allMatches(dbDosage).map((m) => m.group(1)!).toSet();
    if (detectedNumbers.intersection(dbNumbers).isNotEmpty) return 0.6;
    return 0;
  }
}

/// Kết quả matching cho một tên AI đọc được.
class MatchResult {
  const MatchResult({
    required this.status,
    this.candidate,
    this.alternatives = const [],
  });

  final MatchCandidate? candidate;
  final MatchStatus status;
  final List<MatchCandidate> alternatives;
}

/// Input xác nhận của người dùng cho một dòng đơn thuốc (mục 12).
class ConfirmItemInput {
  const ConfirmItemInput({
    required this.itemId,
    required this.quantity,
    this.medicineId,
  });

  final int itemId;

  /// null nghĩa là user bỏ dòng này.
  final int? medicineId;
  final int quantity;
}
