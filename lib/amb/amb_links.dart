/// aMessages Bubbles project constants.
///
/// Everything that used to point at OpenBubbles' hosted infrastructure now
/// points at this repository's documentation or at infrastructure the user
/// runs themselves.
library;

const String ambAppName = "aMessages Bubbles";
const String ambRepoOwner = "BxiiDN";
const String ambRepoName = "aMessages-Bubbles";
const String ambRepoUrl = "https://github.com/$ambRepoOwner/$ambRepoName";
const String ambIssuesUrl = "$ambRepoUrl/issues";
const String ambDocsActivation = "$ambRepoUrl/blob/main/docs/ACTIVATION.md";
const String ambDocsSelfHosting = "$ambRepoUrl/blob/main/docs/SELF_HOSTING.md";
const String ambDocsFaq = "$ambRepoUrl/blob/main/docs/FAQ.md";

/// Upstream project credited in About.
const String upstreamOpenBubblesUrl = "https://github.com/OpenBubbles/openbubbles-app";

/// Preference key holding the user's self-hosted registration relay URL.
const String ambRelayHostPrefKey = "amb_relay_host";

/// Normalises a user supplied relay URL.
///
/// Returns `null` when the value is not an absolute http(s) URL. Trailing
/// slashes are removed so `"$host/api/v1/..."` concatenation stays valid.
/// Plain `http://` is only accepted for private/LAN addresses, because the
/// relay code acts as a bearer credential.
String? normalizeRelayHost(String? input) {
  if (input == null) return null;
  var value = input.trim();
  if (value.isEmpty) return null;
  if (!value.contains("://")) value = "https://$value";
  final uri = Uri.tryParse(value);
  if (uri == null || !uri.hasAuthority || uri.host.isEmpty) return null;
  if (uri.scheme != "https" && uri.scheme != "http") return null;
  if (uri.scheme == "http" && !isPrivateHost(uri.host)) return null;
  // Rebuild without query/fragment (Uri.replace treats null as "keep").
  final clean = Uri(scheme: uri.scheme, host: uri.host, port: uri.hasPort ? uri.port : null, path: uri.path);
  var out = clean.toString();
  while (out.endsWith("/")) {
    out = out.substring(0, out.length - 1);
  }
  return out;
}

/// True for loopback, RFC1918, link-local, CGNAT (Tailscale) and `.local` hosts.
bool isPrivateHost(String host) {
  final h = host.toLowerCase();
  if (h == "localhost" || h.endsWith(".local") || h.endsWith(".ts.net")) return true;
  final parts = h.split(".");
  if (parts.length != 4) return false;
  final o = parts.map(int.tryParse).toList();
  if (o.any((e) => e == null || e < 0 || e > 255)) return false;
  final a = o[0]!, b = o[1]!;
  if (a == 10 || a == 127) return true;
  if (a == 192 && b == 168) return true;
  if (a == 172 && b >= 16 && b <= 31) return true;
  if (a == 169 && b == 254) return true;
  if (a == 100 && b >= 64 && b <= 127) return true; // CGNAT / Tailscale
  return false;
}

/// Registration-relay codes look like `XXXX-XXXX-XXXX-XXXX`.
bool looksLikeRelayCode(String text) {
  return RegExp(r"^[A-Za-z0-9]{4}(-[A-Za-z0-9]{4}){3}$").hasMatch(text.trim());
}
