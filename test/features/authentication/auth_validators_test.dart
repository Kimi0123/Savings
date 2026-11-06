import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/features/authentication/domain/auth_validators.dart';

void main() {
  group('AuthValidators', () {
    group('validateEmail', () {
      test('empty and whitespace values return "Enter your email"', () {
        expect(validateEmail(null), 'Enter your email');
        expect(validateEmail(''), 'Enter your email');
        expect(validateEmail('   '), 'Enter your email');
      });

      test('malformed email formats return "Enter a valid email address"', () {
        expect(validateEmail('plainaddress'), 'Enter a valid email address');
        expect(
          validateEmail('@missingusername.com'),
          'Enter a valid email address',
        );
        expect(validateEmail('username@.com'), 'Enter a valid email address');
        expect(validateEmail('username@com'), 'Enter a valid email address');
        expect(
          validateEmail('username@domain.'),
          'Enter a valid email address',
        );
        expect(
          validateEmail('user name@example.com'),
          'Enter a valid email address',
        );
      });

      test('length boundaries at 254 and 255 characters', () {
        // Construct 254-character email: localPart(64) + @ + domain(185) + .com(4) = 254
        final local64 = 'a' * 64;
        final domain185 = '${'b' * 185}.com';
        final valid254 = '$local64@$domain185';
        expect(valid254.length, 254);
        expect(validateEmail(valid254), isNull);

        final invalid255 = 'x$valid254';
        expect(invalid255.length, 255);
        expect(validateEmail(invalid255), 'Enter a valid email address');
      });

      test('valid email formats return null', () {
        expect(validateEmail('nirvan@example.com'), isNull);
        expect(validateEmail('user.name+tag@domain.co.uk'), isNull);
        expect(validateEmail('  nirvan@example.com  '), isNull);
      });
    });

    group('validateLoginPassword', () {
      test('empty values return "Enter your password"', () {
        expect(validateLoginPassword(null), 'Enter your password');
        expect(validateLoginPassword(''), 'Enter your password');
      });

      test('does not enforce strength on login passwords', () {
        expect(validateLoginPassword('123'), isNull);
        expect(validateLoginPassword('short'), isNull);
        expect(validateLoginPassword('Demo@1234'), isNull);
      });
    });

    group('validateName', () {
      test('empty and whitespace values return "Enter your name"', () {
        expect(validateName(null), 'Enter your name');
        expect(validateName(''), 'Enter your name');
        expect(validateName('   '), 'Enter your name');
      });

      test('length boundaries at 2 and 60 characters', () {
        expect(validateName('a'), 'Name must be 2 to 60 characters');
        expect(validateName('ab'), isNull);
        expect(validateName('a' * 60), isNull);
        expect(validateName('a' * 61), 'Name must be 2 to 60 characters');
      });

      test('valid names return null', () {
        expect(validateName('Nirvan'), isNull);
        expect(validateName('  Aayush Shrestha  '), isNull);
      });
    });

    group('validateNewPassword', () {
      test(
        'empty or shorter than 8 characters returns "Use at least 8 characters"',
        () {
          expect(validateNewPassword(null), 'Use at least 8 characters');
          expect(validateNewPassword(''), 'Use at least 8 characters');
          expect(validateNewPassword('Pass1'), 'Use at least 8 characters');
          expect(validateNewPassword('1234567'), 'Use at least 8 characters');
        },
      );

      test('boundary at 8 and 128 characters', () {
        // 8 characters with letter + digit
        expect(validateNewPassword('Passw0rd'), isNull);

        // 128 characters with letter + digit
        final valid128 = '${'A' * 127}1';
        expect(valid128.length, 128);
        expect(validateNewPassword(valid128), isNull);

        // 129 characters exceeds max
        final invalid129 = '${'A' * 128}1';
        expect(invalid129.length, 129);
        expect(validateNewPassword(invalid129), isNotNull);
      });

      test('requires at least one letter and at least one digit', () {
        expect(
          validateNewPassword('123456789'),
          'Include a letter and a number',
        );
        expect(
          validateNewPassword('abcdefghij'),
          'Include a letter and a number',
        );
        expect(
          validateNewPassword('!@#\$%^&*()'),
          'Include a letter and a number',
        );
        expect(validateNewPassword('ValidPass1'), isNull);
        expect(validateNewPassword('Demo@1234'), isNull);
      });
    });

    group('validateConfirmPassword', () {
      test('mismatching passwords return "Passwords do not match"', () {
        expect(
          validateConfirmPassword(null, 'Demo@1234'),
          'Passwords do not match',
        );
        expect(
          validateConfirmPassword('', 'Demo@1234'),
          'Passwords do not match',
        );
        expect(
          validateConfirmPassword('Demo@9999', 'Demo@1234'),
          'Passwords do not match',
        );
      });

      test('matching passwords return null', () {
        expect(validateConfirmPassword('Demo@1234', 'Demo@1234'), isNull);
      });
    });
  });
}
