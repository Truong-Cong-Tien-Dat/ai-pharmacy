/// Truy vấn thuốc & danh mục (mục 19, 20, 31, 32).
library;

import '../db/database.dart';
import '../models/models.dart';
import '../utils/response.dart';
import '../utils/text_normalizer.dart';

class MedicineRepository {
  const MedicineRepository(this._db);

  final Database _db;

  static const _selectColumns = '''
    m.id, m.category_id, m.name, m.generic_name, m.brand_name, m.dosage,
    m.unit, m.packaging_spec, m.units_per_pack, m.blisters_per_pack,
    m.description, m.price, m.image_url, m.is_active,
    m.sale_classification, m.dosage_form, m.online_sale_allowed,
    m.purchase_limit_enabled, m.max_purchase_quantity,
    m.purchase_limit_days, m.restriction_reason,
    COALESCE(i.quantity, 0) AS stock, c.name AS category_name
  ''';

  static const _fromJoin = '''
    FROM medicines m
    LEFT JOIN inventory i ON i.medicine_id = m.id
    LEFT JOIN medicine_categories c ON c.id = m.category_id
  ''';

  static String _normSql(String column) =>
      "REPLACE(LOWER(COALESCE($column, '')), 'đ', 'd')";

  ({
    String clause,
    List<Object?> params,
    String orderBy,
    List<Object?> orderParams,
  }) _buildSearchFilterAndOrder({
    String? search,
    int? categoryId,
    bool inStockOnly = false,
    bool activeOnly = true,
  }) {
    final where = <String>[];
    final params = <Object?>[];

    if (activeOnly) {
      where.add('m.is_active = 1');
    }
    if (categoryId != null) {
      where.add('m.category_id = ?');
      params.add(categoryId);
    }
    if (inStockOnly) {
      where.add('COALESCE(i.quantity, 0) > 0');
    }

    var orderBy = 'ORDER BY m.name ASC';
    var orderParams = const <Object?>[];

    if (search != null && search.trim().isNotEmpty) {
      final folded = foldVietnameseSearch(search);
      if (folded.isNotEmpty) {
        final escaped = escapeSqlLikePattern(folded);
        final prefix = '$escaped%';
        final contains = '%$escaped%';
        where.add(
          "(${_normSql('m.name')} LIKE ? ESCAPE '!' "
          "OR ${_normSql('m.search_key')} LIKE ? ESCAPE '!' "
          "OR ${_normSql('m.generic_name')} LIKE ? ESCAPE '!' "
          "OR ${_normSql('m.brand_name')} LIKE ? ESCAPE '!')",
        );
        params.addAll([contains, contains, contains, contains]);
        orderBy = '''
          ORDER BY
            CASE
              WHEN (${_normSql('m.name')} LIKE ? ESCAPE '!'
                    OR ${_normSql('m.search_key')} LIKE ? ESCAPE '!') THEN 0
              WHEN (${_normSql('m.name')} LIKE ? ESCAPE '!'
                    OR ${_normSql('m.search_key')} LIKE ? ESCAPE '!') THEN 1
              ELSE 2
            END,
            m.name ASC
        ''';
        orderParams = [prefix, prefix, contains, contains];
      }
    }

    return (
      clause: where.isEmpty
          ? ''
          : 'WHERE ${where.map((w) => '($w)').join(' AND ')}',
      params: params,
      orderBy: orderBy,
      orderParams: orderParams,
    );
  }

  /// Xếp hạng danh sách thuốc thuần Dart theo đúng chuẩn tìm kiếm không dấu:
  /// 0: name bắt đầu bằng từ khoá; 1: name chứa từ khoá;
  /// 2: khớp trong generic_name hoặc brand_name; cùng mức xếp theo name ASC.
  static List<Medicine> rankSearchMatches(
    String query,
    List<Medicine> candidates, {
    bool activeOnly = true,
    int? limit,
  }) {
    final normQuery = foldVietnameseSearch(query);
    if (normQuery.isEmpty) {
      final list = candidates.where((m) => !activeOnly || m.isActive).toList()
        ..sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      return limit != null && list.length > limit
          ? list.sublist(0, limit)
          : list;
    }

    final scored = <({int rank, Medicine medicine})>[];
    for (final medicine in candidates) {
      if (activeOnly && !medicine.isActive) continue;
      final normName = foldVietnameseSearch(medicine.name);
      final normGeneric = foldVietnameseSearch(medicine.genericName ?? '');
      final normBrand = foldVietnameseSearch(medicine.brandName ?? '');

      int? rank;
      if (normName.startsWith(normQuery)) {
        rank = 0;
      } else if (normName.contains(normQuery)) {
        rank = 1;
      } else if (normGeneric.contains(normQuery) ||
          normBrand.contains(normQuery)) {
        rank = 2;
      }
      if (rank != null) {
        scored.add((rank: rank, medicine: medicine));
      }
    }

    scored.sort((a, b) {
      final rankCmp = a.rank.compareTo(b.rank);
      if (rankCmp != 0) return rankCmp;
      return a.medicine.name
          .toLowerCase()
          .compareTo(b.medicine.name.toLowerCase());
    });

    final ranked = scored.map((e) => e.medicine).toList();
    if (limit != null && ranked.length > limit) {
      return ranked.sublist(0, limit);
    }
    return ranked;
  }

  /// Danh sách thuốc có phân trang + search + filter (mục 31).
  Future<({List<Medicine> items, int total})> list({
    String? search,
    int? categoryId,
    bool inStockOnly = false,
    bool activeOnly = true,
    int page = 1,
    int limit = 20,
  }) async {
    final filter = _buildSearchFilterAndOrder(
      search: search,
      categoryId: categoryId,
      inStockOnly: inStockOnly,
      activeOnly: activeOnly,
    );

    final countResult = await _db.query(
      'SELECT COUNT(*) AS total $_fromJoin ${filter.clause}',
      filter.params,
    );
    final total = (countResult.first['total'] as int?) ?? 0;

    final offset = (page - 1) * limit;
    final dataResult = await _db.query(
      'SELECT $_selectColumns $_fromJoin ${filter.clause} '
      '${filter.orderBy} LIMIT ? OFFSET ?',
      [...filter.params, ...filter.orderParams, limit, offset],
    );

    return (
      items: dataResult.rowMaps.map(Medicine.fromRow).toList(),
      total: total,
    );
  }

  Future<Medicine?> findById(int id, {bool activeOnly = false}) async {
    final result = await _db.query(
      'SELECT $_selectColumns $_fromJoin WHERE m.id = ?'
      '${activeOnly ? ' AND m.is_active = 1' : ''}',
      [id],
    );
    if (result.isEmpty) return null;
    return Medicine.fromRow(result.firstRow!);
  }

  /// Lấy nhiều thuốc theo danh sách id, giữ nguyên thứ tự truyền vào.
  Future<List<Medicine>> findByIds(List<int> ids) async {
    if (ids.isEmpty) return const [];
    final placeholders = List.filled(ids.length, '?').join(',');
    final result = await _db.query(
      'SELECT $_selectColumns $_fromJoin WHERE m.id IN ($placeholders)',
      ids,
    );
    final byId = <int, Medicine>{};
    for (final row in result.rowMaps) {
      final medicine = Medicine.fromRow(row);
      byId[medicine.id] = medicine;
    }
    return [
      for (final id in ids)
        if (byId[id] case final medicine?) medicine,
    ];
  }

  /// Tạo thuốc mới, kèm bản ghi tồn kho ban đầu.
  Future<Medicine> create({
    required int? categoryId,
    required String name,
    required String unit,
    required double price,
    required int stock,
    String? genericName,
    String? brandName,
    String? dosage,
    String? packagingSpec,
    int? unitsPerPack,
    int? blistersPerPack,
    String? description,
    String? imageUrl,
    String saleClassification = 'UNKNOWN',
    String? classificationSource,
    int? classifiedBy,
    String? dosageForm,
    bool onlineSaleAllowed = false,
    bool purchaseLimitEnabled = false,
    int? maxPurchaseQuantity,
    int? purchaseLimitDays,
    String? restrictionReason,
  }) async {
    final result = await _db.query(
      '''
      INSERT INTO medicines
        (category_id, name, generic_name, brand_name, dosage, unit,
         packaging_spec, units_per_pack, blisters_per_pack,
         description, price, image_url, is_active, search_key,
         sale_classification, classification_source, classified_by,
         classified_at, dosage_form, online_sale_allowed,
         purchase_limit_enabled, max_purchase_quantity,
         purchase_limit_days, restriction_reason)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?, ?, ?, ?,
              CASE WHEN ? IS NULL THEN NULL ELSE NOW() END, ?, ?, ?, ?, ?, ?)
      ''',
      [
        categoryId,
        name,
        genericName,
        brandName,
        dosage,
        unit,
        packagingSpec,
        unitsPerPack,
        blistersPerPack,
        description,
        price,
        imageUrl,
        foldVietnameseSearch(name),
        saleClassification,
        classificationSource,
        classifiedBy,
        classifiedBy,
        dosageForm,
        onlineSaleAllowed ? 1 : 0,
        purchaseLimitEnabled ? 1 : 0,
        maxPurchaseQuantity,
        purchaseLimitDays,
        restrictionReason,
      ],
    );

    final id = result.insertedId;
    // Tồn kho nằm ở bảng riêng (mục 20) -> tạo kèm luôn.
    await _db.query(
      'INSERT INTO inventory (medicine_id, quantity) VALUES (?, ?)',
      [id, stock],
    );

    final created = await findById(id);
    return created!;
  }

  Future<Medicine> update(
    int id, {
    int? categoryId,
    String? name,
    String? genericName,
    String? brandName,
    String? dosage,
    String? unit,
    String? packagingSpec,
    bool clearPackagingSpec = false,
    int? unitsPerPack,
    bool clearUnitsPerPack = false,
    int? blistersPerPack,
    bool clearBlistersPerPack = false,
    String? description,
    double? price,
    String? imageUrl,
    bool clearImageUrl = false,
    bool? isActive,
    String? saleClassification,
    String? classificationSource,
    int? classifiedBy,
    String? dosageForm,
    bool? onlineSaleAllowed,
    bool? purchaseLimitEnabled,
    int? maxPurchaseQuantity,
    int? purchaseLimitDays,
    String? restrictionReason,
    int? policyUpdatedBy,
  }) async {
    final fields = <String>[];
    final params = <Object?>[];

    void set(String column, Object? value) {
      fields.add('$column = ?');
      params.add(value);
    }

    // Không cho đổi các trường xuống null trừ khi client gửi tường minh.
    if (categoryId != null) set('category_id', categoryId);
    if (name != null) {
      set('name', name);
      set('search_key', foldVietnameseSearch(name));
    }
    if (genericName != null) set('generic_name', genericName);
    if (brandName != null) set('brand_name', brandName);
    if (dosage != null) set('dosage', dosage);
    if (unit != null) set('unit', unit);
    if (clearPackagingSpec) {
      set('packaging_spec', null);
    } else if (packagingSpec != null) {
      set('packaging_spec', packagingSpec);
    }
    if (clearUnitsPerPack) {
      set('units_per_pack', null);
    } else if (unitsPerPack != null) {
      set('units_per_pack', unitsPerPack);
    }
    if (clearBlistersPerPack) {
      set('blisters_per_pack', null);
    } else if (blistersPerPack != null) {
      set('blisters_per_pack', blistersPerPack);
    }
    if (description != null) set('description', description);
    if (price != null) set('price', price);
    if (clearImageUrl) {
      set('image_url', null);
    } else if (imageUrl != null) {
      set('image_url', imageUrl);
    }
    if (isActive != null) set('is_active', isActive ? 1 : 0);
    if (saleClassification != null) {
      set('sale_classification', saleClassification);
      set('classification_source', classificationSource);
      set('classified_by', classifiedBy);
      fields.add('classified_at = NOW()');
    }
    if (dosageForm != null) set('dosage_form', dosageForm);
    if (onlineSaleAllowed != null)
      set('online_sale_allowed', onlineSaleAllowed ? 1 : 0);
    if (purchaseLimitEnabled != null)
      set('purchase_limit_enabled', purchaseLimitEnabled ? 1 : 0);
    if (maxPurchaseQuantity != null)
      set('max_purchase_quantity', maxPurchaseQuantity);
    if (purchaseLimitDays != null)
      set('purchase_limit_days', purchaseLimitDays);
    if (restrictionReason != null) set('restriction_reason', restrictionReason);
    if (onlineSaleAllowed != null ||
        purchaseLimitEnabled != null ||
        maxPurchaseQuantity != null ||
        purchaseLimitDays != null ||
        restrictionReason != null) {
      set('policy_updated_by', policyUpdatedBy);
      fields.add('policy_updated_at = NOW()');
    }

    if (fields.isNotEmpty) {
      params.add(id);
      await _db.query(
        'UPDATE medicines SET ${fields.join(', ')} WHERE id = ?',
        params,
      );
    }

    return (await findById(id))!;
  }

  /// Xoá mềm: chuyển is_active = 0 (mục 57 – admin có thao tác Disable).
  ///
  /// Không xoá cứng vì order_items/prescription_items còn tham chiếu tới.
  Future<void> deactivate(int id) async {
    await _db.query(
      'UPDATE medicines SET is_active = 0 WHERE id = ?',
      [id],
    );
  }

  Future<void> delete(int id) async {
    await _db.query('DELETE FROM medicines WHERE id = ?', [id]);
  }

  /// Đồng bộ tồn kho (mục 57 – admin cập nhật kho).
  Future<int> upsertStock(int medicineId, int quantity) async {
    await _db.query(
      '''
      INSERT INTO inventory (medicine_id, quantity) VALUES (?, ?)
      ON DUPLICATE KEY UPDATE quantity = VALUES(quantity)
      ''',
      [medicineId, quantity],
    );
    return quantity;
  }

  Future<int> stockOf(int medicineId) async {
    final result = await _db.query(
      'SELECT quantity FROM inventory WHERE medicine_id = ?',
      [medicineId],
    );
    if (result.isEmpty) return 0;
    return (result.first['quantity'] as int?) ?? 0;
  }

  /// Danh sách tồn kho Admin (JOIN medicines để lấy kèm m.image_url, đơn vị, quy cách).
  Future<({List<Medicine> items, int total})> listInventory({
    String? search,
    bool activeOnly = true,
    int page = 1,
    int limit = 50,
  }) async {
    final filter = _buildSearchFilterAndOrder(
      search: search,
      activeOnly: activeOnly,
    );

    const inventoryFrom = '''
      FROM inventory i
      JOIN medicines m ON m.id = i.medicine_id
      LEFT JOIN medicine_categories c ON c.id = m.category_id
    ''';

    final countResult = await _db.query(
      'SELECT COUNT(*) AS total $inventoryFrom ${filter.clause}',
      filter.params,
    );
    final total = (countResult.first['total'] as int?) ?? 0;

    final offset = (page - 1) * limit;
    final dataResult = await _db.query(
      'SELECT $_selectColumns $inventoryFrom ${filter.clause} '
      '${filter.orderBy} LIMIT ? OFFSET ?',
      [...filter.params, ...filter.orderParams, limit, offset],
    );

    return (
      items: dataResult.rowMaps.map(Medicine.fromRow).toList(),
      total: total,
    );
  }
}

class CategoryRepository {
  const CategoryRepository(this._db);

  final Database _db;

  Future<List<MedicineCategory>> list() async {
    final result = await _db.query('''
      SELECT c.id, c.name, c.description,
             (SELECT COUNT(*) FROM medicines m
              WHERE m.category_id = c.id AND m.is_active = 1) AS medicine_count
      FROM medicine_categories c
      ORDER BY c.name ASC
    ''');
    return result.rowMaps.map(MedicineCategory.fromRow).toList();
  }

  Future<MedicineCategory?> findById(int id) async {
    final result = await _db.query(
      'SELECT id, name, description FROM medicine_categories WHERE id = ?',
      [id],
    );
    if (result.isEmpty) return null;
    return MedicineCategory.fromRow(result.firstRow!);
  }

  Future<MedicineCategory> create({
    required String name,
    String? description,
  }) async {
    final result = await _db.query(
      'INSERT INTO medicine_categories (name, description) VALUES (?, ?)',
      [name, description],
    );
    return (await findById(result.insertedId))!;
  }

  Future<MedicineCategory> update(
    int id, {
    String? name,
    String? description,
  }) async {
    final fields = <String>[];
    final params = <Object?>[];
    if (name != null) {
      fields.add('name = ?');
      params.add(name);
    }
    if (description != null) {
      fields.add('description = ?');
      params.add(description);
    }
    if (fields.isNotEmpty) {
      params.add(id);
      await _db.query(
        'UPDATE medicine_categories SET ${fields.join(', ')} WHERE id = ?',
        params,
      );
    }
    return (await findById(id))!;
  }

  /// Xoá danh mục. Từ chối nếu còn thuốc đang hoạt động thuộc danh mục,
  /// tránh mất dữ liệu ngầm (FK cũng chỉ SET NULL).
  Future<void> delete(int id) async {
    final result = await _db.query(
      'SELECT COUNT(*) AS total FROM medicines '
      'WHERE category_id = ? AND is_active = 1',
      [id],
    );
    final count = (result.first['total'] as int?) ?? 0;
    if (count > 0) {
      throw AppException.conflict(
        'Danh mục còn $count thuốc đang hoạt động, không thể xoá',
        code: 'CATEGORY_IN_USE',
      );
    }
    await _db.query('DELETE FROM medicine_categories WHERE id = ?', [id]);
  }
}
