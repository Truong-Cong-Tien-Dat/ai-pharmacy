import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('explicit MYSQL_DATABASE overrides .env in a fresh process', () async {
    final result = await Process.run(
      Platform.resolvedExecutable,
      ['run', 'tool/print_database_name.dart'],
      environment: {
        ...Platform.environment,
        'MYSQL_DATABASE': 'ai_pharmacy_test',
      },
    );
    expect(result.exitCode, 0, reason: result.stderr.toString());
    expect(result.stdout.toString().trim(), 'ai_pharmacy_test');
  });
}
