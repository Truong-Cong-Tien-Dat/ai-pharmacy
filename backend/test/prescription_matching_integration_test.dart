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
}
