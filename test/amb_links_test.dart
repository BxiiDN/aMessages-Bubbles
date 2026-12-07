import 'package:bluebubbles/amb/amb_links.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('normalizeRelayHost', () {
    test('adds https and strips trailing slash', () {
      expect(normalizeRelayHost('relay.example.com/'), 'https://relay.example.com');
      expect(normalizeRelayHost(' https://relay.example.com:8443/// '), 'https://relay.example.com:8443');
    });
    test('rejects empty and garbage', () {
      expect(normalizeRelayHost(null), isNull);
      expect(normalizeRelayHost(''), isNull);
      expect(normalizeRelayHost('ftp://relay.example.com'), isNull);
      expect(normalizeRelayHost('https://'), isNull);
    });
    test('plain http only for private hosts', () {
      expect(normalizeRelayHost('http://192.168.1.20:8000'), 'http://192.168.1.20:8000');
      expect(normalizeRelayHost('http://100.101.1.2:8000'), 'http://100.101.1.2:8000');
      expect(normalizeRelayHost('http://my-mac.local:8000'), 'http://my-mac.local:8000');
      expect(normalizeRelayHost('http://relay.example.com'), isNull);
    });
    test('drops query and fragment', () {
      expect(normalizeRelayHost('https://relay.example.com/?a=1#x'), 'https://relay.example.com');
    });
  });

  group('isPrivateHost', () {
    test('ranges', () {
      expect(isPrivateHost('10.0.0.1'), isTrue);
      expect(isPrivateHost('172.16.0.1'), isTrue);
      expect(isPrivateHost('172.32.0.1'), isFalse);
      expect(isPrivateHost('8.8.8.8'), isFalse);
      expect(isPrivateHost('localhost'), isTrue);
      expect(isPrivateHost('mac.tailnet-abc.ts.net'), isTrue);
    });
  });

  test('looksLikeRelayCode', () {
    expect(looksLikeRelayCode('AB12-CD34-EF56-GH78'), isTrue);
    expect(looksLikeRelayCode('AB12-CD34-EF56'), isFalse);
    expect(looksLikeRelayCode('MB1234-ABCD-EFGH-JKLM'), isFalse);
  });
}
