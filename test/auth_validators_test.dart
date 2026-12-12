import 'package:flutter_test/flutter_test.dart';
import 'package:hackathon/features/auth/auth_validators.dart';

void main() {
  group('AuthValidators.email', () {
    test('rejects empty and null', () {
      expect(AuthValidators.email(null), isNotNull);
      expect(AuthValidators.email(''), isNotNull);
      expect(AuthValidators.email('   '), isNotNull);
    });

    test('rejects malformed addresses', () {
      expect(AuthValidators.email('abc'), isNotNull);
      expect(AuthValidators.email('a@b'), isNotNull);
      expect(AuthValidators.email('a b@c.com'), isNotNull);
    });

    test('accepts valid addresses, trimming whitespace', () {
      expect(AuthValidators.email('student@comsats.edu.pk'), isNull);
      expect(AuthValidators.email('  a@b.co  '), isNull);
    });
  });

  group('AuthValidators.password', () {
    test('rejects empty and short passwords', () {
      expect(AuthValidators.password(null), isNotNull);
      expect(AuthValidators.password('12345'), isNotNull);
    });

    test('accepts 6+ characters', () {
      expect(AuthValidators.password('123456'), isNull);
    });
  });

  group('AuthValidators.displayName', () {
    test('rejects empty and overly long names', () {
      expect(AuthValidators.displayName(''), isNotNull);
      expect(AuthValidators.displayName('x' * 51), isNotNull);
    });

    test('accepts normal names', () {
      expect(AuthValidators.displayName('Danial Ahmed'), isNull);
    });
  });
}
