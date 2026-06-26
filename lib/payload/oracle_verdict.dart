// ============================================================
// ORACLE VERDICT — Typed wrapper around the backend response
// ============================================================
// The oracle endpoint returns one of:
//   • {"ok": true,  "url": "...", "expires": <unix>}  → portal
//   • {"ok": false, "message": "..."}                  → arena
//
// On HTTP failures or timeouts we build a `.failed()` value
// from the caller side. Either way, the verdict carries enough
// data for the boot stage to decide where to navigate next.
// ============================================================

class OracleVerdict {
  const OracleVerdict({
    required this.granted,
    this.portalUrl,
    this.expiresAt,
    this.reason,
  });

  /// Backend approved a portal URL for this user.
  final bool granted;

  /// Encrypted-feeling name on purpose — this is the URL the
  /// WebView loads when granted is true.
  final String? portalUrl;

  /// Unix timestamp (seconds) after which the portal URL is
  /// considered stale and should be re-fetched on next launch.
  final int? expiresAt;

  /// Optional human-readable message; only used for diagnostics.
  final String? reason;

  factory OracleVerdict.fromJson(Map<String, dynamic> json) {
    return OracleVerdict(
      granted: json['ok'] == true,
      portalUrl: json['url'] as String?,
      expiresAt: json['expires'] is int
          ? json['expires'] as int
          : int.tryParse('${json['expires']}'),
      reason: json['message'] as String?,
    );
  }

  factory OracleVerdict.failed(String reason) {
    return OracleVerdict(granted: false, reason: reason);
  }

  bool get hasPortal => granted && (portalUrl != null && portalUrl!.isNotEmpty);
}
