import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../payload/oracle_verdict.dart';
import '../setup/blitz_facade.dart';
import 'blitz_vault.dart';
import 'device_agent.dart';

// ============================================================
// ORACLE CLIENT — Talks to the routing backend
// ============================================================
// One POST per relevant launch, returning a verdict that:
//   • on success with `ok: true` is persisted (URL + expires)
//     and forwarded to the WebView,
//   • on success with `ok: false` flips the install to arena
//     mode (the native game) — no further oracle calls happen
//     for this install,
//   • on HTTP/network failure falls back to whatever URL was
//     saved earlier; only if both fail do we surface an error.
//
// The endpoint URL itself is decoded lazily from
// `setup/gateway_secrets.dart`. The body shape is built by
// `AttributionPipeline.assembleOraclePayload`.
// ============================================================

class OracleClient {
  OracleClient(this._vault);

  final BlitzVault _vault;

  Future<OracleVerdict> consult(Map<String, dynamic> payload) async {
    final url = BlitzFacade.oracleUrl;
    if (url.isEmpty) {
      return OracleVerdict.failed('Oracle endpoint not configured');
    }

    try {
      final response = await DeviceAgent.instance
          .post(
            Uri.parse(url),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(Duration(seconds: BlitzFacade.oracleTimeoutSeconds));

      if (response.statusCode != 200) {
        if (kDebugMode) {
          debugPrint('[OracleClient] HTTP ${response.statusCode}: '
              '${response.body}');
        }
        return OracleVerdict.failed('HTTP ${response.statusCode}');
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return OracleVerdict.failed('Malformed body');
      }

      final verdict = OracleVerdict.fromJson(decoded);
      if (verdict.hasPortal) {
        await _vault.rememberPortal(
          verdict.portalUrl!,
          expiresAt: verdict.expiresAt,
        );
      }
      return verdict;
    } on TimeoutException {
      return OracleVerdict.failed('timeout');
    } catch (e) {
      if (kDebugMode) debugPrint('[OracleClient] error: $e');
      return OracleVerdict.failed(e.toString());
    }
  }
}
