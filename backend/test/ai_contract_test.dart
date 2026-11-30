import 'package:backend/src/services/ai_service_client.dart';
import 'package:test/test.dart';

void main() {
  test('v2 keeps unknown quantity null and raw fields', () {
    final medicine = AiDetectedMedicine.fromJson({
      'row_id': 'row_001',
      'name': 'Paracetamol 500mg',
      'strength': '500mg',
      'quantity': null,
      'unit': null,
      'raw_text': 'Paracetamol 500mg',
      'warnings': ['QUANTITY_UNCERTAIN'],
    });
    expect(medicine.quantity, isNull);
    expect(medicine.strength, '500mg');
    expect(medicine.warnings, contains('QUANTITY_UNCERTAIN'));
  });
}
