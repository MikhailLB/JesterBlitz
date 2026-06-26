// ============================================================
// RUNTIME MODE — Which experience this install converts to
// ============================================================
// Set once per install based on the oracle response and never
// changed:
//   • portal   — the device showed a paid attribution and the
//                backend returned a content URL. From now on
//                every cold start re-fetches the portal URL.
//   • arena    — the install is organic (or the backend said
//                no). The native memory game runs forever.
//   • unsettled — first launch hasn't completed yet.
// ============================================================

enum RuntimeMode {
  portal,
  arena,
  unsettled,
}

extension RuntimeModeCodec on RuntimeMode {
  static const _portalKey = 'portal';
  static const _arenaKey = 'arena';
  static const _unsettledKey = 'unsettled';

  String toToken() {
    switch (this) {
      case RuntimeMode.portal:
        return _portalKey;
      case RuntimeMode.arena:
        return _arenaKey;
      case RuntimeMode.unsettled:
        return _unsettledKey;
    }
  }

  static RuntimeMode fromToken(String? raw) {
    if (raw == _portalKey) return RuntimeMode.portal;
    if (raw == _arenaKey) return RuntimeMode.arena;
    return RuntimeMode.unsettled;
  }
}
