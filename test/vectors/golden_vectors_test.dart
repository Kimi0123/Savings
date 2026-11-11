import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/vectors/approval_rules_vectors.dart';
import '../../tool/vectors/due_dates_vectors.dart';
import '../../tool/vectors/json_formatter.dart';
import '../../tool/vectors/ledger_math_vectors.dart';
import '../../tool/vectors/obligation_status_vectors.dart';
import '../../tool/vectors/payment_reference_vectors.dart';
import '../../tool/vectors/reports_vectors.dart';
import '../../tool/vectors/transaction_validation_vectors.dart';

bool _deepEquals(dynamic a, dynamic b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key)) return false;
      if (!_deepEquals(a[key], b[key])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_deepEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

void _assertNoDoubles(dynamic node, String path) {
  if (node is double) {
    fail('Forbidden double value found at $path: $node (integers only)');
  }
  if (node is Map) {
    for (final entry in node.entries) {
      _assertNoDoubles(entry.value, '$path.${entry.key}');
    }
  } else if (node is List) {
    for (var i = 0; i < node.length; i++) {
      _assertNoDoubles(node[i], '$path[$i]');
    }
  }
}

void main() {
  final domains = <String, Future<Map<String, dynamic>> Function()>{
    'ledger_math': () async => buildLedgerMathVectors(),
    'due_dates': () async => buildDueDatesVectors(),
    'obligation_status': () async => buildObligationStatusVectors(),
    'approval_rules': () => buildApprovalRulesVectors(),
    'transaction_validation': () => buildTransactionValidationVectors(),
    'payment_reference': () => buildPaymentReferenceVectors(),
    'reports': () async => buildReportsVectors(),
  };

  group('Golden test vectors drift test', () {
    for (final entry in domains.entries) {
      final domain = entry.key;
      final generator = entry.value;

      test(
        '$domain.json matches in-memory domain builders and structural rules',
        () async {
          final file = File('test/vectors/$domain.json');
          expect(
            file.existsSync(),
            isTrue,
            reason: 'Missing vector file: ${file.path}',
          );

          final rawContent = file.readAsStringSync();

          // 1. Structural rule: file must end with trailing newline
          expect(
            rawContent.endsWith('\n'),
            isTrue,
            reason: '$domain.json must end with a trailing newline',
          );

          final decoded = jsonDecode(rawContent);

          // 2. Structural rule: schemaVersion must be 1
          expect(
            decoded['schemaVersion'],
            1,
            reason: '$domain.json schemaVersion must be 1',
          );

          // 3. Structural rule: domain field matches
          expect(decoded['domain'], domain);

          // 4. Structural rule: no double values anywhere
          _assertNoDoubles(decoded, domain);

          // 5. Structural rule: case names unique per file
          final committedCases = decoded['cases'] as List;
          final caseNames = <String>{};
          for (final item in committedCases) {
            final c = item as Map<String, dynamic>;
            final name = c['name'] as String;
            expect(
              caseNames.add(name),
              isTrue,
              reason: 'Duplicate case name "$name" in $domain.json',
            );
          }

          // 6. Drift check: compare against in-memory generator
          final generatedData = await generator();
          final generatedCases = generatedData['cases'] as List;

          expect(
            committedCases.length,
            generatedCases.length,
            reason:
                'Case count mismatch in $domain.json: committed has ${committedCases.length}, '
                'in-memory generator produced ${generatedCases.length}. '
                'Run `dart run tool/generate_test_vectors.dart` to regenerate.',
          );

          final generatedByName = {
            for (final c in generatedCases)
              (c as Map<String, dynamic>)['name']: c,
          };

          for (final item in committedCases) {
            final committedCase = item as Map<String, dynamic>;
            final caseName = committedCase['name'] as String;
            final generatedCase = generatedByName[caseName];

            if (generatedCase == null) {
              fail(
                'Case "$caseName" present in committed $domain.json but missing from in-memory generator. '
                'Run `dart run tool/generate_test_vectors.dart` to regenerate.',
              );
            }

            final committedCanonical = canonicalize(committedCase);
            final generatedCanonical = canonicalize(generatedCase);

            if (!_deepEquals(committedCanonical, generatedCanonical)) {
              fail(
                'Drift detected in $domain.json at case "$caseName"!\n'
                'Committed: ${jsonEncode(committedCanonical)}\n'
                'Generated: ${jsonEncode(generatedCanonical)}\n'
                'Run `dart run tool/generate_test_vectors.dart` to regenerate.',
              );
            }
          }
        },
      );
    }
  });
}
