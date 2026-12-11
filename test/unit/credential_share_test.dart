import 'package:flutter_test/flutter_test.dart';
import 'package:itsr_radiant/utils/credential_share.dart';

void main() {
  group('CredentialShare.build', () {
    test('includes name, url, employee number, password and instruction', () {
      final msg = CredentialShare.build(
        fullName: 'Budi Santoso',
        employeeNumber: 'EMP001',
        password: 'EMP001',
        appBaseUrl: 'https://itsr.example.test/',
      );
      expect(msg, contains('Halo Budi Santoso,'));
      expect(msg, contains('Login: https://itsr.example.test'));
      expect(msg, contains('Employee Number: EMP001'));
      expect(msg, contains('Password: EMP001'));
      expect(msg, contains('segera ganti password'));
    });

    test('omits greeting/url when empty', () {
      final msg = CredentialShare.build(
        fullName: ' ',
        employeeNumber: 'AB12',
        password: 'secret1',
      );
      expect(msg, isNot(contains('Halo')));
      expect(msg, isNot(contains('Login:')));
      expect(msg, contains('Employee Number: AB12'));
    });
  });

  group('initial password usability', () {
    test('employee number >= 6 chars is usable', () {
      expect(CredentialShare.initialPasswordUsable('EMP001'), isTrue);
      expect(CredentialShare.isUsablePassword('EMP001'), isTrue);
    });

    test('4-5 digit PIN employee number is usable', () {
      expect(CredentialShare.initialPasswordUsable('1234'), isTrue);
      expect(CredentialShare.initialPasswordUsable('12345'), isTrue);
    });

    test('short alphanumeric employee number is not usable', () {
      expect(CredentialShare.initialPasswordUsable('AB12'), isFalse);
      expect(CredentialShare.initialPasswordUsable('A1'), isFalse);
      expect(CredentialShare.isUsablePassword('short'), isFalse);
      expect(CredentialShare.isUsablePassword('123'), isFalse);
    });
  });
}
