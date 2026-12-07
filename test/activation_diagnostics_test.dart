import 'package:bluebubbles/amb/activation_diagnostics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('redactSensitive', () {
    test('redacts emails, tokens, blobs, phones', () {
      expect(redactSensitive('login for alex.smith@example.com failed'),
          contains('[email]'));
      expect(redactSensitive('Authorization: Bearer abc123def456ghi'),
          isNot(contains('abc123def456ghi')));
      expect(
          redactSensitive(
              'validation_data=TUJ4eHh4LXh4eHgteHh4eC14eHh4AAAAAAAA base64 blob'),
          contains('[blob]'));
      expect(redactSensitive('call +1 (415) 555-2671 now'), contains('[phone]'));
    });

    test('redacts long hex and serials', () {
      expect(redactSensitive('rom 0011223344556677889900aabbcc'),
          contains('[hex]'));
      expect(redactSensitive('serial C02ABC123DEF here'),
          isNot(contains('C02ABC123DEF')));
    });

    test('keeps ordinary words intact', () {
      expect(redactSensitive('Provider offline, retry'),
          'Provider offline, retry');
    });
  });

  group('classifyActivationError', () {
    ActivationStage stageOf(String e) => classifyActivationError(e).stage;

    test('provider offline', () {
      expect(stageOf('Relay device offline!'), ActivationStage.provider);
      expect(stageOf('error: DeviceNotFound'), ActivationStage.provider);
    });
    test('validation data', () {
      expect(stageOf('Fetching validation data failed (500) body'),
          ActivationStage.validationData);
      expect(stageOf('no offsets for 26.0/..../x86_64'),
          ActivationStage.validationData);
      expect(stageOf('this version is unsupported'),
          ActivationStage.validationData);
    });
    test('anisette', () {
      expect(stageOf('Anisette Error timeout!'), ActivationStage.anisette);
    });
    test('apple-side block and rate limit', () {
      expect(stageOf('Your iMessage access is temporarily disabled'),
          ActivationStage.appleBlocked);
      expect(stageOf('you are being rate-limited'),
          ActivationStage.rateLimited);
    });
    test('auth and 2fa', () {
      expect(stageOf('Enter the correct password'), ActivationStage.appleAuth);
      expect(stageOf('Failed to authenticate'), ActivationStage.appleAuth);
      expect(stageOf('please enter the 2fa verification code'),
          ActivationStage.twoFactor);
    });
    test('ids registration', () {
      expect(stageOf('Registration Error 6005'),
          ActivationStage.idsRegistration);
      expect(stageOf('Verification Failed'), ActivationStage.idsRegistration);
    });
    test('push and network', () {
      expect(stageOf('Aps connection failed. (xyz)'), ActivationStage.push);
      expect(stageOf('ConnectionClosed'), ActivationStage.network);
      expect(stageOf('TLS error handshake'), ActivationStage.network);
    });
    test('unknown falls through but is retryable', () {
      final diag = classifyActivationError('something totally unexpected');
      expect(diag.stage, ActivationStage.unknown);
      expect(diag.retryable, isTrue);
    });
    test('detail is redacted', () {
      final diag =
          classifyActivationError('Registration Error for bob@example.com');
      expect(diag.redactedDetail, contains('[email]'));
      expect(diag.redactedDetail, isNot(contains('bob@example.com')));
    });
  });
}
