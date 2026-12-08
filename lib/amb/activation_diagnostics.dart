/// Activation / IDS-registration diagnostics for aMessages Bubbles.
///
/// Turns the raw error strings that bubble up from rustpush during Apple
/// Account login and IDS registration into a clear, stage-labelled result the
/// UI can show, **with credentials and tokens redacted**. This never changes
/// what the server accepts — it only makes failures legible for an
/// experimental build, so the user can tell an anisette problem from a
/// provider-offline problem from an Apple-side block.
///
/// Pure Dart (no Flutter imports) so it is unit-testable directly.
library;

/// The stage of the activation pipeline a failure is attributed to.
///
/// Mirrors the real pipeline: Apple Account auth (SRP + anisette) → validation
/// data (the one Apple-hardware-bound step, via the provider/relay) → IDS
/// registration → APNs push.
enum ActivationStage {
  relay,
  provider,
  validationData,
  anisette,
  appleAuth,
  twoFactor,
  accountSetup,
  idsRegistration,
  push,
  rateLimited,
  appleBlocked,
  network,
  unknown,
}

class ActivationDiagnostic {
  final ActivationStage stage;

  /// Short, human title for the stage (e.g. "Provider offline").
  final String title;

  /// One or two sentences on what it means and what to do. No credentials.
  final String message;

  /// Whether simply retrying (same inputs) can plausibly help.
  final bool retryable;

  /// The original error text, after redaction. Safe to show/copy/log.
  final String redactedDetail;

  const ActivationDiagnostic({
    required this.stage,
    required this.title,
    required this.message,
    required this.retryable,
    required this.redactedDetail,
  });

  /// `STAGE: title — message` (detail omitted); handy for logs.
  String get oneLine => "${stage.name}: $title — $message";
}

/// Remove things that could identify the account or be reused as a credential.
///
/// Redacts: e-mail addresses, bearer/PET tokens, `Authorization` values,
/// long base64/hex blobs (validation data, certs, keys), phone numbers, and
/// Apple-style 10–14 char serials. Deliberately errs toward over-redaction.
String redactSensitive(String input) {
  var s = input;
  // Bearer tokens (the value follows the word, not a : or =).
  s = s.replaceAll(
      RegExp(r'bearer\s+[^\s,;]+', caseSensitive: false), 'bearer [redacted]');
  // Authorization / token headers and key=value secrets.
  s = s.replaceAllMapped(
      RegExp(r'(authorization|x-apple-[a-z-]*token|pet|password|token|secret|cookie)\s*[:=]\s*[^\s,;]+',
          caseSensitive: false),
      (m) => '${m.group(1)}=[redacted]');
  // E-mail addresses.
  s = s.replaceAll(RegExp(r'\b[\w.+-]+@[\w-]+\.[\w.-]+\b'), '[email]');
  // Long hex blobs (serials, hashes, ROM/MLB) — before the base64 and phone
  // rules, since a long pure-hex run also matches both of those.
  s = s.replaceAll(RegExp(r'\b[0-9a-fA-F]{16,}\b'), '[hex]');
  // Long base64 / base64url blobs (validation data, certs, keys, PET).
  s = s.replaceAll(RegExp(r'[A-Za-z0-9+/_-]{24,}={0,2}'), '[blob]');
  // E.164-ish phone numbers (after hex, so a long digit run isn't mislabelled).
  s = s.replaceAll(RegExp(r'\+?\d[\d \-()]{7,}\d'), '[phone]');
  // Apple-style serials (10–14 uppercase alnum) that survived the above.
  s = s.replaceAll(RegExp(r'\b[0-9A-Z]{10,14}\b'), '[serial]');
  return s;
}

/// Classify a raw activation/registration error into a labelled diagnostic.
///
/// Matching is substring-based against the error strings rustpush emits
/// (see rustpush `src/error.rs`). Order matters: the most specific causes are
/// checked first.
ActivationDiagnostic classifyActivationError(Object error) {
  final raw = error.toString();
  final redacted = redactSensitive(raw);
  final l = raw.toLowerCase();

  ActivationDiagnostic d(ActivationStage stage, String title, String message,
          {bool retryable = false}) =>
      ActivationDiagnostic(
          stage: stage,
          title: title,
          message: message,
          retryable: retryable,
          redactedDetail: redacted);

  // --- Provider / validation data (the Apple-hardware-bound step) ---
  if (l.contains('relay device offline') || l.contains('devicenotfound')) {
    return d(ActivationStage.provider, 'Provider offline',
        'Your registration provider is not connected to the relay. Start it on your Apple device and make sure it shows a code, then retry.',
        retryable: true);
  }
  if (l.contains('fetching validation data failed') ||
      l.contains('no offsets') ||
      l.contains('unsupported')) {
    return d(ActivationStage.validationData, 'Validation data unavailable',
        'The provider is reachable but could not produce validation data. The most common cause is an unsupported macOS version on the provider. See docs/VALIDATION_DATA_AUDIT.md.',
        retryable: false);
  }
  if (l.contains('absinthe')) {
    return d(ActivationStage.validationData, 'Validation routine error',
        'The on-device validation routine (OpenAbsinthe) is not available in open-source builds; use a registration provider via your relay instead.',
        retryable: false);
  }

  // --- Anisette (Apple Account provisioning) ---
  if (l.contains('anisette')) {
    return d(ActivationStage.anisette, 'Anisette error',
        'Device-provisioning (anisette) failed. The anisette server may be down or unreachable. This is separate from validation data.',
        retryable: true);
  }

  // --- Apple-side blocks / rate limits ---
  if (l.contains('temporarily disabled') || l.contains('imft')) {
    return d(ActivationStage.appleBlocked, 'iMessage disabled by Apple',
        'Apple has temporarily disabled iMessage for this account. Follow Apple\'s unblock flow for an Apple device and try again later.',
        retryable: false);
  }
  if (l.contains('rate-limit') ||
      l.contains('rate limit') ||
      l.contains('does not have imessage')) {
    return d(ActivationStage.rateLimited, 'Rate-limited',
        'Apple is rate-limiting this account. Only time resolves it; reinstalling or reconfiguring can make it worse.',
        retryable: false);
  }

  // --- Apple Account auth / 2FA / account setup ---
  if (l.contains('trusted phone number')) {
    return d(ActivationStage.accountSetup, 'Account needs a phone number',
        'Add a trusted phone number to your Apple Account at account.apple.com, then try again.',
        retryable: false);
  }
  if (l.contains('enter the correct password') ||
      l.contains('entered incorrectly') ||
      l.contains('failed to authenticate') ||
      l.contains('authentication error') ||
      l.contains('authentication establishment')) {
    return d(ActivationStage.appleAuth, 'Sign-in failed',
        'Apple rejected the sign-in. Check the Apple Account and password, or sign in at account.apple.com first.',
        retryable: true);
  }
  if (l.contains('2fa') ||
      l.contains('two-factor') ||
      l.contains('verification code') ||
      l.contains('trusted device')) {
    return d(ActivationStage.twoFactor, 'Two-factor needed',
        'Enter the 6-digit code from one of your trusted Apple devices or SMS.',
        retryable: true);
  }

  // --- IDS registration / lookup ---
  if (l.contains('registration error')) {
    return d(ActivationStage.idsRegistration, 'IDS registration failed',
        'Apple refused the IDS registration. If this followed a validation-data step, the validation data may have been rejected or expired (it is valid ~15 minutes).',
        retryable: true);
  }
  if (l.contains('lookup error')) {
    return d(ActivationStage.idsRegistration, 'IDS lookup failed',
        'Could not look up the recipient/handle on Apple\'s IDS. Often transient.',
        retryable: true);
  }
  if (l.contains('verification failed')) {
    return d(ActivationStage.idsRegistration, 'Identity verification failed',
        'Apple could not verify the sender identity keys. This can be transient after a re-registration.',
        retryable: true);
  }

  // --- APNs / push / connection ---
  if (l.contains('aps connection failed') ||
      l.contains('aps ack') ||
      l.contains('aps parse')) {
    return d(ActivationStage.push, 'Push connection failed',
        'The APNs push connection failed. Re-run setup; for self-hosted, have your provider ready.',
        retryable: true);
  }
  if (l.contains('connectionclosed') ||
      l.contains('not connected') ||
      l.contains('hung up') ||
      l.contains('timeout') ||
      l.contains('tls error') ||
      l.contains('http error') ||
      l.contains('io error')) {
    return d(ActivationStage.network, 'Network problem',
        'A network or connection error occurred. Check connectivity (and that Apple domains are not blocked by a VPN) and retry.',
        retryable: true);
  }

  // --- Relay URL / config problems (app-side) ---
  if (l.contains('relay') && (l.contains('url') || l.contains('host'))) {
    return d(ActivationStage.relay, 'Relay not configured',
        'Set a valid relay URL (https://, or http:// only for a LAN/Tailscale address).',
        retryable: false);
  }

  return d(ActivationStage.unknown, 'Activation failed',
      'An unrecognised error occurred during activation. The redacted detail below may help when reporting the issue.',
      retryable: true);
}
