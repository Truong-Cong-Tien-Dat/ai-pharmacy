import 'dart:io';

import 'package:backend/src/config/app_config.dart';
import 'package:backend/src/db/database.dart';
import 'package:backend/src/models/enums.dart';
import 'package:backend/src/repositories/medicine_repository.dart';
import 'package:backend/src/services/ai_service_client.dart';
import 'package:backend/src/services/prescription_service.dart';
import 'package:backend/src/utils/medicine_matcher.dart';
import 'package:backend/src/utils/response.dart';
import 'package:test/test.dart';

class _StubAiServiceClient extends AiServiceClient {
  _StubAiServiceClient(super.config, this._medicines);

  final List<AiDetectedMedicine> _medicines;

  @override
  Future<AiScanResult> scanPrescription({required String imagePath}) async {
    return AiScanResult(
      medicines: _medicines,
      rawText: _medicines.map((m) => m.name).join('\n'),
      engine: 'stub-test',
      schemaVersion: '2.0',
    );
  }
}

void main() {
  test(
    'OCR noise matching, ingredient similarity suggestions, unit mismatch & confirm',
    () async {
      final config = AppConfig.loadSync();
      final db = Database(config);
      final dbNameResult = await db.query('SELECT DATABASE() AS db');
      final currentDb = dbNameResult.first['db']?.toString();
      if (Platform.environment['V5_DB_INTEGRATION'] != '1' ||
          currentDb != 'ai_pharmacy_test') {
        markTestSkipped(
          'Cần chạy với MYSQL_DATABASE=ai_pharmacy_test và V5_DB_INTEGRATION=1',
        );
        return;
      }

      final stamp = DateTime.now().microsecondsSinceEpoch;
      final roleRow = await db.query("SELECT id FROM roles WHERE name = 'USER'");
      final roleId = (roleRow.first['id'] as num).toInt();
      final userInsert = await db.query(
        'INSERT INTO users (full_name, email, password_hash, role_id) '
        "VALUES ('Match Test Buyer', ?, 'test-hash', ?)",
        ['match-test-$stamp@example.test', roleId],
      );
      final userId = userInsert.insertedId;

      final insertedMedicineIds = <int>[];
      final createdPrescriptionIds = <int>[];

      Future<int> insertTestMedicine({
        required String name,
        required String genericName,
        required String dosage,
        required String unit,
        required double price,
      }) async {
        const matcher = MedicineMatcher();
        final med = await db.query(
          '''
          INSERT INTO medicines
            (name, generic_name, dosage, unit, dosage_form, price, is_active,
             search_key, sale_classification, online_sale_allowed)
          VALUES (?, ?, ?, ?, 'Viên nén', ?, 1, ?, 'OTC', 1)
          ''',
          [name, genericName, dosage, unit, price, matcher.normalize(name)],
        );
        final medId = med.insertedId;
        insertedMedicineIds.add(medId);
        await db.query(
          'INSERT INTO inventory (medicine_id, quantity) VALUES (?, 50)',
          [medId],
        );
        return medId;
      }

      try {
        final comboEcId = await insertTestMedicine(
          name: 'Dưỡng chất EC $stamp',
          genericName: 'Vitamin E + Vitamin C',
          dosage: '400IU/500mg',
          unit: 'Hộp',
          price: 95000,
        );
        final singleEId = await insertTestMedicine(
          name: 'Dưỡng chất Đơn E $stamp',
          genericName: 'Vitamin E',
          dosage: '400IU',
          unit: 'Hộp',
          price: 60000,
        );
        final canxiMed = await db.query(
          "SELECT id FROM medicines WHERE LOWER(name) LIKE '%canxi%vitamin d%' AND is_active = 1 LIMIT 1",
        );
        final canxiId = (canxiMed.first['id'] as num).toInt();

        final losartanMed = await db.query(
          "SELECT id FROM medicines WHERE LOWER(name) LIKE '%losartan 50mg%' AND is_active = 1 LIMIT 1",
        );
        final losartanId = (losartanMed.first['id'] as num).toInt();

        final vitCMed = await db.query(
          "SELECT id FROM medicines WHERE LOWER(name) LIKE '%vitamin c%' AND is_active = 1 ORDER BY id ASC LIMIT 1",
        );
        final vitCId = (vitCMed.first['id'] as num).toInt();

        final paracetamolMed = await db.query(
          "SELECT id FROM medicines WHERE LOWER(name) LIKE '%paracetamol stella 500mg%' AND is_active = 1 LIMIT 1",
        );
        final paracetamolId = (paracetamolMed.first['id'] as num).toInt();

        // Kiểm thử MedicineRepository lưu & cập nhật packaging_spec, units_per_pack, blisters_per_pack.
        final medRepo = MedicineRepository(db);
        final createdRepoMed = await medRepo.create(
          categoryId: null,
          name: 'Repo Pack Test $stamp',
          unit: 'Hộp',
          packagingSpec: 'Hộp 3 vỉ x 10 viên',
          unitsPerPack: 30,
          blistersPerPack: 3,
          price: 45000,
          stock: 10,
        );
        insertedMedicineIds.add(createdRepoMed.id);
        expect(createdRepoMed.packagingSpec, 'Hộp 3 vỉ x 10 viên');
        expect(createdRepoMed.unitsPerPack, 30);
        expect(createdRepoMed.blistersPerPack, 3);

        final updatedRepoMed = await medRepo.update(
          createdRepoMed.id,
          packagingSpec: 'Tuýp 20 viên sủi',
          unitsPerPack: 20,
          clearBlistersPerPack: true,
        );
        expect(updatedRepoMed.packagingSpec, 'Tuýp 20 viên sủi');
        expect(updatedRepoMed.unitsPerPack, 20);
        expect(updatedRepoMed.blistersPerPack, isNull);

        // 1. Kiểm thử quét qua AI stub cho cả 3 tình huống + quy đổi quy cách.
        final aiStub = _StubAiServiceClient(config, [
          const AiDetectedMedicine(
            name: 'Canxi % Vitamin D',
            strength: '600mg',
            quantity: 1,
            unit: 'Hộp',
          ),
          const AiDetectedMedicine(
            name: 'Losartan 50mg',
            strength: '50mg',
            quantity: 6,
            unit: 'Vỉ',
          ),
          const AiDetectedMedicine(
            name: 'Vitamin E + Vitamin C + Vitamin D',
            quantity: 1,
            unit: 'Hộp',
          ),
          const AiDetectedMedicine(
            name: 'Acid Ascorbic 500mg',
            strength: '500mg',
            quantity: 1,
            unit: 'Hộp',
          ),
          const AiDetectedMedicine(
            name: 'Paracetamol Stella 500mg',
            strength: '500mg',
            quantity: 53,
            unit: 'Viên',
          ),
        ]);
        final service = PrescriptionService(db: db, aiClient: aiStub);

        final prescriptionId = await service.createFromImage(
          userId: userId,
          imagePath: 'uploads/prescriptions/stub-$stamp.jpg',
          imageUrl: 'uploads/prescriptions/stub-$stamp.jpg',
        );
        createdPrescriptionIds.add(prescriptionId);

        final detail = await service.findById(prescriptionId, userId: userId);
        expect(detail, isNotNull);
        expect(detail!.items.length, 5);

        // Tình huống A: "Canxi % Vitamin D" chịu nhiễu OCR -> MATCHED Canxi + Vitamin D.
        final canxiItem = detail.items[0];
        expect(canxiItem.status, PrescriptionItemStatus.matched);
        expect(canxiItem.medicineId, canxiId);
        expect(canxiItem.unitMismatch, isFalse);

        // Tình huống B1: "Losartan 50mg" đơn kê "6 Vỉ" vs kho "Hộp 3 vỉ x 10 viên" -> 2 Hộp.
        final losartanItem = detail.items[1];
        expect(losartanItem.status, PrescriptionItemStatus.partialMatch);
        expect(losartanItem.medicineId, isNull);
        expect(losartanItem.unitMismatch, isTrue);
        expect(losartanItem.unitWarning, contains('Lệch đơn vị'));
        expect(losartanItem.suggestions, isNotEmpty);
        expect(losartanItem.suggestions.first.medicineId, losartanId);
        expect(losartanItem.suggestions.first.score, greaterThanOrEqualTo(0.99));
        expect(losartanItem.suggestions.first.unitMismatch, isTrue);
        expect(losartanItem.suggestions.first.packagingSpec, 'Hộp 3 vỉ x 10 viên');
        expect(losartanItem.suggestions.first.blistersPerPack, 3);
        expect(losartanItem.suggestions.first.suggestedConvertedQuantity, 2);

        // Tình huống B2: "Paracetamol Stella 500mg" "53 Viên" vs "Hộp 10 vỉ x 10 viên" -> 1 Hộp.
        final paraItem = detail.items[4];
        expect(paraItem.status, PrescriptionItemStatus.partialMatch);
        expect(paraItem.medicineId, isNull);
        expect(paraItem.suggestions, isNotEmpty);
        expect(paraItem.suggestions.first.medicineId, paracetamolId);
        expect(paraItem.suggestions.first.packagingSpec, 'Hộp 10 vỉ x 10 viên');
        expect(paraItem.suggestions.first.unitsPerPack, 100);
        expect(paraItem.suggestions.first.suggestedConvertedQuantity, 1);

        // Tình huống C: E + C + D -> gợi ý theo thành phần, ưu tiên trùng 2/3 trước 1/3.
        final comboItem = detail.items[2];
        expect(comboItem.status, PrescriptionItemStatus.notFound);
        expect(comboItem.medicineId, isNull);
        expect(comboItem.suggestionNotice, kIngredientSafetyNotice);
        expect(comboItem.suggestions.length, greaterThanOrEqualTo(2));
        expect(comboItem.suggestions.first.medicineId, comboEcId);
        expect(
          comboItem.suggestions.first.matchType,
          'PARTIAL_INGREDIENT',
        );
        expect(
          comboItem.suggestions.first.matchLabel,
          'Tương tự thành phần (Trùng 2/3 hoạt chất)',
        );
        expect(comboItem.suggestions.first.matchedIngredientsCount, 2);
        expect(comboItem.suggestions[1].matchedIngredientsCount, 1);
        expect(singleEId, greaterThan(0));

        // Tình huống D: Acid Ascorbic 500mg -> Vitamin C (SAME_INGREDIENT).
        final acidItem = detail.items[3];
        expect(acidItem.status, PrescriptionItemStatus.notFound);
        expect(
          acidItem.suggestions.any(
            (s) =>
                s.matchType == 'SAME_INGREDIENT' &&
                s.matchLabel == 'Cùng hoạt chất',
          ),
          isTrue,
        );

        // 2. Xác nhận chống sửa đổi tùy tiện: chọn thuốc hoàn toàn không liên quan bị từ chối 409.
        await expectLater(
          () => service.confirm(
            prescriptionId: prescriptionId,
            userId: userId,
            items: [
              ConfirmItemInput(
                itemId: canxiItem.id,
                medicineId: canxiId,
                quantity: 1,
              ),
              ConfirmItemInput(
                itemId: losartanItem.id,
                medicineId: singleEId,
                quantity: 1,
              ),
              ConfirmItemInput(
                itemId: comboItem.id,
                medicineId: comboEcId,
                quantity: 1,
              ),
              ConfirmItemInput(
                itemId: acidItem.id,
                medicineId: vitCId,
                quantity: 1,
              ),
              ConfirmItemInput(
                itemId: paraItem.id,
                medicineId: paracetamolId,
                quantity: 1,
              ),
            ],
          ),
          throwsA(
            isA<AppException>().having(
              (e) => e.code,
              'code',
              'MEDICINE_IDENTITY_MISMATCH',
            ),
          ),
        );

        // 3. Xác nhận người dùng chọn gợi ý lệch đơn vị & tương tự thành phần -> CONFIRMED!
        final confirmed = await service.confirm(
          prescriptionId: prescriptionId,
          userId: userId,
          items: [
            ConfirmItemInput(
              itemId: canxiItem.id,
              medicineId: canxiId,
              quantity: 1,
            ),
            ConfirmItemInput(
              itemId: losartanItem.id,
              medicineId: losartanId,
              quantity: 2,
            ),
            ConfirmItemInput(
              itemId: comboItem.id,
              medicineId: comboEcId,
              quantity: 1,
            ),
            ConfirmItemInput(
              itemId: acidItem.id,
              medicineId: vitCId,
              quantity: 1,
            ),
            ConfirmItemInput(
              itemId: paraItem.id,
              medicineId: paracetamolId,
              quantity: 1,
            ),
          ],
        );

        expect(confirmed.status, PrescriptionStatus.confirmed);
        expect(confirmed.items[1].status, PrescriptionItemStatus.confirmed);
        expect(confirmed.items[1].medicineId, losartanId);
        expect(confirmed.items[1].confirmedQuantity, 2);
        expect(confirmed.items[1].unitMismatch, isTrue);
        expect(confirmed.items[2].status, PrescriptionItemStatus.confirmed);
        expect(confirmed.items[2].medicineId, comboEcId);
        expect(confirmed.items[4].confirmedQuantity, 1);
      } finally {
        for (final pId in createdPrescriptionIds) {
          await db.query(
            'DELETE FROM prescription_items WHERE prescription_id = ?',
            [pId],
          );
          await db.query('DELETE FROM prescriptions WHERE id = ?', [pId]);
        }
        for (final mId in insertedMedicineIds) {
          await db.query('DELETE FROM inventory WHERE medicine_id = ?', [mId]);
          await db.query('DELETE FROM medicines WHERE id = ?', [mId]);
        }
        await db.query('DELETE FROM users WHERE id = ?', [userId]);
        await db.close();
      }
    },
  );

  test(
    'Kịch bản đơn thuốc bệnh viện 6 dòng (4 khớp trực tiếp, 1 cùng hoạt chất VertiCare, 1 NOT_FOUND Letrofam)',
    () async {
      final config = AppConfig.loadSync();
      final db = Database(config);
      final dbNameResult = await db.query('SELECT DATABASE() AS db');
      final currentDb = dbNameResult.first['db']?.toString();
      if (Platform.environment['V5_DB_INTEGRATION'] != '1' ||
          currentDb != 'ai_pharmacy_test') {
        markTestSkipped(
          'Cần chạy với MYSQL_DATABASE=ai_pharmacy_test và V5_DB_INTEGRATION=1',
        );
        return;
      }

      final stamp = DateTime.now().microsecondsSinceEpoch;
      final roleRow = await db.query("SELECT id FROM roles WHERE name = 'USER'");
      final roleId = (roleRow.first['id'] as num).toInt();
      final userInsert = await db.query(
        'INSERT INTO users (full_name, email, password_hash, role_id) '
        "VALUES ('Hospital Demo Buyer', ?, 'test-hash', ?)",
        ['hospital-demo-$stamp@example.test', roleId],
      );
      final userId = userInsert.insertedId;
      final createdPrescriptionIds = <int>[];

      Future<int> findMedicineIdByExactName(String exactName) async {
        final rows = await db.query(
          'SELECT id FROM medicines WHERE name = ? AND is_active = 1 LIMIT 1',
          [exactName],
        );
        expect(rows.isNotEmpty, isTrue, reason: 'Thiếu thuốc demo $exactName');
        return (rows.first['id'] as num).toInt();
      }

      try {
        final nitidineId = await findMedicineIdByExactName('NITIDINE 150mg');
        final calcolifeId =
            await findMedicineIdByExactName('Calcolife 65mg/ml; 10ml');
        final neosaminId =
            await findMedicineIdByExactName('Neosamin forte 500mg; 20mg');
        final eudexfenId =
            await findMedicineIdByExactName('Eu-dexfen 25mg Oral Solution');
        final verticareId = await findMedicineIdByExactName('VertiCare 500mg');

        final aiStub = _StubAiServiceClient(config, [
          const AiDetectedMedicine(
            name: '1/ Nizatidin NITIDINE 150mg',
            strength: '150mg',
            quantity: 10,
            unit: 'Ống',
          ),
          const AiDetectedMedicine(
            name: '2/ Calci lactat pentahydrat Calcolife 65mg/ml; 10ml',
            strength: '65mg',
            quantity: 30,
            unit: 'Ống',
          ),
          const AiDetectedMedicine(
            name:
                '3/ Glucosamin hydroclorid; Natri chondroitin sulfat Neosamin forte 500mg; 20mg x 30 viên',
            strength: '500mg',
            quantity: null,
          ),
          const AiDetectedMedicine(
            name: '4/ Dexketoprofen Eu-dexfen 25mg Oral Solution 25mg',
            strength: '25mg',
            quantity: 10,
            unit: 'Gói',
          ),
          const AiDetectedMedicine(
            name: '5/ Vinpocetin Letrofam 10mg',
            strength: '10mg',
            quantity: 20,
            unit: 'Viên',
          ),
          const AiDetectedMedicine(
            name: '6/ Acetylleucine Tanganil 500mg 500mg',
            strength: '500mg',
            quantity: 20,
            unit: 'Viên',
          ),
        ]);

        final service = PrescriptionService(db: db, aiClient: aiStub);
        final rx1Id = await service.createFromImage(
          userId: userId,
          imagePath: 'uploads/prescriptions/hosp1-$stamp.jpg',
          imageUrl: 'uploads/prescriptions/hosp1-$stamp.jpg',
        );
        createdPrescriptionIds.add(rx1Id);

        final detail = await service.findById(rx1Id, userId: userId);
        expect(detail, isNotNull);
        expect(detail!.items.length, 6);

        // 1. NITIDINE 150mg (10 Ống ÷ 10 ống/Hộp -> 1 Hộp)
        final nitidine = detail.items[0];
        expect(nitidine.status, PrescriptionItemStatus.partialMatch);
        expect(nitidine.medicineId, isNull);
        expect(nitidine.unitMismatch, isTrue);
        expect(nitidine.suggestions.first.medicineId, nitidineId);
        expect(nitidine.suggestions.first.suggestedConvertedQuantity, 1);

        // 2. Calcolife 65mg/ml; 10ml (30 Ống ÷ 20 ống/Hộp -> 2 Hộp)
        final calcolife = detail.items[1];
        expect(calcolife.status, PrescriptionItemStatus.partialMatch);
        expect(calcolife.medicineId, isNull);
        expect(calcolife.unitMismatch, isTrue);
        expect(calcolife.suggestions.first.medicineId, calcolifeId);
        expect(calcolife.suggestions.first.suggestedConvertedQuantity, 2);

        // 3. Neosamin forte (inline "x 30 viên" được tách sạch -> 1 Hộp)
        final neosamin = detail.items[2];
        expect(
          neosamin.detectedName,
          '3/ Glucosamin hydroclorid; Natri chondroitin sulfat Neosamin forte 500mg; 20mg',
        );
        expect(neosamin.detectedQuantity, 30);
        expect(neosamin.detectedUnit, 'Viên');
        expect(neosamin.status, PrescriptionItemStatus.partialMatch);
        expect(neosamin.medicineId, isNull);
        expect(neosamin.unitMismatch, isTrue);
        expect(neosamin.suggestions.first.medicineId, neosaminId);
        expect(neosamin.suggestions.first.suggestedConvertedQuantity, 1);

        // 4. Eu-dexfen 25mg Oral Solution (10 Gói ÷ 10 gói/Hộp -> 1 Hộp)
        final eudexfen = detail.items[3];
        expect(eudexfen.status, PrescriptionItemStatus.partialMatch);
        expect(eudexfen.medicineId, isNull);
        expect(eudexfen.unitMismatch, isTrue);
        expect(eudexfen.suggestions.first.medicineId, eudexfenId);
        expect(eudexfen.suggestions.first.suggestedConvertedQuantity, 1);

        // 5. Vinpocetin Letrofam 10mg -> NOT_FOUND hoàn toàn, không gợi ý bừa 10mg
        final vinpocetin = detail.items[4];
        expect(vinpocetin.status, PrescriptionItemStatus.notFound);
        expect(vinpocetin.medicineId, isNull);
        expect(vinpocetin.suggestions, isEmpty);

        // 6. Acetylleucine Tanganil 500mg -> KHÔNG auto-match, gợi ý VertiCare 500mg Cùng hoạt chất
        final acetyl = detail.items[5];
        expect(acetyl.status, PrescriptionItemStatus.notFound);
        expect(acetyl.medicineId, isNull);
        expect(acetyl.suggestionNotice, kIngredientSafetyNotice);
        expect(acetyl.suggestions, isNotEmpty);
        expect(acetyl.suggestions.first.medicineId, verticareId);
        expect(acetyl.suggestions.first.matchType, 'SAME_INGREDIENT');
        expect(acetyl.suggestions.first.matchLabel, 'Cùng hoạt chất');
        expect(acetyl.suggestions.first.unitMismatch, isTrue);
        expect(acetyl.suggestions.first.suggestedConvertedQuantity, 1);

        // Xác nhận đơn 1: chọn VertiCare 500mg cho dòng 6, bỏ qua dòng 5.
        final confirmedPick = await service.confirm(
          prescriptionId: rx1Id,
          userId: userId,
          items: [
            ConfirmItemInput(
              itemId: nitidine.id,
              medicineId: nitidineId,
              quantity: 1,
            ),
            ConfirmItemInput(
              itemId: calcolife.id,
              medicineId: calcolifeId,
              quantity: 2,
            ),
            ConfirmItemInput(
              itemId: neosamin.id,
              medicineId: neosaminId,
              quantity: 1,
            ),
            ConfirmItemInput(
              itemId: eudexfen.id,
              medicineId: eudexfenId,
              quantity: 1,
            ),
            ConfirmItemInput(itemId: vinpocetin.id, medicineId: null, quantity: 0),
            ConfirmItemInput(
              itemId: acetyl.id,
              medicineId: verticareId,
              quantity: 1,
            ),
          ],
        );
        expect(confirmedPick.status, PrescriptionStatus.confirmed);
        expect(confirmedPick.items[4].status, PrescriptionItemStatus.rejected);
        expect(confirmedPick.items[5].status, PrescriptionItemStatus.confirmed);
        expect(confirmedPick.items[5].medicineId, verticareId);
        expect(confirmedPick.items[5].confirmedQuantity, 1);

        // Xác nhận đơn 2: từ chối cả dòng 5 và dòng 6 (chỉ giữ 4 dòng khớp).
        final rx2Id = await service.createFromImage(
          userId: userId,
          imagePath: 'uploads/prescriptions/hosp2-$stamp.jpg',
          imageUrl: 'uploads/prescriptions/hosp2-$stamp.jpg',
        );
        createdPrescriptionIds.add(rx2Id);
        final detail2 = (await service.findById(rx2Id, userId: userId))!;
        final confirmedReject = await service.confirm(
          prescriptionId: rx2Id,
          userId: userId,
          items: [
            ConfirmItemInput(
              itemId: detail2.items[0].id,
              medicineId: nitidineId,
              quantity: 1,
            ),
            ConfirmItemInput(
              itemId: detail2.items[1].id,
              medicineId: calcolifeId,
              quantity: 2,
            ),
            ConfirmItemInput(
              itemId: detail2.items[2].id,
              medicineId: neosaminId,
              quantity: 1,
            ),
            ConfirmItemInput(
              itemId: detail2.items[3].id,
              medicineId: eudexfenId,
              quantity: 1,
            ),
            ConfirmItemInput(
              itemId: detail2.items[4].id,
              medicineId: null,
              quantity: 0,
            ),
            ConfirmItemInput(
              itemId: detail2.items[5].id,
              medicineId: null,
              quantity: 0,
            ),
          ],
        );
        expect(confirmedReject.status, PrescriptionStatus.confirmed);
        expect(
          confirmedReject.items[4].status,
          PrescriptionItemStatus.rejected,
        );
        expect(
          confirmedReject.items[5].status,
          PrescriptionItemStatus.rejected,
        );

        // Đơn 3: kiểm tra khử trùng dòng 4/ (bỏ bản thiếu SL/nhiễu),
        // lỗi OCR Asytvilleucine -> vẫn gợi ý VertiCare 500mg Cùng hoạt chất,
        // và Yinyocein Letrofam 10 mắng -> NOT_FOUND rỗng gợi ý.
        final garbledAiStub = _StubAiServiceClient(config, [
          const AiDetectedMedicine(
            name: 'Dexketoprofen En-dexfen 35mmonous',
            quantity: null,
            rawText: '14/ Dexketoprofen En-dexfen 35mmonous',
            bbox: [40, 560, 720, 620],
          ),
          const AiDetectedMedicine(
            name: '4/ Dexketoprofen Eu-dexfen 25mg Oral Solution 25mg | x 10 gói',
            strength: '25mg',
            quantity: null,
            rawText: '4/ Dexketoprofen Eu-dexfen 25mg Oral Solution 25mg | x 10 gói',
            bbox: [40, 595, 720, 650],
          ),
          const AiDetectedMedicine(
            name: '5// Yinyocein Letrofam 10 mắng ? chiều) sau án | x 20 viên',
            quantity: null,
            rawText: '5// Yinyocein Letrofam 10 mắng ? chiều) sau án | x 20 viên',
            bbox: [40, 655, 720, 710],
          ),
          const AiDetectedMedicine(
            name: "G' Asytvilleucine Tanganil 500mg 500mly sau Ấn | x 20 viên",
            strength: '500mg',
            quantity: null,
            rawText: "G' Asytvilleucine Tanganil 500mg 500mly sau Ấn | x 20 viên",
            bbox: [40, 715, 720, 770],
          ),
        ]);
        final garbledService = PrescriptionService(db: db, aiClient: garbledAiStub);
        final rx3Id = await garbledService.createFromImage(
          userId: userId,
          imagePath: 'uploads/prescriptions/hosp3-$stamp.jpg',
          imageUrl: 'uploads/prescriptions/hosp3-$stamp.jpg',
        );
        createdPrescriptionIds.add(rx3Id);

        final detail3 = (await garbledService.findById(rx3Id, userId: userId))!;
        // Còn đúng 3 dòng sau khi gộp 2 box trùng ở mục 4/
        expect(detail3.items.length, 3);

        final dedupEu = detail3.items[0];
        expect(dedupEu.detectedQuantity, 10);
        expect(dedupEu.detectedUnit, 'Gói');
        expect(dedupEu.status, PrescriptionItemStatus.partialMatch);
        expect(dedupEu.medicineId, isNull);
        expect(dedupEu.suggestions.first.medicineId, eudexfenId);
        expect(dedupEu.suggestions.first.suggestedConvertedQuantity, 1);

        final letrofamNoise = detail3.items[1];
        expect(letrofamNoise.detectedQuantity, 20);
        expect(letrofamNoise.detectedUnit, 'Viên');
        expect(letrofamNoise.status, PrescriptionItemStatus.notFound);
        expect(letrofamNoise.medicineId, isNull);
        expect(letrofamNoise.suggestions, isEmpty);

        final garbledAcetyl = detail3.items[2];
        expect(garbledAcetyl.detectedQuantity, 20);
        expect(garbledAcetyl.detectedUnit, 'Viên');
        expect(garbledAcetyl.status, isNot(PrescriptionItemStatus.matched));
        expect(garbledAcetyl.medicineId, isNull);
        expect(garbledAcetyl.suggestionNotice, kIngredientSafetyNotice);
        expect(garbledAcetyl.suggestions, isNotEmpty);
        expect(garbledAcetyl.suggestions.first.medicineId, verticareId);
        expect(garbledAcetyl.suggestions.first.matchType, 'SAME_INGREDIENT');
        expect(garbledAcetyl.suggestions.first.matchLabel, 'Cùng hoạt chất');
        expect(garbledAcetyl.suggestions.first.suggestedConvertedQuantity, 1);

        final confirmedGarbled = await garbledService.confirm(
          prescriptionId: rx3Id,
          userId: userId,
          items: [
            ConfirmItemInput(
              itemId: dedupEu.id,
              medicineId: eudexfenId,
              quantity: 1,
            ),
            ConfirmItemInput(
              itemId: letrofamNoise.id,
              medicineId: null,
              quantity: 0,
            ),
            ConfirmItemInput(
              itemId: garbledAcetyl.id,
              medicineId: verticareId,
              quantity: 1,
            ),
          ],
        );
        expect(confirmedGarbled.status, PrescriptionStatus.confirmed);
        expect(confirmedGarbled.items[2].medicineId, verticareId);
        expect(confirmedGarbled.items[2].status, PrescriptionItemStatus.confirmed);

        // Đơn 4 (kịch bản Đơn #32 thực tế): có phần đầu hành chính (Họ tên, Địa chi/Chân đoán,
        // mốc "Thuốc điều trị:") và chân trang ("Lời dặn", "Tổng đài") + 6 thuốc thật.
        final rx32AiStub = _StubAiServiceClient(config, [
          const AiDetectedMedicine(
            name: 'Họ tên BN: TRẦN THỊ HẰNG',
            quantity: null,
            rawText: 'Họ tên BN: TRẦN THỊ HẰNG',
            bbox: [20, 180, 700, 215],
          ),
          const AiDetectedMedicine(
            name: 'Địa chi: Tố 3, Yên Thế, Pleiku, Gia Lai',
            quantity: null,
            rawText:
                'Địa chi: Tố 3, Yên Thế, Pleiku, Gia Lai\nChân đoán: Thoát vị đĩa đệm',
            bbox: [20, 240, 700, 310],
          ),
          const AiDetectedMedicine(
            name: 'Thược điều trị:',
            quantity: null,
            rawText: 'Thược điều trị:',
            bbox: [20, 315, 300, 345],
          ),
          const AiDetectedMedicine(
            name: 'Nizatidin NITIDINE 150mg',
            strength: '150mg',
            quantity: 10,
            unit: 'Ống',
            rawText:
                '1/Nizatidin NITIDINE 150mg | x 10 ống\nNgày uống sáng 1 ống trước ăn 30 phút',
            bbox: [40, 360, 700, 420],
          ),
          const AiDetectedMedicine(
            name: 'Calci lactat pentahydrat Calcolife 65mg/ml; 10ml',
            strength: '65mg',
            quantity: 30,
            unit: 'Ống',
            rawText: 'Q/Calci lactat pentahydrat Calcolife 65mg/ml; 10ml | x 30 ống',
            bbox: [40, 425, 700, 485],
          ),
          const AiDetectedMedicine(
            name:
                'Glucosamin hydroclorid; natri chondroitin sulfat Neosamin forte 500mg; 20mg',
            strength: '500mg',
            quantity: 30,
            unit: 'Viên',
            rawText:
                'Glucosamin hydroclorid; natri chondroitin sulfat Neosamin forte 500mg; 20mg x 30 viên',
            bbox: [40, 490, 700, 550],
          ),
          const AiDetectedMedicine(
            name: 'Dexketoprofen Eu-dexfen 25mg Oral Solution 25mg',
            strength: '25mg',
            quantity: 10,
            unit: 'Gói',
            rawText: '4/Dexketoprofen Eu-dexfen 25mg Oral Solution 25mg | x 10 gói',
            bbox: [40, 555, 700, 615],
          ),
          const AiDetectedMedicine(
            name: 'Vinpocetin Letrofam 10mg',
            strength: '10mg',
            quantity: 20,
            unit: 'Viên',
            rawText: '5/ Vinpocetin Letrofam 10mg | x 20 viên',
            bbox: [40, 620, 700, 680],
          ),
          const AiDetectedMedicine(
            name: 'Acetylleurine Tanganil 500mg 500m',
            strength: '500mg',
            quantity: 20,
            unit: 'Viên',
            rawText: 'Gl Acetylleurine Tanganil 500mg 500m) sau An | x 20 viên',
            bbox: [40, 685, 700, 745],
          ),
          const AiDetectedMedicine(
            name: 'Lời dặn: Khám lại xin mang theo đơn này',
            quantity: null,
            rawText: 'Lời dặn: Khám lại xin mang theo đơn này\nTổng đài 1900',
            bbox: [40, 820, 700, 880],
          ),
        ]);
        final rx32Service = PrescriptionService(db: db, aiClient: rx32AiStub);
        final rx32Id = await rx32Service.createFromImage(
          userId: userId,
          imagePath: 'uploads/prescriptions/rx32-$stamp.jpg',
          imageUrl: 'uploads/prescriptions/rx32-$stamp.jpg',
        );
        createdPrescriptionIds.add(rx32Id);

        final detail32 = (await rx32Service.findById(rx32Id, userId: userId))!;
        // Toàn bộ phần đầu hành chính & chân trang bị loại -> còn đúng 6 dòng thuốc.
        expect(detail32.items.length, 6);
        expect(detail32.inStockCount, 4);

        final rx32Nitidine = detail32.items[0];
        expect(rx32Nitidine.detectedName, 'Nizatidin NITIDINE 150mg');
        expect(rx32Nitidine.status, PrescriptionItemStatus.partialMatch);
        expect(rx32Nitidine.unitMismatch, isTrue);
        expect(rx32Nitidine.suggestions, isNotEmpty);
        expect(rx32Nitidine.suggestions.first.medicineId, nitidineId);
        expect(rx32Nitidine.suggestions.first.suggestedConvertedQuantity, 1);

        // Acetylleurine (typo r->c) vẫn gợi ý VertiCare 500mg Cùng hoạt chất.
        final rx32Acetyl = detail32.items[5];
        expect(rx32Acetyl.suggestions, isNotEmpty);
        expect(rx32Acetyl.suggestions.first.medicineId, verticareId);
        expect(rx32Acetyl.suggestions.first.matchType, 'SAME_INGREDIENT');
      } finally {
        for (final pId in createdPrescriptionIds) {
          await db.query(
            'DELETE FROM prescription_items WHERE prescription_id = ?',
            [pId],
          );
          await db.query('DELETE FROM prescriptions WHERE id = ?', [pId]);
        }
        await db.query('DELETE FROM users WHERE id = ?', [userId]);
        await db.close();
      }
    },
  );
}
