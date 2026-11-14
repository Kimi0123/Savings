import 'dart:io';

import 'vectors/approval_rules_vectors.dart';
import 'vectors/due_dates_vectors.dart';
import 'vectors/json_formatter.dart';
import 'vectors/ledger_math_vectors.dart';
import 'vectors/obligation_status_vectors.dart';
import 'vectors/payment_reference_vectors.dart';
import 'vectors/reports_vectors.dart';
import 'vectors/transaction_validation_vectors.dart';

Future<void> main() async {
  final outDir = Directory('test/vectors');
  if (!outDir.existsSync()) {
    outDir.createSync(recursive: true);
  }

  final generators = <String, Future<Map<String, dynamic>> Function()>{
    'ledger_math': () async => buildLedgerMathVectors(),
    'due_dates': () async => buildDueDatesVectors(),
    'obligation_status': () async => buildObligationStatusVectors(),
    'approval_rules': () => buildApprovalRulesVectors(),
    'transaction_validation': () => buildTransactionValidationVectors(),
    'payment_reference': () => buildPaymentReferenceVectors(),
    'reports': () async => buildReportsVectors(),
  };

  stdout.writeln('Generating golden test vectors...');

  for (final entry in generators.entries) {
    final domain = entry.key;
    final file = File('${outDir.path}/$domain.json');
    try {
      final data = await entry.value();
      final cases = data['cases'] as List;
      final jsonStr = formatDeterministicJson(data);
      file.writeAsStringSync(jsonStr);
      stdout.writeln('  ✓ $domain.json (${cases.length} cases)');
    } catch (e, st) {
      stderr.writeln('  ✗ Error generating $domain: $e\n$st');
      exit(1);
    }
  }

  stdout.writeln('All test vectors generated successfully.');
}
