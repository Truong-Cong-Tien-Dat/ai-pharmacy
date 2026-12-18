/// Chuẩn hoá, phân tách hoạt chất, nhóm đơn vị & so khớp mờ tên thuốc (mục 11, 46, 47).
library;

import 'text_normalizer.dart';

const double kMatchedThreshold = 0.90;
const double kPartialMatchThreshold = 0.70;
const String kIngredientSafetyNotice =
    'Thuốc gợi ý theo thành phần — vui lòng kiểm tra hàm lượng và tham khảo dược sĩ trước khi chọn.';

class MatchCandidate {
  const MatchCandidate({
    required this.medicineId,
    required this.name,
    required this.genericName,
    required this.brandName,
    required this.dosage,
    required this.score,
    required this.price,
    required this.stock,
    this.unit,
    this.packagingSpec,
    this.unitsPerPack,
    this.blistersPerPack,
    this.saleClassification = 'UNKNOWN',
    this.onlineSaleAllowed = false,
    this.matchType,
    this.matchLabel,
    this.matchedIngredientsCount,
    this.totalIngredientsCount,
    this.unitMismatch = false,
    this.unitWarning,
    this.suggestedConvertedQuantity,
    this.safetyNotice,
  });

  final int medicineId;
  final String name;
  final String? genericName;
  final String? brandName;
  final String? dosage;
  final double score;
  final double price;
  final int stock;
  final String? unit;
  final String? packagingSpec;
  final int? unitsPerPack;
  final int? blistersPerPack;
  final String saleClassification;
  final bool onlineSaleAllowed;
  final String? matchType;
  final String? matchLabel;
  final int? matchedIngredientsCount;
  final int? totalIngredientsCount;
  final bool unitMismatch;
  final String? unitWarning;
  final int? suggestedConvertedQuantity;
  final String? safetyNotice;

  Map<String, dynamic> toJson() => {
        'medicine_id': medicineId,
        'name': name,
        'generic_name': genericName,
        'brand_name': brandName,
        'dosage': dosage,
        'unit': unit,
        'packaging_spec': packagingSpec,
        'units_per_pack': unitsPerPack,
        'blisters_per_pack': blistersPerPack,
        'match_score': double.parse(score.toStringAsFixed(4)),
        'price': double.parse(price.toStringAsFixed(2)),
        'stock': stock,
        'sale_classification': saleClassification,
        'online_sale_allowed': onlineSaleAllowed,
        'match_type': matchType,
        'match_label': matchLabel,
        'matched_ingredients_count': matchedIngredientsCount,
        'total_ingredients_count': totalIngredientsCount,
        'unit_mismatch': unitMismatch,
        'unit_warning': unitWarning,
        'suggested_converted_quantity': suggestedConvertedQuantity,
        'safety_notice': safetyNotice,
      };
}

class IngredientComparison {
  const IngredientComparison({
    required this.overlapCount,
    required this.unionCount,
    required this.isSame,
  });

  final int overlapCount;
  final int unionCount;
  final bool isSame;

  double get ratio => unionCount == 0 ? 0 : overlapCount / unionCount;

  String get matchType => isSame ? 'SAME_INGREDIENT' : 'PARTIAL_INGREDIENT';

  String get label => isSame
      ? 'Cùng hoạt chất'
      : 'Tương tự thành phần (Trùng $overlapCount/$unionCount hoạt chất)';
}

enum MatchStatus {
  matched('MATCHED'),
  partialMatch('PARTIAL_MATCH'),
  notFound('NOT_FOUND');

  const MatchStatus(this.value);
  final String value;
}

class MedicineMatcher {
  const MedicineMatcher();

  /// Chuẩn hoá chuỗi: bỏ dấu tiếng Việt, lowercase, tách liều dính chữ,
  /// đổi `%`, `+`, `/`, `.`, `-` và dấu câu thành khoảng trắng.
  String normalize(String input) {
    var text = stripVietnameseDiacritics(input.trim());

    text = text.replaceAllMapped(_gluedDosage, (match) {
      return '${match.group(1)} ${match.group(2)}${match.group(3)}';
    });

    text = text.replaceAll(
      RegExp(r'''[.,;:!?()\[\]{}/*+&|"'`\\^~=<>%$@-]'''),
      ' ',
    );

    text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return text;
  }

  static final RegExp _gluedDosage = RegExp(
    r'([a-zà-ỹ])(\d+(?:[.,]\d+)?)(mg|mcg|ug|iu|ui|ml|g)\b',
  );

  static const Set<String> _searchStopWords = {
    'vien',
    'vi',
    'hop',
    'chai',
    'lo',
    'tuyp',
    'goi',
    'ong',
    'binh',
    'mg',
    'ml',
    'mcg',
    'ug',
    'iu',
    'ui',
    'g',
    'kg',
    'l',
    'so',
    'luong',
    'sl',
    'dvt',
    'cach',
    'dung',
    'uong',
    'ngay',
    'lan',
    'x',
    'va',
    'thuoc',
    'don',
    'sau',
    'truoc',
    'sang',
    'trua',
    'chieu',
    'toi',
    'chia',
    'an',
    'ngu',
  };

  static final RegExp _dosageOrNumberToken = RegExp(
    r'^\d+(?:[.,]?\d+)?(?:mg|ml|mcg|ug|iu|ui|g)?$',
  );

  /// Tách danh sách từ khóa có nghĩa phục vụ truy vấn SQL trên nhiều cột,
  /// loại bỏ từ nhiễu/đơn vị và ký tự bị OCR đọc nhầm.
  List<String> extractSearchKeywords(String input) {
    final tokens = tokenize(input);
    if (tokens.isEmpty) return const [];

    final keywords = <String>[];
    final seen = <String>{};
    for (final token in tokens) {
      if (token.length < 2) continue;
      if (_searchStopWords.contains(token)) continue;
      if (_dosageOrNumberToken.hasMatch(token)) continue;
      if (seen.add(token)) keywords.add(token);
    }
    if (keywords.isNotEmpty) return keywords;

    for (final token in tokens) {
      if (seen.add(token)) keywords.add(token);
    }
    return keywords;
  }

  /// Mở rộng thêm các từ khóa đồng nghĩa Việt – Anh cho truy vấn SQL danh mục lớn.
  List<String> expandSearchTerms(String input) {
    final base = extractSearchKeywords(input);
    final out = <String>[...base];
    final seen = out.toSet();
    final ingredients = extractIngredients(input);
    for (final ing in ingredients) {
      for (final alias in _sqlAliasesForCanonical(ing)) {
        if (seen.add(alias)) out.add(alias);
      }
    }
    return out;
  }

  /// Quy chuẩn đơn vị bán về nhóm đơn vị cơ sở:
  /// "Chai 250ml" / "Chai xịt" -> "Chai", "Bình xịt" -> "Bình",
  /// giữ nguyên nhóm "Vỉ", "Viên", "Hộp", "Lọ", "Tuýp", "Gói", "Ống".
  String? normalizeUnitGroup(String? rawUnit) {
    if (rawUnit == null) return null;
    final norm = normalize(rawUnit);
    if (norm.isEmpty) return null;

    final tokens = norm.split(' ');
    for (final token in tokens) {
      switch (token) {
        case 'chai':
          return 'Chai';
        case 'binh':
          return 'Bình';
        case 'hop':
          return 'Hộp';
        case 'vi':
          return 'Vỉ';
        case 'vien':
        case 'cap':
        case 'tab':
        case 'tablet':
        case 'capsule':
          return 'Viên';
        case 'lo':
          return 'Lọ';
        case 'tuyp':
        case 'tube':
          return 'Tuýp';
        case 'goi':
        case 'sachet':
          return 'Gói';
        case 'ong':
        case 'amp':
        case 'ampoule':
          return 'Ống';
      }
    }
    return norm;
  }

  bool isUnitMismatch(String? detectedUnit, String? dbUnit) {
    final d = normalizeUnitGroup(detectedUnit);
    final m = normalizeUnitGroup(dbUnit);
    if (d == null || d.isEmpty || m == null || m.isEmpty) return false;
    return d != m;
  }

  String buildUnitMismatchWarning(String detectedUnit, String dbUnit) =>
      'Lệch đơn vị: Đơn kê theo ${detectedUnit.trim()}, '
      'nhà thuốc bán theo ${dbUnit.trim()} — vui lòng kiểm tra lại số lượng';

  /// Tính số lượng quy đổi làm tròn lên khi đơn kê lệch nhóm đơn vị với quy cách bán.
  int? computeSuggestedConvertedQuantity({
    required int? detectedQuantity,
    required String? detectedUnit,
    required String? dbUnit,
    int? unitsPerPack,
    int? blistersPerPack,
  }) {
    if (!isUnitMismatch(detectedUnit, dbUnit)) return null;
    if (detectedQuantity == null || detectedQuantity <= 0) return null;

    final normUnit = normalizeUnitGroup(detectedUnit);
    if ((normUnit == 'Viên' || normUnit == 'Gói' || normUnit == 'Ống') &&
        unitsPerPack != null &&
        unitsPerPack > 0) {
      final qty = (detectedQuantity / unitsPerPack).ceil();
      return qty < 1 ? 1 : qty;
    }
    if (normUnit == 'Vỉ' && blistersPerPack != null && blistersPerPack > 0) {
      final qty = (detectedQuantity / blistersPerPack).ceil();
      return qty < 1 ? 1 : qty;
    }
    return 1;
  }

  static final RegExp _trailingXQtyUnitRe = RegExp(
    r'(?:^|[\s|,;\-])+(?:x|×)\s*(\d{1,4})\s*'
    r'(viên|vien|vỉ|vi|hộp|hop|ống|ong|ampoule|amp|chai|lọ|lo|'
    r'gói|goi|sachet|tuýp|tuyp|tube|bình|binh|tablet|capsule|tab|cap)\b\.?\s*$',
    caseSensitive: false,
    unicode: true,
  );

  /// Tách hậu tố số lượng dạng "x 30 viên" / "x 10 ống" / "x 10 gói" ở cuối tên thuốc.
  ({String cleanName, int? quantity, String? unit})
      extractTrailingQuantityAndUnit(String rawName) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) {
      return (cleanName: '', quantity: null, unit: null);
    }
    final match = _trailingXQtyUnitRe.firstMatch(trimmed);
    if (match == null) {
      return (cleanName: trimmed, quantity: null, unit: null);
    }
    final qty = int.tryParse(match.group(1) ?? '');
    final unit = normalizeUnitGroup(match.group(2));
    final cleanName = trimmed
        .substring(0, match.start)
        .replaceAll(RegExp(r'[\s|,;\-]+$'), '')
        .trim();
    if (cleanName.isEmpty || qty == null || qty <= 0) {
      return (cleanName: trimmed, quantity: null, unit: null);
    }
    return (cleanName: cleanName, quantity: qty, unit: unit);
  }

  static const Map<String, String> _ingredientSynonyms = {
    'canxi': 'canxi',
    'calcium': 'canxi',
    'calci': 'canxi',
    'calcium carbonate': 'canxi',
    'calci carbonat': 'canxi',
    'vitamin c': 'vitamin c',
    'acid ascorbic': 'vitamin c',
    'ascorbic acid': 'vitamin c',
    'ascorbic': 'vitamin c',
    'vitamin d': 'vitamin d',
    'vitamin d3': 'vitamin d',
    'cholecalciferol': 'vitamin d',
    'colecalciferol': 'vitamin d',
    'ergocalciferol': 'vitamin d',
    'vitamin b1': 'vitamin b1',
    'thiamine': 'vitamin b1',
    'thiamin': 'vitamin b1',
    'paracetamol': 'paracetamol',
    'acetaminophen': 'paracetamol',
    'amoxicillin': 'amoxicillin',
    'amoxicilin': 'amoxicillin',
    'clavulanic acid': 'clavulanic acid',
    'acid clavulanic': 'clavulanic acid',
    'clavulanate': 'clavulanic acid',
    'oresol': 'oresol',
    'oral rehydration salts': 'oresol',
    'kem': 'kem',
    'zinc': 'kem',
    'zinc gluconate': 'kem',
    'zinc sulfate': 'kem',
    'tocopherol': 'vitamin e',
    'vitamin e': 'vitamin e',
  };

  static const Set<String> _ingredientStripWords = {
    'mg',
    'mcg',
    'ug',
    'iu',
    'ui',
    'ml',
    'g',
    'vien',
    'vi',
    'hop',
    'chai',
    'lo',
    'tuyp',
    'goi',
    'ong',
    'binh',
    'nen',
    'nang',
    'mem',
    'bao',
    'phim',
    'sui',
    'effervescent',
    'stella',
    'extra',
    'abc',
    'xyz',
    'sirup',
    'siro',
    'inhaler',
    'nho',
    'mat',
    'xit',
    'mui',
    'bot',
    'pha',
    'uong',
    'dung',
    'dich',
    'hon',
    'trihydrate',
    'sodium',
    'natri',
    'hcl',
    'sau',
    'truoc',
    'sang',
    'trua',
    'chieu',
    'toi',
    'chia',
    'an',
    'ngu',
  };

  List<String> _sqlAliasesForCanonical(String canonical) {
    return switch (canonical) {
      'canxi' => ['canxi', 'calcium'],
      'vitamin c' => ['vitamin', 'ascorbic'],
      'vitamin d' => ['vitamin', 'cholecalciferol'],
      'vitamin b1' => ['vitamin', 'thiamine'],
      'paracetamol' => ['paracetamol', 'acetaminophen'],
      'kem' => ['kem', 'zinc'],
      _ => canonical.split(' ').where((t) => t.length >= 2).toList(),
    };
  }

  /// Tách chuỗi tên/hoạt chất theo `+`, `,`, `/`, `&` (và `%` do OCR nhầm từ `+`)
  /// thành danh sách hoạt chất thành phần đã chuẩn hoá đồng nghĩa Việt – Anh.
  List<String> extractIngredients(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    var text = stripVietnameseDiacritics(raw.trim());

    // Nếu '%' không đứng ngay sau chữ số (ví dụ "Canxi % Vitamin D"), xem là '+'.
    text = text.replaceAllMapped(
      RegExp(r'(^|[^0-9])%+'),
      (Match m) => '${m.group(1)} + ',
    );

    final parts = text.split(RegExp(r'[+,/&]'));
    final ingredients = <String>[];
    final seen = <String>{};

    for (final rawPart in parts) {
      // Giữ nội dung chính ngoài ngoặc; nếu rỗng thì dùng nội dung trong ngoặc.
      final withoutParens =
          rawPart.replaceAll(RegExp(r'\([^)]*\)'), ' ').trim();
      var candidate = withoutParens.isNotEmpty
          ? withoutParens
          : rawPart.replaceAll(RegExp(r'[()]'), ' ').trim();

      candidate = _normalizeIngredientToken(candidate);
      if (candidate.isEmpty) continue;
      if (seen.add(candidate)) {
        ingredients.add(candidate);
      }
    }
    return ingredients;
  }

  String _normalizeIngredientToken(String rawPart) {
    var text = rawPart.replaceAllMapped(_gluedDosage, (match) {
      return '${match.group(1)} ${match.group(2)}${match.group(3)}';
    });
    text = text
        .replaceAll(RegExp(r'''[.,;:!?()\[\]{}"'`\\^~=<>@-]'''), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (text.isEmpty) return '';

    final direct = _ingredientSynonyms[text];
    if (direct != null) return direct;

    final filteredTokens = <String>[];
    for (final token in text.split(' ')) {
      if (token.isEmpty) continue;
      if (_dosageOrNumberToken.hasMatch(token)) continue;
      if (_ingredientStripWords.contains(token)) continue;
      filteredTokens.add(token);
    }
    final cleaned = filteredTokens.join(' ').trim();
    if (cleaned.isEmpty) return '';
    return _ingredientSynonyms[cleaned] ?? cleaned;
  }

  static const _genericIngredientTokens = {
    'acid',
    'natri',
    'kali',
    'sodium',
    'potassium',
    'chloride',
    'clorid',
    'hydroclorid',
    'hydrochloride',
    'sulfat',
    'sulfate',
    'lactat',
    'lactate',
    'citrat',
    'maleat',
    'fumarat',
    'tartrat',
    'phosphat',
    'phosphate',
    'pentahydrat',
    'dihydrat',
    'monohydrat',
    'vitamin',
    'canxi',
    'calcium',
    'magnesi',
    'zinc',
    'oral',
    'solution',
    'extra',
    'forte',
    'plus',
    'kids',
    'baby',
    'stella',
    'tablet',
    'capsule',
    'retard',
  };

  bool _ingredientPhraseMatches(String phraseA, String phraseB) {
    if (phraseA == phraseB) return true;
    final tokensA = phraseA.split(' ').where((t) => t.isNotEmpty).toList();
    final tokensB = phraseB.split(' ').where((t) => t.isNotEmpty).toList();
    if (tokensA.isEmpty || tokensB.isEmpty) return false;

    bool tokenMatches(String a, String b) {
      if (a == b) return true;
      if (a.length >= 7 &&
          b.length >= 7 &&
          !_genericIngredientTokens.contains(a) &&
          !_genericIngredientTokens.contains(b)) {
        return _levenshteinSimilarity(a, b) >= 0.70;
      }
      return false;
    }

    bool containsContiguous(List<String> longer, List<String> shorter) {
      if (shorter.length > longer.length) return false;
      if (shorter.length == 1) {
        final tok = shorter.first;
        if (tok.length < 5 || _genericIngredientTokens.contains(tok)) {
          return false;
        }
        return longer.any((lt) => tokenMatches(lt, tok));
      }
      final meaningfulLen = shorter
          .where((t) => !_genericIngredientTokens.contains(t))
          .fold<int>(0, (sum, t) => sum + t.length);
      if (meaningfulLen < 5) return false;
      for (var i = 0; i <= longer.length - shorter.length; i++) {
        var allEqual = true;
        for (var j = 0; j < shorter.length; j++) {
          if (!tokenMatches(longer[i + j], shorter[j])) {
            allEqual = false;
            break;
          }
        }
        if (allEqual) return true;
      }
      return false;
    }

    return containsContiguous(tokensA, tokensB) ||
        containsContiguous(tokensB, tokensA);
  }

  IngredientComparison? compareIngredients(
    List<String> queryIngredients,
    List<String> candidateIngredients,
  ) {
    if (queryIngredients.isEmpty || candidateIngredients.isEmpty) return null;
    final qList = queryIngredients.toSet().toList();
    final cList = candidateIngredients.toSet().toList();

    final matchedC = <int>{};
    final matchedQ = <int>{};
    for (var qi = 0; qi < qList.length; qi++) {
      for (var ci = 0; ci < cList.length; ci++) {
        if (_ingredientPhraseMatches(qList[qi], cList[ci])) {
          matchedQ.add(qi);
          matchedC.add(ci);
        }
      }
    }
    if (matchedC.isEmpty) return null;

    final overlap = matchedC.length;
    final union = qList.length + cList.length - overlap;
    final isSame =
        matchedC.length == cList.length && matchedQ.length == qList.length;
    return IngredientComparison(
      overlapCount: overlap,
      unionCount: union < overlap ? overlap : union,
      isSame: isSame,
    );
  }

  /// Tách thành token để so khớp.
  List<String> tokenize(String input) {
    final normalized = normalize(input);
    if (normalized.isEmpty) return const [];
    return normalized
        .split(' ')
        .where((t) => t.isNotEmpty)
        .toList(growable: false);
  }

  /// Điểm khớp tổng hợp giữa tên AI đọc được và tên thuốc trong DB.
  double score(String detected, String candidate) {
    final a = normalize(detected);
    final b = normalize(candidate);
    if (a.isEmpty || b.isEmpty) return 0;

    if (a == b) return 1.0;
    if (b.contains(a) || a.contains(b)) {
      return 0.93;
    }

    final levScore = _levenshteinSimilarity(a, b);
    final tokenScore = _jaccard(tokenize(detected), tokenize(candidate));
    final bigramScore = _bigramSimilarity(a, b);

    final combined =
        (tokenScore * 0.5) + (bigramScore * 0.3) + (levScore * 0.2);
    return double.parse(combined.clamp(0.0, 1.0).toStringAsFixed(4));
  }

  /// Điểm riêng cho hoạt chất (generic_name).
  double genericScore(String detected, String? genericName) {
    if (genericName == null || genericName.isEmpty) return 0;
    return score(detected, genericName);
  }

  /// Điểm riêng cho hãng (brand_name).
  double brandScore(String detected, String? brandName) {
    if (brandName == null || brandName.isEmpty) return 0;
    final a = normalize(detected);
    final b = normalize(brandName);
    if (b.isEmpty) return 0;
    return a.contains(b) ? 1.0 : 0.0;
  }

  /// Phân loại kết quả theo ngưỡng (mục 47).
  MatchStatus classify(double score) {
    if (score >= kMatchedThreshold) return MatchStatus.matched;
    if (score >= kPartialMatchThreshold) return MatchStatus.partialMatch;
    return MatchStatus.notFound;
  }

  double _levenshteinSimilarity(String a, String b) {
    final distance = _levenshtein(a, b);
    final maxLen = a.length > b.length ? a.length : b.length;
    if (maxLen == 0) return 1.0;
    return 1.0 - (distance / maxLen);
  }

  int _levenshtein(String a, String b) {
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;

    var prev = List<int>.generate(b.length + 1, (i) => i);
    var curr = List<int>.filled(b.length + 1, 0);

    for (var i = 0; i < a.length; i++) {
      curr[0] = i + 1;
      for (var j = 0; j < b.length; j++) {
        final cost = a.codeUnitAt(i) == b.codeUnitAt(j) ? 0 : 1;
        final deletion = prev[j + 1] + 1;
        final insertion = curr[j] + 1;
        final substitution = prev[j] + cost;
        curr[j + 1] = deletion < insertion
            ? (deletion < substitution ? deletion : substitution)
            : (insertion < substitution ? insertion : substitution);
      }
      final tmp = prev;
      prev = curr;
      curr = tmp;
    }
    return prev[b.length];
  }

  double _jaccard(List<String> tokensA, List<String> tokensB) {
    if (tokensA.isEmpty || tokensB.isEmpty) return 0;
    final setA = tokensA.toSet();
    final setB = tokensB.toSet();
    final intersection = setA.intersection(setB).length;
    final union = setA.union(setB).length;
    if (union == 0) return 0;
    return intersection / union;
  }

  double _bigramSimilarity(String a, String b) {
    final bgA = _bigrams(a);
    final bgB = _bigrams(b);
    if (bgA.isEmpty || bgB.isEmpty) return 0;

    final counts = <String, int>{};
    for (final gram in bgB) {
      counts[gram] = (counts[gram] ?? 0) + 1;
    }

    var matches = 0;
    for (final gram in bgA) {
      final remaining = counts[gram] ?? 0;
      if (remaining > 0) {
        counts[gram] = remaining - 1;
        matches++;
      }
    }
    return (2 * matches) / (bgA.length + bgB.length);
  }

  List<String> _bigrams(String text) {
    final compact = text.replaceAll(' ', '');
    if (compact.length < 2) return [compact];
    final out = <String>[];
    for (var i = 0; i < compact.length - 1; i++) {
      out.add(compact.substring(i, i + 2));
    }
    return out;
  }
}
