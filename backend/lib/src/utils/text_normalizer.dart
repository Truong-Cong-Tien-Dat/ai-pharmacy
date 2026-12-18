/// Chuẩn hoá chuỗi tiếng Việt (bỏ dấu, đ -> d) dùng chung cho matching & search.
library;

const List<String> _diacriticGroups = [
  'aàáạảãâầấậẩẫăằắặẳẵ',
  'eèéẹẻẽêềếệểễ',
  'iìíịỉĩ',
  'oòóọỏõôồốộổỗơờớợởỡ',
  'uùúụủũưừứựửữ',
  'yỳýỵỷỹ',
  'dđ',
];

final Map<String, String> _diacriticMap = _buildDiacriticMap();

Map<String, String> _buildDiacriticMap() {
  final map = <String, String>{};
  for (final group in _diacriticGroups) {
    final base = group.substring(0, 1);
    for (var i = 1; i < group.length; i++) {
      map[group[i]] = base;
    }
  }
  return map;
}

/// Bỏ dấu tiếng Việt và chuyển `đ`/`Đ` -> `d`, giả định hoặc tự chuẩn hoá lowercase.
String stripVietnameseDiacritics(String input) {
  final lower = input.toLowerCase();
  final buffer = StringBuffer();
  for (final rune in lower.runes) {
    final ch = String.fromCharCode(rune);
    buffer.write(_diacriticMap[ch] ?? ch);
  }
  return buffer.toString();
}

/// Chuẩn hoá từ khoá tìm kiếm: cắt khoảng trắng thừa, lowercase, bỏ dấu tiếng Việt.
String foldVietnameseSearch(String input) {
  return stripVietnameseDiacritics(input)
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Escape các ký tự đặc biệt trong SQL LIKE để tránh khớp nhầm `%` / `_`.
String escapeSqlLikePattern(String input, {String escapeChar = '!'}) {
  return input
      .replaceAll(escapeChar, '$escapeChar$escapeChar')
      .replaceAll('%', '$escapeChar%')
      .replaceAll('_', '${escapeChar}_');
}
