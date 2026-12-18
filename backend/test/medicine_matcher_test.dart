import 'package:backend/src/utils/medicine_matcher.dart';
import 'package:test/test.dart';

void main() {
  const matcher = MedicineMatcher();

  group('normalize', () {
    test('bỏ dấu tiếng Việt và chuyển chữ thường', () {
      expect(matcher.normalize('Paracetamol'), 'paracetamol');
      expect(matcher.normalize('Paracetamol STELLA 500mg'),
          'paracetamol stella 500mg');
    });

    test('loại bỏ ký hiệu đơn vị và dấu câu', () {
      expect(matcher.normalize('Paracetamol, 500mg.'), 'paracetamol 500mg');
      expect(matcher.normalize('Vitamin C (Acid ascorbic)'),
          'vitamin c acid ascorbic');
    });

    test('gộp khoảng trắng thừa', () {
      expect(matcher.normalize('  Vitamin   C  '), 'vitamin c');
    });

    test('tách liều dùng bị OCR dính vào tên', () {
      // OCR hay bỏ khoảng trắng trước hàm lượng. Không tách thì tên và liều
      // dính thành một token, so khớp theo token không ra gì.
      expect(matcher.normalize('Paracetamol500mg'), 'paracetamol 500mg');
      expect(matcher.normalize('Amoxicillin250mcg'), 'amoxicillin 250mcg');
      expect(matcher.normalize('VitaminC1000IU'), 'vitaminc 1000iu');
    });

    test('tách liều nhưng giữ nguyên đơn vị', () {
      // Đơn vị phải còn nguyên: mất "mg" là mất thông tin liều dùng.
      expect(matcher.normalize('Paracetamol500mg'), 'paracetamol 500mg');
      expect(matcher.normalize('Paracetamol500mg'), contains('500mg'));
      expect(matcher.normalize('Insulin100iu'), 'insulin 100iu');
    });

    test('giới hạn đã biết: hàm lượng thập phân không được giữ', () {
      // Dấu "." bị xem là dấu câu và bị thay bằng khoảng trắng. Hàm lượng
      // thập phân vì vậy không còn nguyên vẹn. Ghi rõ ở đây để không ai hiểu
      // nhầm là hành vi mong muốn — và để có chỗ sửa khi thực sự cần.
      expect(matcher.normalize('Paracetamol500.5mg'), 'paracetamol 500 5mg');
    });

    test('không đụng số đứng riêng hoặc số trong tên', () {
      // "500mg" đã là một token hợp lệ, không cần tách.
      expect(matcher.normalize('500mg'), '500mg');
      // Số đứng đầu tên không phải liều dùng.
      expect(matcher.normalize('Vitamin B12'), 'vitamin b12');
    });

    test('OCR dính chữ vẫn khớp được thuốc có trong danh mục', () {
      // Trường hợp thực tế: AI đọc "Paracetamol500mg", DB có
      // "Paracetamol Stella 500mg". Không có bước tách liều thì NOT_FOUND.
      final glued = matcher.normalize('Paracetamol500mg');
      final spaced = matcher.normalize('Paracetamol Stella 500mg');
      expect(glued, isNot(spaced));
      expect(
        matcher.classify(matcher.score('Paracetamol500mg',
            'Paracetamol Stella 500mg')),
        MatchStatus.partialMatch,
      );
    });
  });

  group('score', () {
    test('trùng khớp tuyệt đối -> 1.0', () {
      expect(matcher.score('Paracetamol Stella 500mg', 'Paracetamol Stella 500mg'),
          1.0);
    });

    test('tên AI là tên rút gọn của tên trong kho -> điểm cao (mục 11)', () {
      // Ví dụ nguyên bản trong tài liệu: AI đọc "Paracetamol 500mg",
      // DB có "Paracetamol Stella 500mg".
      final score = matcher.score('Paracetamol 500mg', 'Paracetamol Stella 500mg');
      expect(score, greaterThan(0.7));
    });

    test('sai khác lớn -> điểm thấp', () {
      final score = matcher.score('Amoxicillin 500mg', 'Vitamin C 1000mg');
      expect(score, lessThan(0.4));
    });

    test('điểm luôn nằm trong khoảng [0, 1]', () {
      expect(matcher.score('', 'abc'), 0);
      expect(matcher.score('abc', ''), 0);
      expect(matcher.score('abc', 'abc'), inInclusiveRange(0.0, 1.0));
    });
  });

  group('brandScore', () {
    test('nhận diện brand nằm trong tên đầy đủ', () {
      expect(matcher.brandScore('Panadol Extra 500mg', 'Panadol'), 1.0);
    });

    test('brand không có trong tên -> 0', () {
      expect(matcher.brandScore('Paracetamol Stella 500mg', 'Panadol'), 0);
    });

    test('brand rỗng -> 0', () {
      expect(matcher.brandScore('Paracetamol 500mg', null), 0);
    });
  });

  group('classify (ngưỡng mục 47)', () {
    test('>= 0.90 -> MATCHED', () {
      expect(matcher.classify(0.95), MatchStatus.matched);
    });

    test('0.70 - 0.90 -> PARTIAL_MATCH', () {
      expect(matcher.classify(0.80), MatchStatus.partialMatch);
    });

    test('< 0.70 -> NOT_FOUND', () {
      expect(matcher.classify(0.50), MatchStatus.notFound);
    });

    test('biên đúng 0.90 thuộc MATCHED', () {
      expect(matcher.classify(0.90), MatchStatus.matched);
    });

    test('biên đúng 0.70 thuộc PARTIAL_MATCH', () {
      expect(matcher.classify(0.70), MatchStatus.partialMatch);
    });
  });

  group('tokenize', () {
    test('tách theo khoảng trắng sau khi chuẩn hoá', () {
      expect(matcher.tokenize('Paracetamol Stella 500mg'),
          ['paracetamol', 'stella', '500mg']);
    });
  });

  group('extractSearchKeywords & expandSearchTerms (chịu nhiễu OCR)', () {
    test('loại bỏ ký tự OCR sai như % và từ đơn vị/hướng dẫn', () {
      expect(
        matcher.extractSearchKeywords('Canxi % Vitamin D 600mg Viên'),
        ['canxi', 'vitamin', '600mg'].where((t) => t != '600mg').toList(),
      );
    });

    test('mở rộng từ khóa đồng nghĩa Việt - Anh cho truy vấn SQL', () {
      final terms = matcher.expandSearchTerms('Canxi % Vitamin D');
      expect(terms, containsAll(['canxi', 'calcium', 'vitamin', 'cholecalciferol']));
    });
  });

  group('normalizeUnitGroup & isUnitMismatch', () {
    test('gom biến thể chai và bình xịt về nhóm đơn vị cơ sở', () {
      expect(matcher.normalizeUnitGroup('Chai 250ml'), 'Chai');
      expect(matcher.normalizeUnitGroup('Chai xịt'), 'Chai');
      expect(matcher.normalizeUnitGroup('Chai 10ml'), 'Chai');
      expect(matcher.normalizeUnitGroup('Bình xịt'), 'Bình');
      expect(matcher.normalizeUnitGroup('Vỉ'), 'Vỉ');
      expect(matcher.normalizeUnitGroup('Hộp'), 'Hộp');
      expect(matcher.normalizeUnitGroup('Ống'), 'Ống');
    });

    test('phát hiện lệch đơn vị giữa đơn thuốc và đơn vị bán trong kho', () {
      expect(matcher.isUnitMismatch('Chai 10ml', 'Chai 250ml'), isFalse);
      expect(matcher.isUnitMismatch('Vỉ', 'Hộp'), isTrue);
      expect(matcher.isUnitMismatch('Viên', 'Hộp'), isTrue);
      expect(matcher.isUnitMismatch('Ống', 'Chai'), isTrue);
      expect(matcher.isUnitMismatch(null, 'Hộp'), isFalse);
    });
  });

  group('extractIngredients & compareIngredients', () {
    test('phân tách hoạt chất theo +, /, &, , và % lỗi OCR + đồng nghĩa Việt Anh', () {
      expect(
        matcher.extractIngredients('Canxi % Vitamin D'),
        ['canxi', 'vitamin d'],
      );
      expect(
        matcher.extractIngredients('Calcium + Cholecalciferol'),
        ['canxi', 'vitamin d'],
      );
      expect(
        matcher.extractIngredients('Vitamin C (Acid ascorbic)'),
        ['vitamin c'],
      );
      expect(
        matcher.extractIngredients('E + C + D'),
        ['e', 'c', 'd'],
      );
    });

    test('gắn nhãn Cùng hoạt chất và Tương tự thành phần (Trùng X/Y hoạt chất)', () {
      final same = matcher.compareIngredients(
        matcher.extractIngredients('Calcium + Cholecalciferol'),
        matcher.extractIngredients('Canxi + Vitamin D'),
      );
      expect(same, isNotNull);
      expect(same!.isSame, isTrue);
      expect(same.matchType, 'SAME_INGREDIENT');
      expect(same.label, 'Cùng hoạt chất');

      final partial = matcher.compareIngredients(
        matcher.extractIngredients('E + C + D'),
        matcher.extractIngredients('E + C'),
      );
      expect(partial, isNotNull);
      expect(partial!.isSame, isFalse);
      expect(partial.matchType, 'PARTIAL_INGREDIENT');
      expect(partial.label, 'Tương tự thành phần (Trùng 2/3 hoạt chất)');
    });
  });

  group('computeSuggestedConvertedQuantity (ceil quy đổi quy cách)', () {
    test('quy đổi Viên hoặc Gói sang Hộp làm tròn lên', () {
      expect(
        matcher.computeSuggestedConvertedQuantity(
          detectedQuantity: 53,
          detectedUnit: 'Viên',
          dbUnit: 'Hộp',
          unitsPerPack: 100,
          blistersPerPack: 10,
        ),
        1,
      );
      expect(
        matcher.computeSuggestedConvertedQuantity(
          detectedQuantity: 105,
          detectedUnit: 'Viên',
          dbUnit: 'Hộp',
          unitsPerPack: 100,
          blistersPerPack: 10,
        ),
        2,
      );
      expect(
        matcher.computeSuggestedConvertedQuantity(
          detectedQuantity: 25,
          detectedUnit: 'Gói',
          dbUnit: 'Hộp',
          unitsPerPack: 20,
        ),
        2,
      );
    });

    test('quy đổi Vỉ sang Hộp làm tròn lên', () {
      expect(
        matcher.computeSuggestedConvertedQuantity(
          detectedQuantity: 6,
          detectedUnit: 'Vỉ',
          dbUnit: 'Hộp',
          unitsPerPack: 30,
          blistersPerPack: 3,
        ),
        2,
      );
      expect(
        matcher.computeSuggestedConvertedQuantity(
          detectedQuantity: 7,
          detectedUnit: 'Vỉ',
          dbUnit: 'Hộp',
          unitsPerPack: 30,
          blistersPerPack: 3,
        ),
        3,
      );
    });

    test('lệch đơn vị không có hệ số trả về 1; cùng đơn vị hoặc null trả về null', () {
      expect(
        matcher.computeSuggestedConvertedQuantity(
          detectedQuantity: 10,
          detectedUnit: 'Viên',
          dbUnit: 'Chai',
          unitsPerPack: null,
        ),
        1,
      );
      expect(
        matcher.computeSuggestedConvertedQuantity(
          detectedQuantity: null,
          detectedUnit: 'Viên',
          dbUnit: 'Hộp',
          unitsPerPack: 100,
        ),
        isNull,
      );
      expect(
        matcher.computeSuggestedConvertedQuantity(
          detectedQuantity: 2,
          detectedUnit: 'Hộp',
          dbUnit: 'Hộp',
          unitsPerPack: 100,
        ),
        isNull,
      );
    });

    test('quy đổi Ống / ampoule / sachet / Gói sang Hộp làm tròn lên đúng quy cách', () {
      expect(matcher.normalizeUnitGroup('amp'), 'Ống');
      expect(matcher.normalizeUnitGroup('ampoule'), 'Ống');
      expect(matcher.normalizeUnitGroup('sachet'), 'Gói');

      expect(
        matcher.computeSuggestedConvertedQuantity(
          detectedQuantity: 30,
          detectedUnit: 'Ống',
          dbUnit: 'Hộp',
          unitsPerPack: 20,
        ),
        2,
      );
      expect(
        matcher.computeSuggestedConvertedQuantity(
          detectedQuantity: 10,
          detectedUnit: 'ampoule',
          dbUnit: 'Hộp',
          unitsPerPack: 10,
        ),
        1,
      );
      expect(
        matcher.computeSuggestedConvertedQuantity(
          detectedQuantity: 25,
          detectedUnit: 'sachet',
          dbUnit: 'Hộp',
          unitsPerPack: 10,
        ),
        3,
      );
    });
  });

  group('extractTrailingQuantityAndUnit & multi-word ingredient match', () {
    test('tách chính xác x <số lượng> <đơn vị> ở cuối tên thuốc dài', () {
      final resNeosamin = matcher.extractTrailingQuantityAndUnit(
        '3/ Glucosamin hydroclorid; Natri chondroitin sulfat Neosamin forte 500mg; 20mg x 30 viên',
      );
      expect(
        resNeosamin.cleanName,
        '3/ Glucosamin hydroclorid; Natri chondroitin sulfat Neosamin forte 500mg; 20mg',
      );
      expect(resNeosamin.quantity, 30);
      expect(resNeosamin.unit, 'Viên');

      final resOng = matcher.extractTrailingQuantityAndUnit(
        'Calcolife 65mg/ml; 10ml x 30 ống',
      );
      expect(resOng.cleanName, 'Calcolife 65mg/ml; 10ml');
      expect(resOng.quantity, 30);
      expect(resOng.unit, 'Ống');

      final resSachet = matcher.extractTrailingQuantityAndUnit(
        'Oral Solution 25mg x 10 sachet',
      );
      expect(resSachet.cleanName, 'Oral Solution 25mg');
      expect(resSachet.quantity, 10);
      expect(resSachet.unit, 'Gói');

      final resPlain = matcher.extractTrailingQuantityAndUnit('Amoxicillin 500mg');
      expect(resPlain.cleanName, 'Amoxicillin 500mg');
      expect(resPlain.quantity, isNull);
      expect(resPlain.unit, isNull);
    });

    test('nhận diện cùng hoạt chất Acetylleucine và tránh dương tính giả muối/10mg', () {
      final compAcetyl = matcher.compareIngredients(
        matcher.extractIngredients('Acetylleucine Tanganil 500mg 500mg'),
        matcher.extractIngredients('Acetylleucine'),
      );
      expect(compAcetyl, isNotNull);
      expect(compAcetyl!.isSame, isTrue);
      expect(compAcetyl.matchType, 'SAME_INGREDIENT');
      expect(compAcetyl.label, 'Cùng hoạt chất');

      final compVinpocetin = matcher.compareIngredients(
        matcher.extractIngredients('Vinpocetin Letrofam 10mg'),
        matcher.extractIngredients('Loratadine'),
      );
      expect(compVinpocetin, isNull);

      final compSalt = matcher.compareIngredients(
        matcher.extractIngredients('Natri'),
        matcher.extractIngredients('Natri chondroitin sulfat'),
      );
      expect(compSalt, isNull);

      final compCalci = matcher.compareIngredients(
        matcher.extractIngredients('Calci lactat pentahydrat'),
        matcher.extractIngredients('Canxi'),
      );
      expect(compCalci, isNull);
    });

    test('fuzzy token matching nhận diện Asytvilleucine -> Acetylleucine và loại Letrofam', () {
      final parsedAcetyl = matcher.extractTrailingQuantityAndUnit(
        "G' Asytvilleucine Tanganil 500mg 500mly sau Ấn | x 20 viên",
      );
      expect(
        parsedAcetyl.cleanName,
        "G' Asytvilleucine Tanganil 500mg 500mly sau Ấn",
      );
      expect(parsedAcetyl.quantity, 20);
      expect(parsedAcetyl.unit, 'Viên');

      final fuzzyMatch = matcher.compareIngredients(
        matcher.extractIngredients(parsedAcetyl.cleanName),
        matcher.extractIngredients('Acetylleucine'),
      );
      expect(fuzzyMatch, isNotNull);
      expect(fuzzyMatch!.isSame, isTrue);
      expect(fuzzyMatch.matchType, 'SAME_INGREDIENT');
      expect(fuzzyMatch.label, 'Cùng hoạt chất');

      final parsedLetrofam = matcher.extractTrailingQuantityAndUnit(
        '5// Yinyocein Letrofam 10 mắng ? chiều) sau án | x 20 viên',
      );
      expect(parsedLetrofam.quantity, 20);
      expect(parsedLetrofam.unit, 'Viên');
      for (final other in [
        'Acetylleucine',
        'Loratadine',
        'Cetirizine',
        'Nizatidin',
        'Dexketoprofen',
      ]) {
        expect(
          matcher.compareIngredients(
            matcher.extractIngredients(parsedLetrofam.cleanName),
            matcher.extractIngredients(other),
          ),
          isNull,
        );
      }
    });
  });
}
