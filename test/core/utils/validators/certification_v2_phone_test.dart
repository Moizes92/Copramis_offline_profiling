import 'package:copramis_tool/app/core/utils/validators/certification_v2_phone.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CertificationV2Phone', () {
    test('validates Tanzania 06 and 07 local mobile numbers', () {
      expect(CertificationV2Phone.validate('0712345678'), isNull);
      expect(CertificationV2Phone.validate('0612345678'), isNull);
    });

    test('rejects invalid prefixes and lengths', () {
      expect(CertificationV2Phone.validate('0512345678'), isNotNull);
      expect(CertificationV2Phone.validate('071234567'), isNotNull);
      expect(CertificationV2Phone.validate('07123456789'), isNotNull);
      expect(CertificationV2Phone.validate(''), isNotNull);
      expect(CertificationV2Phone.validate('', required: false), isNull);
      expect(CertificationV2Phone.validate('0', required: false), isNull);
    });

    test('maps between local display and canonical storage format', () {
      expect(CertificationV2Phone.canonical('0712345678'), '255712345678');
      expect(CertificationV2Phone.canonical('0612345678'), '255612345678');
      expect(CertificationV2Phone.localDisplay('255712345678'), '0712345678');
      expect(CertificationV2Phone.localDisplay('255612345678'), '0612345678');
    });
  });
}
