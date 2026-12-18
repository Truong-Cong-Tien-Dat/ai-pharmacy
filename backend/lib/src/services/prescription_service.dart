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
import '../utils/text_normalizer.dart';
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
    this.unitMismatch = false,
    this.unitWarning,
    this.suggestionNotice,
    this.packagingSpec,
    this.unitsPerPack,
    this.blistersPerPack,
    this.suggestedConvertedQuantity,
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
  final bool unitMismatch;
  final String? unitWarning;
  final String? suggestionNotice;
  final String? packagingSpec;
  final int? unitsPerPack;
  final int? blistersPerPack;
  final int? suggestedConvertedQuantity;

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
    'unit_mismatch': unitMismatch,
    'unit_warning': unitWarning,
    'suggestion_notice': suggestionNotice,
    'packaging_spec': packagingSpec,
    'units_per_pack': unitsPerPack,
    'blisters_per_pack': blistersPerPack,
    'suggested_converted_quantity': suggestedConvertedQuantity,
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

  /// Số dòng đã có thuốc khớp trong kho (bao gồm cả dòng khớp trực tiếp nhưng
  /// lệch đơn vị tính đang chờ người dùng bấm xác nhận quy đổi).
  int get inStockCount => items
      .where(
        (i) =>
            !i.isRejected &&
            ((i.isMatched && !i.exceedsStock) ||
                (i.status == PrescriptionItemStatus.partialMatch &&
                    i.suggestions.any(
                      (s) =>
                          s.matchType != 'SAME_INGREDIENT' &&
                          s.matchType != 'PARTIAL_INGREDIENT' &&
                          s.stock > 0,
                    ))),
      )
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
    'in_stock_count': inStockCount,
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

    final filteredMedicines = filterNonMedicineDetections(result.medicines);
    if (filteredMedicines.isEmpty) {
      await _markFailed(
        prescriptionId,
        'AI không nhận diện được thuốc nào trong ảnh. '
        'Vui lòng chụp rõ, chính giữa khung hình.',
      );
      return;
    }

    // Bước 5-8: đối chiếu kho, khử trùng dòng trùng do box YOLO nghiêng/chồng, rồi lưu DB.
    final prepared = <({
      AiDetectedMedicine detected,
      String cleanName,
      int? effectiveQuantity,
      String? effectiveUnit,
      List<String> effectiveWarnings,
      MatchResult match,
      PrescriptionItemStatus itemStatus,
      int? assignedMedicineId,
      int? primaryMedicineId,
      String? itemNumber,
      int richnessScore,
    })>[];

    for (final detected in filteredMedicines) {
      final trailing = _matcher.extractTrailingQuantityAndUnit(detected.name);
      final cleanName = trailing.cleanName.isNotEmpty
          ? trailing.cleanName
          : detected.name;
      final effectiveQuantity = detected.quantity ?? trailing.quantity;
      final effectiveUnit = (detected.unit?.trim().isNotEmpty ?? false)
          ? detected.unit
          : trailing.unit;
      final effectiveWarnings =
          detected.quantity == null && effectiveQuantity != null
              ? detected.warnings
                  .where((w) => w != 'QUANTITY_UNCERTAIN')
                  .toList(growable: false)
              : detected.warnings;
      final match = cleanName.isEmpty
          ? const MatchResult(status: MatchStatus.notFound)
          : await _matchMedicine(
              cleanName,
              strength: detected.strength,
              unit: effectiveUnit,
              dosageForm: detected.dosageForm,
              detectedQuantity: effectiveQuantity,
            );
      final hasUnitMismatch = match.candidate?.unitMismatch == true;
      final itemStatus = match.candidate == null
          ? PrescriptionItemStatus.notFound
          : hasUnitMismatch
              ? PrescriptionItemStatus.partialMatch
              : PrescriptionItemStatus.fromMatchValue(match.status.value);
      final assignedMedicineId =
          hasUnitMismatch ? null : match.candidate?.medicineId;

      final primaryMedicineId = match.candidate?.medicineId ??
          (match.alternatives.isNotEmpty &&
                  match.alternatives.first.matchType == 'SAME_INGREDIENT'
              ? match.alternatives.first.medicineId
              : null);

      final itemNumber = _extractLeadingItemNumber(detected.rawText) ??
          _extractLeadingItemNumber(detected.name);
      final richnessScore = _scoreScanEntryRichness(
        cleanName: cleanName,
        strength: detected.strength,
        effectiveQuantity: effectiveQuantity,
        effectiveUnit: effectiveUnit,
        match: match,
      );

      final entry = (
        detected: detected,
        cleanName: cleanName,
        effectiveQuantity: effectiveQuantity,
        effectiveUnit: effectiveUnit,
        effectiveWarnings: effectiveWarnings,
        match: match,
        itemStatus: itemStatus,
        assignedMedicineId: assignedMedicineId,
        primaryMedicineId: primaryMedicineId,
        itemNumber: itemNumber,
        richnessScore: richnessScore,
      );

      final dupIdx = prepared.indexWhere(
        (existing) => _areDuplicateScanEntries(
          nameA: existing.cleanName,
          itemNumberA: existing.itemNumber,
          medicineIdA: existing.primaryMedicineId,
          bboxA: existing.detected.bbox,
          nameB: entry.cleanName,
          itemNumberB: entry.itemNumber,
          medicineIdB: entry.primaryMedicineId,
          bboxB: entry.detected.bbox,
        ),
      );
      if (dupIdx >= 0) {
        if (entry.richnessScore > prepared[dupIdx].richnessScore) {
          prepared[dupIdx] = entry;
        }
      } else {
        prepared.add(entry);
      }
    }

    for (final entry in prepared) {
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
          entry.cleanName,
          entry.effectiveQuantity,
          entry.assignedMedicineId,
          entry.match.candidate?.score,
          null,
          entry.itemStatus.value,
          entry.detected.strength,
          entry.effectiveUnit,
          entry.detected.dosageForm,
          entry.detected.rawText,
          entry.detected.bbox == null ? null : jsonEncode(entry.detected.bbox),
          jsonEncode(entry.effectiveWarnings),
          entry.itemStatus.value,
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

  /// Bước 6-7 (mục 54): tìm ứng viên SQL chịu nhiễu OCR, chấm điểm trực tiếp,
  /// kiểm tra lệch nhóm đơn vị và gợi ý tương tự theo thành phần hoạt chất.
  Future<MatchResult> _matchMedicine(
    String detectedName, {
    String? strength,
    String? unit,
    String? dosageForm,
    int? detectedQuantity,
    SqlExecutor? executor,
  }) async {
    final trailing = _matcher.extractTrailingQuantityAndUnit(detectedName);
    final effectiveName =
        trailing.cleanName.isNotEmpty ? trailing.cleanName : detectedName;
    final effectiveQuantity = detectedQuantity ?? trailing.quantity;
    final effectiveUnit =
        (unit?.trim().isNotEmpty ?? false) ? unit : trailing.unit;
    final rows = await _loadCandidates(effectiveName, executor: executor);
    return rankCandidates(
      effectiveName,
      rows,
      strength: strength,
      unit: effectiveUnit,
      dosageForm: dosageForm,
      detectedQuantity: effectiveQuantity,
    );
  }

  Future<List<Map<String, dynamic>>> _loadCandidates(
    String detectedName, {
    SqlExecutor? executor,
  }) async {
    final exec = executor ?? _db;
    const baseSelect = '''
      SELECT m.id, m.name, m.generic_name, m.brand_name, m.dosage,
             m.unit, m.packaging_spec, m.units_per_pack, m.blisters_per_pack,
             m.dosage_form, m.sale_classification, m.online_sale_allowed,
             m.price, COALESCE(i.quantity, 0) AS stock
      FROM medicines m
      LEFT JOIN inventory i ON i.medicine_id = m.id
      WHERE m.is_active = 1
    ''';

    final countResult = await exec.query(
      'SELECT COUNT(*) AS total FROM medicines WHERE is_active = 1',
    );
    final totalActive =
        (countResult.firstRow?['total'] as num?)?.toInt() ?? 0;

    // Nếu danh mục nhỏ (<= 500 thuốc đang bán), lấy toàn bộ để tránh rớt ứng viên
    // khi OCR đọc nhầm ký tự (+ thành %) hoặc dùng tên hoạt chất tiếng Anh/Việt.
    if (totalActive > 0 && totalActive <= 500) {
      final allResult = await exec.query('$baseSelect ORDER BY m.id ASC');
      return allResult.rowMaps.toList();
    }

    final terms = _matcher.expandSearchTerms(detectedName);
    if (terms.isEmpty) return const [];

    final limitedTerms = terms.take(10).toList();
    final whereClauses = <String>[];
    final params = <Object?>[];
    for (final term in limitedTerms) {
      final pattern = '%$term%';
      whereClauses.add(
        '(m.search_key LIKE ? OR LOWER(m.name) LIKE ? '
        'OR LOWER(m.generic_name) LIKE ? OR LOWER(m.brand_name) LIKE ?)',
      );
      params.addAll([pattern, pattern, pattern, pattern]);
    }

    final keywordResult = await exec.query(
      '''
      $baseSelect
        AND (${whereClauses.join(' OR ')})
      LIMIT 200
      ''',
      params,
    );
    return keywordResult.rowMaps.toList();
  }

  /// Chấm điểm danh sách thuốc ứng viên cho một dòng thuốc trên đơn (thuần tính toán).
  MatchResult rankCandidates(
    String detectedName,
    List<Map<String, dynamic>> rows, {
    String? strength,
    String? unit,
    String? dosageForm,
    int? detectedQuantity,
  }) {
    const candidateLimit = 5;
    final trailing = _matcher.extractTrailingQuantityAndUnit(detectedName);
    final effectiveName =
        trailing.cleanName.isNotEmpty ? trailing.cleanName : detectedName;
    final effectiveQuantity = detectedQuantity ?? trailing.quantity;
    final effectiveUnit =
        (unit?.trim().isNotEmpty ?? false) ? unit : trailing.unit;
    if (rows.isEmpty || effectiveName.trim().isEmpty) {
      return const MatchResult(status: MatchStatus.notFound);
    }

    final queryIngredients = _matcher.extractIngredients(effectiveName);
    final directScored = <MatchCandidate>[];
    final ingredientMatches =
        <({MatchCandidate candidate, IngredientComparison comp})>[];

    final normStrength = strength != null && strength.trim().isNotEmpty
        ? _matcher.normalize(strength)
        : '';
    final normForm = dosageForm != null && dosageForm.trim().isNotEmpty
        ? _matcher.normalize(dosageForm)
        : '';

    for (final row in rows) {
      final medicineId = row['id'] as int;
      final name = row['name'] as String;
      final generic = row['generic_name'] as String?;
      final brand = row['brand_name'] as String?;
      final dosage = row['dosage'] as String?;
      final dbUnit = row['unit'] as String?;
      final packagingSpec = row['packaging_spec'] as String?;
      final unitsPerPack = (row['units_per_pack'] as num?)?.toInt();
      final blistersPerPack = (row['blisters_per_pack'] as num?)?.toInt();
      final dbForm = row['dosage_form'] as String?;
      final price = (row['price'] as num?)?.toDouble() ?? 0;
      final stock = (row['stock'] as int?) ?? 0;
      final saleClassification =
          (row['sale_classification'] as String?) ?? 'UNKNOWN';
      final onlineSaleAllowed =
          ((row['online_sale_allowed'] as num?)?.toInt() ?? 0) == 1;

      final candidateGenericIngs = _matcher.extractIngredients(generic);
      final candidateIngredients = candidateGenericIngs.isNotEmpty
          ? candidateGenericIngs
          : _matcher.extractIngredients(name);
      final ingredientComp = _matcher.compareIngredients(
        queryIngredients,
        candidateIngredients,
      );

      final unitMismatch = _matcher.isUnitMismatch(effectiveUnit, dbUnit);
      final unitWarning = unitMismatch
          ? _matcher.buildUnitMismatchWarning(effectiveUnit!, dbUnit!)
          : null;
      final suggestedConvertedQuantity = unitMismatch
          ? _matcher.computeSuggestedConvertedQuantity(
              detectedQuantity: effectiveQuantity,
              detectedUnit: effectiveUnit,
              dbUnit: dbUnit,
              unitsPerPack: unitsPerPack,
              blistersPerPack: blistersPerPack,
            )
          : null;

      final nameScore = _matcher.score(effectiveName, name);
      var genericScore = _matcher.genericScore(effectiveName, generic);
      if (ingredientComp != null) {
        final ingScore = ingredientComp.isSame ? 1.0 : ingredientComp.ratio;
        if (ingScore > genericScore) genericScore = ingScore;
      }
      final brandScore = _matcher.brandScore(effectiveName, brand);
      final dosageScore = _dosageScore(
        normStrength.isNotEmpty ? '$effectiveName $strength' : effectiveName,
        dosage,
      );

      final weighted =
          (genericScore * 0.35) +
          (nameScore * 0.30) +
          (dosageScore * 0.20) +
          (brandScore * 0.15);
      // Khi tên thuốc trên đơn khớp trực tiếp tốt (>= 0.85), ưu tiên nameScore
      // để không bị hạ điểm do khác ngôn ngữ tên hoạt chất/hãng.
      var total =
          nameScore >= 0.85 && nameScore > weighted ? nameScore : weighted;

      // Ngăn thuốc thiếu hoạt chất (ví dụ đơn kê E+C+D nhưng kho chỉ có E+C)
      // bị auto-match qua substring check.
      if (ingredientComp != null &&
          !ingredientComp.isSame &&
          queryIngredients.length != candidateIngredients.length &&
          total >= kPartialMatchThreshold) {
        total = 0.65;
      }

      // Hàm lượng hoặc dạng bào chế khác rõ rệt -> hạ về ngưỡng cần user kiểm tra.
      if (normStrength.isNotEmpty) {
        final normDbDosage = _matcher.normalize(dosage ?? '');
        if (normDbDosage.isNotEmpty &&
            normStrength != normDbDosage &&
            !normDbDosage.contains(normStrength) &&
            !normStrength.contains(normDbDosage) &&
            total > 0.78) {
          total = 0.78;
        }
      }
      if (normForm.isNotEmpty) {
        final normDbForm = _matcher.normalize(dbForm ?? '');
        if (normDbForm.isNotEmpty &&
            normForm != normDbForm &&
            total > 0.84) {
          total = 0.84;
        }
      }

      final roundedDirect =
          double.parse(total.clamp(0.0, 1.0).toStringAsFixed(4));

      directScored.add(
        MatchCandidate(
          medicineId: medicineId,
          name: name,
          genericName: generic,
          brandName: brand,
          dosage: dosage,
          unit: dbUnit,
          packagingSpec: packagingSpec,
          unitsPerPack: unitsPerPack,
          blistersPerPack: blistersPerPack,
          score: roundedDirect,
          price: price,
          stock: stock,
          saleClassification: saleClassification,
          onlineSaleAllowed: onlineSaleAllowed,
          unitMismatch: unitMismatch,
          unitWarning: unitWarning,
          suggestedConvertedQuantity: suggestedConvertedQuantity,
        ),
      );

      if (ingredientComp != null) {
        ingredientMatches.add((
          comp: ingredientComp,
          candidate: MatchCandidate(
            medicineId: medicineId,
            name: name,
            genericName: generic,
            brandName: brand,
            dosage: dosage,
            unit: dbUnit,
            packagingSpec: packagingSpec,
            unitsPerPack: unitsPerPack,
            blistersPerPack: blistersPerPack,
            score: double.parse(
              ingredientComp.ratio.clamp(0.0, 1.0).toStringAsFixed(4),
            ),
            price: price,
            stock: stock,
            saleClassification: saleClassification,
            onlineSaleAllowed: onlineSaleAllowed,
            matchType: ingredientComp.matchType,
            matchLabel: ingredientComp.label,
            matchedIngredientsCount: ingredientComp.overlapCount,
            totalIngredientsCount: ingredientComp.unionCount,
            unitMismatch: unitMismatch,
            unitWarning: unitWarning,
            suggestedConvertedQuantity: suggestedConvertedQuantity,
            safetyNotice: kIngredientSafetyNotice,
          ),
        ));
      }
    }

    directScored.sort((a, b) => b.score.compareTo(a.score));
    ingredientMatches.sort((a, b) {
      if (a.comp.isSame != b.comp.isSame) {
        return a.comp.isSame ? -1 : 1;
      }
      final ratioCmp = b.comp.ratio.compareTo(a.comp.ratio);
      if (ratioCmp != 0) return ratioCmp;
      final overlapCmp = b.comp.overlapCount.compareTo(a.comp.overlapCount);
      if (overlapCmp != 0) return overlapCmp;
      final stockA = a.candidate.stock > 0 ? 1 : 0;
      final stockB = b.candidate.stock > 0 ? 1 : 0;
      if (stockA != stockB) return stockB - stockA;
      return b.candidate.score.compareTo(a.candidate.score);
    });

    final bestDirect = directScored.first;
    if (bestDirect.score >= kPartialMatchThreshold) {
      final alternatives = <MatchCandidate>[];
      final seenIds = <int>{bestDirect.medicineId};
      for (final candidate in directScored.skip(1)) {
        if (alternatives.length >= candidateLimit - 1) break;
        if (candidate.score < 0.45) continue;
        if (seenIds.add(candidate.medicineId)) {
          alternatives.add(candidate);
        }
      }
      for (final ing in ingredientMatches) {
        if (alternatives.length >= candidateLimit - 1) break;
        if (seenIds.add(ing.candidate.medicineId)) {
          alternatives.add(ing.candidate);
        }
      }
      final status = bestDirect.unitMismatch
          ? MatchStatus.partialMatch
          : _matcher.classify(bestDirect.score);
      return MatchResult(
        candidate: bestDirect,
        status: status,
        alternatives: alternatives,
      );
    }

    if (ingredientMatches.isNotEmpty) {
      final suggestions = ingredientMatches
          .take(candidateLimit)
          .map((e) => e.candidate)
          .toList(growable: false);
      return MatchResult(
        status: MatchStatus.notFound,
        candidate: null,
        alternatives: suggestions,
      );
    }

    return const MatchResult(status: MatchStatus.notFound);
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
             m.packaging_spec, m.units_per_pack, m.blisters_per_pack,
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
        packagingSpec: map['packaging_spec'] as String?,
        unitsPerPack: (map['units_per_pack'] as num?)?.toInt(),
        blistersPerPack: (map['blisters_per_pack'] as num?)?.toInt(),
      );

      final itemUnitMismatch =
          item.medicineId != null &&
          _matcher.isUnitMismatch(item.detectedUnit, item.unit);
      final itemUnitWarning = itemUnitMismatch
          ? _matcher.buildUnitMismatchWarning(item.detectedUnit!, item.unit!)
          : null;
      final itemSuggestedConvertedQty = itemUnitMismatch
          ? _matcher.computeSuggestedConvertedQuantity(
              detectedQuantity: item.detectedQuantity,
              detectedUnit: item.detectedUnit,
              dbUnit: item.unit,
              unitsPerPack: item.unitsPerPack,
              blistersPerPack: item.blistersPerPack,
            )
          : null;

      // Dòng chưa khớp được -> gợi ý sản phẩm tương tự cho user chọn
      // (mục 12: "Sản phẩm tương tự").
      if (item.isMatched || item.isRejected) {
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
            unitMismatch: itemUnitMismatch,
            unitWarning: itemUnitWarning,
            packagingSpec: item.packagingSpec,
            unitsPerPack: item.unitsPerPack,
            blistersPerPack: item.blistersPerPack,
            suggestedConvertedQuantity: itemSuggestedConvertedQty,
          ),
        );
        continue;
      }

      final match = await _matchMedicine(
        detectedName,
        strength: item.detectedStrength,
        unit: item.detectedUnit,
        dosageForm: item.detectedForm,
        detectedQuantity: item.detectedQuantity,
      );
      final suggestions = <MatchCandidate>[
        if (match.candidate != null) match.candidate!,
        ...match.alternatives,
      ].take(5).toList(growable: false);
      final hasIngredientSuggestion = suggestions.any(
        (s) =>
            s.matchType == 'SAME_INGREDIENT' ||
            s.matchType == 'PARTIAL_INGREDIENT',
      );
      final effectiveUnitMismatch =
          itemUnitMismatch || (match.candidate?.unitMismatch == true);
      final effectiveUnitWarning =
          itemUnitWarning ?? match.candidate?.unitWarning;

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
          unitMismatch: effectiveUnitMismatch,
          unitWarning: effectiveUnitWarning,
          packagingSpec: item.packagingSpec ?? match.candidate?.packagingSpec,
          unitsPerPack: item.unitsPerPack ?? match.candidate?.unitsPerPack,
          blistersPerPack:
              item.blistersPerPack ?? match.candidate?.blistersPerPack,
          suggestedConvertedQuantity: itemSuggestedConvertedQty ??
              match.candidate?.suggestedConvertedQuantity,
          suggestionNotice: hasIngredientSuggestion
              ? kIngredientSafetyNotice
              : null,
          suggestions: suggestions,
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
        '''SELECT id, medicine_id, detected_name, detected_strength,
                  detected_unit, detected_form FROM prescription_items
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
          'SELECT id, name, generic_name, dosage, unit, dosage_form, is_active FROM medicines WHERE id = ?',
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
        final rawSourceName = (source['detected_name'] ?? '').toString().trim();
        final sourceName =
            _matcher.extractTrailingQuantityAndUnit(rawSourceName).cleanName;
        final existingMedicineId = source['medicine_id'] as int?;
        final nameMatches = sourceName.isNotEmpty &&
            _matcher.score(sourceName, (product['name'] ?? '').toString()) >=
                kPartialMatchThreshold;

        var allowed =
            existingMedicineId == input.medicineId || nameMatches;
        if (!allowed && sourceName.isNotEmpty) {
          final sourceIngredients = _matcher.extractIngredients(sourceName);
          final productGenericIngs = _matcher.extractIngredients(
            product['generic_name'] as String?,
          );
          final productIngredients = productGenericIngs.isNotEmpty
              ? productGenericIngs
              : _matcher.extractIngredients(
                  (product['name'] ?? '').toString(),
                );
          if (_matcher.compareIngredients(
                sourceIngredients,
                productIngredients,
              ) !=
              null) {
            allowed = true;
          }
        }
        if (!allowed && sourceName.isNotEmpty) {
          final match = await _matchMedicine(
            sourceName,
            strength: source['detected_strength']?.toString(),
            unit: source['detected_unit']?.toString(),
            dosageForm: source['detected_form']?.toString(),
            executor: tx,
          );
          final candidateIds = <int>{
            if (match.candidate != null) match.candidate!.medicineId,
            ...match.alternatives.map((c) => c.medicineId),
          };
          allowed = candidateIds.contains(input.medicineId);
        }
        if (!allowed) {
          throw AppException.conflict(
            'Sản phẩm được chọn không khớp tên thuốc hoặc hoạt chất trên đơn',
            code: 'MEDICINE_IDENTITY_MISMATCH',
          );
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

  static final RegExp _leadingItemNumberRe = RegExp(
    r'^\s*(\d{1,2})\s*[/\.\)]+\s*[A-Za-zÀ-ỹ]',
    unicode: true,
  );

  String? _extractLeadingItemNumber(String? text) {
    if (text == null || text.trim().isEmpty) return null;
    for (final line in text.split('\n')) {
      final match = _leadingItemNumberRe.firstMatch(line);
      if (match != null) return match.group(1);
    }
    return null;
  }

  int _scoreScanEntryRichness({
    required String cleanName,
    required String? strength,
    required int? effectiveQuantity,
    required String? effectiveUnit,
    required MatchResult match,
  }) {
    var score = 0;
    if (effectiveQuantity != null &&
        effectiveQuantity > 0 &&
        (effectiveUnit?.trim().isNotEmpty ?? false)) {
      score += 1000;
    } else if (effectiveQuantity != null && effectiveQuantity > 0) {
      score += 400;
    }
    if (strength != null && strength.trim().isNotEmpty) {
      score += 100;
    }
    score += ((match.candidate?.score ?? 0) * 100).round();
    if (_matcher.extractIngredients(cleanName).isNotEmpty) {
      score += 10;
    }
    score += (cleanName.length.clamp(0, 40) ~/ 4);
    return score;
  }

  bool _areDuplicateScanEntries({
    required String nameA,
    required String? itemNumberA,
    required int? medicineIdA,
    required List<int>? bboxA,
    required String nameB,
    required String? itemNumberB,
    required int? medicineIdB,
    required List<int>? bboxB,
  }) {
    if (itemNumberA != null && itemNumberB != null && itemNumberA == itemNumberB) {
      return true;
    }
    final nameSim = _matcher.score(nameA, nameB);
    final shareDrugToken = _shareDistinctDrugToken(nameA, nameB);
    final vOverlap = _bboxVerticalOverlap(bboxA, bboxB);

    if (medicineIdA != null &&
        medicineIdB != null &&
        medicineIdA == medicineIdB &&
        (nameSim >= 0.45 || shareDrugToken || vOverlap >= 0.20)) {
      return true;
    }
    if (vOverlap >= 0.55 && (nameSim >= 0.60 || shareDrugToken)) {
      return true;
    }
    return false;
  }

  bool _shareDistinctDrugToken(String a, String b) {
    final tokensA = _matcher
        .extractSearchKeywords(a)
        .where((t) => t.length >= 6)
        .toSet();
    final tokensB = _matcher
        .extractSearchKeywords(b)
        .where((t) => t.length >= 6)
        .toSet();
    return tokensA.intersection(tokensB).isNotEmpty;
  }

  double _bboxVerticalOverlap(List<int>? a, List<int>? b) {
    if (a == null || b == null || a.length < 4 || b.length < 4) return 0;
    final top = a[1] > b[1] ? a[1] : b[1];
    final bottom = a[3] < b[3] ? a[3] : b[3];
    if (bottom <= top) return 0;
    final hA = a[3] - a[1];
    final hB = b[3] - b[1];
    final minH = hA < hB ? hA : hB;
    if (minH <= 0) return 0;
    return (bottom - top) / minH;
  }

  static final RegExp _sectionStartAnchorRe = RegExp(
    r'\bth[u]?[o]?c\s*d[i]?eu\s*tr[il]?\b|\bthuoc\s*dieu\s*tri\b',
  );

  static final RegExp _sectionEndAnchorRe = RegExp(
    r'\b(?:loi\s*dan|kham\s*lai|bac\s*si\s*/\s*y\s*si|(?:bac|y)\s*si\s*kham|'
    r'vi\s*su\s*an\s*toan|tong\s*dai)\b',
  );

  static final RegExp _postMedFooterRe = RegExp(r'\b(?:bac|y)\s*si\b');

  static final RegExp _adminBlacklistRe = RegExp(
    r'(?:\b(?:'
    r'dia\s*chi|chan\s*doan|ho\s*ten|benh\s*nhan|cmnd|cccd|can\s*cuoc|'
    r'dien\s*thoai|gioi\s*tinh|can\s*nang|mau\s*so|ma\s*don|so\s*phieu|'
    r'benh\s*vien|loi\s*dan|kham\s*lai|bac\s*si|y\s*si|vi\s*su\s*an\s*toan|'
    r'tong\s*dai|thuoc\s*dieu\s*tri'
    r')\b|\btuoi\s*(?:[:\-]|\d{1,3}\b))',
  );

  static String _foldAdminText(String raw) =>
      foldVietnameseSearch(raw).replaceAll(RegExp(r'\s+'), ' ').trim();

  static double? _bboxCenterY(List<int>? bbox) {
    if (bbox == null || bbox.length < 4) return null;
    return (bbox[1] + bbox[3]) / 2.0;
  }

  /// Lọc bỏ phần thông tin hành chính/đầu đơn/chân trang và giới hạn vùng theo
  /// mốc tiêu đề 'Thuốc điều trị' -> chân trang ('Lời dặn', 'Khám lại', 'Bác sĩ', 'Tổng đài').
  List<AiDetectedMedicine> filterNonMedicineDetections(
    List<AiDetectedMedicine> detections,
  ) {
    if (detections.isEmpty) return const [];

    final indexed = detections.asMap().entries.toList(growable: false);
    final hasAllBoxes = indexed.every((e) => _bboxCenterY(e.value.bbox) != null);
    if (hasAllBoxes) {
      indexed.sort(
        (a, b) => _bboxCenterY(a.value.bbox)!.compareTo(_bboxCenterY(b.value.bbox)!),
      );
    }

    int startAfterPos = -1;
    for (var i = 0; i < indexed.length; i++) {
      final combined = _foldAdminText(
        '${indexed[i].value.name}\n${indexed[i].value.rawText ?? ''}',
      );
      if (_sectionStartAnchorRe.hasMatch(combined)) {
        startAfterPos = i;
        break;
      }
    }

    var endAtPos = indexed.length;
    var seenMedicine = false;
    for (var i = startAfterPos + 1; i < indexed.length; i++) {
      final item = indexed[i].value;
      final combined = _foldAdminText(
        '${item.name}\n${item.rawText ?? ''}',
      );
      if (_sectionEndAnchorRe.hasMatch(combined) ||
          (seenMedicine && _postMedFooterRe.hasMatch(combined))) {
        endAtPos = i;
        break;
      }
      if (!_isAdminDetection(item)) {
        seenMedicine = true;
      }
    }

    final kept = <AiDetectedMedicine>[];
    for (var i = startAfterPos + 1; i < endAtPos; i++) {
      final item = indexed[i].value;
      if (_isAdminDetection(item)) continue;
      kept.add(item);
    }
    return kept;
  }

  bool _isAdminDetection(AiDetectedMedicine item) {
    final foldedName = _foldAdminText(item.name);
    if (foldedName.isNotEmpty && _adminBlacklistRe.hasMatch(foldedName)) {
      return true;
    }
    final raw = item.rawText;
    if (raw != null && raw.trim().isNotEmpty) {
      final nonEmptyLines = raw
          .split('\n')
          .map(_foldAdminText)
          .where((ln) => ln.isNotEmpty)
          .toList(growable: false);
      if (nonEmptyLines.isNotEmpty &&
          nonEmptyLines.every(_adminBlacklistRe.hasMatch)) {
        return true;
      }
    }
    return false;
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
