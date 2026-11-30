/// Chuẩn hoá & so khớp mờ tên thuốc (mục 11, 46, 47).
///
/// MVP không dùng Elasticsearch — chỉ cần:
/// - Normalized string (bỏ dấu tiếng Việt, lowercase, bỏ ký hiệu đơn vị)
/// - Token similarity (Jaccard trên tập token)
/// - Levenshtein distance
///
/// Ba tín hiệu được gộp lại thành một match_score trong [0,1].
library;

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
    this.saleClassification = 'UNKNOWN',
    this.onlineSaleAllowed = false,
  });

  final int medicineId;
  final String name;
  final String? genericName;
  final String? brandName;
  final String? dosage;
  final double score;
  final double price;
  final int stock;
  final String saleClassification;
  final bool onlineSaleAllowed;

  Map<String, dynamic> toJson() => {
        'medicine_id': medicineId,
        'name': name,
        'generic_name': genericName,
        'brand_name': brandName,
        'dosage': dosage,
        'match_score': double.parse(score.toStringAsFixed(4)),
        'price': double.parse(price.toStringAsFixed(2)),
        'stock': stock,
        'sale_classification': saleClassification,
        'online_sale_allowed': onlineSaleAllowed,
      };
}

enum MatchStatus {
  matched('MATCHED'),
  partialMatch('PARTIAL_MATCH'),
  notFound('NOT_FOUND');

  const MatchStatus(this.value);
  final String value;
}

/// Ngưỡng theo mục 47 (giá trị khởi đầu, có thể chỉnh theo dataset thực tế).
const double kMatchedThreshold = 0.90;
const double kPartialMatchThreshold = 0.70;

class MedicineMatcher {
  const MedicineMatcher();

  /// Chuẩn hoá chuỗi: bỏ dấu tiếng Việt, lowercase, gộp ký hiệu đơn vị,
  /// bỏ dấu câu. "Paracetamol 500mg" -> "paracetamol 500mg"
  String normalize(String input) {
    var text = input.toLowerCase().trim();

    // Bỏ dấu: deunicode không có sẵn nên dùng bảng tra thủ công,
    // đủ cho tên thuốc tiếng Việt.
    text = _stripVietnameseDiacritics(text);

    // Tách phần liều bị dính vào tên: "paracetamol500mg" -> "paracetamol 500mg".
    //
    // OCR hay bỏ khoảng trắng trước hàm lượng. Nếu không tách, cả tên và liều
    // dính thành MỘT token nên so khớp theo token không tìm được gì, dù thuốc
    // có trong danh mục.
    //
    // Dùng `replaceAllMapped` thay vì `replaceAll` với `$1`: ở đây thay thế
    // luôn được viết rõ từ `match.group(...)` nên không nhầm chỗ số nào là
    // nhóm bắt.
    text = text.replaceAllMapped(_gluedDosage, (match) {
      // Giữ đủ cả ba phần: chữ + số + đơn vị. Bỏ đơn vị sẽ biến
      // "500mg" thành "500", mất thông tin liều dùng.
      return '${match.group(1)} ${match.group(2)}${match.group(3)}';
    });

    // Bỏ ký hiệu đơn vị và dấu câu, thay bằng khoảng trắng.
    text = text.replaceAll(
      RegExp(r'''[.,;:!?()\[\]{}/*+&|"'`\\^~=<>%$@-]'''),
      ' ',
    );

    // Gộp khoảng trắng.
    text = text.replaceAll(RegExp(r'\s+'), ' ').trim();

    return text;
  }

  /// Tách hàm lượng dính liền vào tên thuốc.
  ///
  /// Nhóm 1: chữ cái đứng trước, nhóm 2: số + đơn vị liều. Yêu cầu phía trước
  /// phải là chữ cái để không đụng "500mg" đứng riêng vốn đã là một token.
  static final RegExp _gluedDosage = RegExp(
    r'([a-zà-ỹ])(\d+(?:[.,]\d+)?)(mg|mcg|ug|iu|ui|ml|g)\b',
  );

  /// Tách thành token để so khớp.
  List<String> tokenize(String input) {
    final normalized = normalize(input);
    if (normalized.isEmpty) return const [];
    // Giữ chữ/số, tách theo khoảng trắng; "500mg" giữ nguyên làm 1 token.
    return normalized
        .split(' ')
        .where((t) => t.isNotEmpty)
        .toList(growable: false);
  }

  /// Điểm khớp tổng hợp giữa tên AI đọc được và tên thuốc trong DB.
  ///
  /// Trọng số: generic/dosage 0.55, tên đầy đủ 0.30, brand 0.15.
  double score(String detected, String candidate) {
    final a = normalize(detected);
    final b = normalize(candidate);
    if (a.isEmpty || b.isEmpty) return 0;

    // Trùng khớp tuyệt đối.
    if (a == b) return 1.0;
    if (b.contains(a) || a.contains(b)) {
      // Bao hàm -> điểm cao nhưng chưa chắc là cùng thuốc (mục 48 vẫn cần
      // người dùng xác nhận).
      return 0.93;
    }

    final levScore = _levenshteinSimilarity(a, b);
    final tokenScore = _jaccard(tokenize(detected), tokenize(candidate));
    final bigramScore = _bigramSimilarity(a, b);

    // Jaccard + bigram thu được điểm khác nhau: Jaccard thiên về tập token,
    // bigram nhạy với sai lệch ký tự. Lấy trung bình đã chuẩn hoá.
    final combined = (tokenScore * 0.5) + (bigramScore * 0.3) + (levScore * 0.2);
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
    // Brand thường là một từ trong tên ("Panadol Extra 500mg").
    return a.contains(b) ? 1.0 : 0.0;
  }

  /// Phân loại kết quả theo ngưỡng (mục 47).
  MatchStatus classify(double score) {
    if (score >= kMatchedThreshold) return MatchStatus.matched;
    if (score >= kPartialMatchThreshold) return MatchStatus.partialMatch;
    return MatchStatus.notFound;
  }

  // ---------------------------------------------------------------
  // Thuật toán nội bộ
  // ---------------------------------------------------------------

  /// 1 - (editDistance / maxLen)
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

  /// Jaccard trên hai tập token.
  double _jaccard(List<String> tokensA, List<String> tokensB) {
    if (tokensA.isEmpty || tokensB.isEmpty) return 0;
    final setA = tokensA.toSet();
    final setB = tokensB.toSet();
    final intersection = setA.intersection(setB).length;
    final union = setA.union(setB).length;
    if (union == 0) return 0;
    return intersection / union;
  }

  /// Dice coefficient trên bigram.
  ///
  /// Bigram nhạy với sai lệch ký tự, bù cho điểm yếu của Jaccard khi tên thuốc
  /// giống nhau ở hầu hết token. Đếm theo multiset (mỗi bigram của A chỉ khớp
  /// với một bigram của B) để tránh tính trùng.
  double _bigramSimilarity(String a, String b) {
    final bgA = _bigrams(a);
    final bgB = _bigrams(b);
    if (bgA.isEmpty || bgB.isEmpty) return 0;

    // Đếm số lần xuất hiện của từng bigram trong B.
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

  /// Nhóm nguyên âm tiếng Việt: ký tự đầu tiên là nguyên âm gốc,
/// những ký tự còn lại là các biến thể có dấu tương ứng.
///
/// Cách viết này loại bỏ nguy cơ lệch độ dài giữa "ký tự có dấu" và
/// "ký tự gốc" — mỗi biến thể luôn gắn với đúng một nguyên âm gốc.
  static const List<String> _diacriticGroups = [
    'aàáạảãâầấậẩẫăằắặẳẵ', // a
    'eèéẹẻẽêềếệểễ', // e
    'iìíịỉĩ', // i
    'oòóọỏõôồốộổỗơờớợởỡ', // o
    'uùúụủũưừứựửữ', // u
    'yỳýỵỷỹ', // y
    'dđ', // d
  ];

  /// Bảng tra ký tự có dấu -> nguyên âm gốc, dựng một lần.
  static final Map<String, String> _diacritics = _buildDiacritics();

  static Map<String, String> _buildDiacritics() {
    final map = <String, String>{};
    for (final group in _diacriticGroups) {
      final base = group.substring(0, 1);
      for (var i = 1; i < group.length; i++) {
        map[group[i]] = base;
      }
    }
    return map;
  }

  /// Bỏ dấu tiếng Việt. Dùng bảng tra để không phụ thuộc package ngoài.
  String _stripVietnameseDiacritics(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      buffer.write(_diacritics[ch] ?? ch);
    }
    return buffer.toString();
  }
}
