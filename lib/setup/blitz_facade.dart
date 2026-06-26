import 'attribution_secrets.dart';
import 'gateway_secrets.dart';
import 'site_links.dart';

// ============================================================
// BLITZ FACADE — Single source of truth for app-level constants
// ============================================================
// All other code reads identity, endpoint, and timing constants
// from here. Keeps tests easy and gives one place to audit
// before each release.
// ============================================================

class BlitzFacade {
  // -- Identity (must match Android applicationId & display name) --
  static const String packageId = 'com.chaosjest.jesterblitz';
  static const String storeListingId = 'com.chaosjest.jesterblitz';
  static const String displayName = 'Jester Blitz';

  // Slug appended to outgoing User-Agent strings — must contain no
  // whitespace. Reviewed by partners to identify the source app.
  static const String userAgentTag = 'JesterBlitz';

  // iOS App Store numeric id — empty for an Android-only project.
  static const String iosNumericId = '';

  // -- Derived endpoints (decoded lazily) --
  static String get oracleUrl => oracleEndpoint();
  static String get appsFlyerDevKey => attributionKey();
  static String get firebaseSenderId => messagingSender();

  // -- Public legal links --
  static const String privacyUrl = privacyPolicyPage;
  static const String supportUrl = supportContactPage;

  // -- Timing knobs --
  //   The push promo screen reappears no sooner than this many
  //   seconds after a "Skip" tap. 3 days, per TZ.
  static const int pushPromoCooldownSeconds = 3 * 24 * 60 * 60;

  //   When the first attribution callback wrongly returns
  //   af_status="Organic", wait this many seconds and call the
  //   GCD endpoint directly for the true conversion data.
  static const int gcdRetryDelaySeconds = 5;

  //   Hard timeout for the oracle POST. The backend is fast on a
  //   healthy network; a longer wait would feel sluggish to the
  //   user staring at the loading screen.
  static const int oracleTimeoutSeconds = 15;

  //   First-launch attribution wait. AppsFlyer typically delivers
  //   within ~10s but spikes happen on cold cellular networks.
  static const int firstLaunchAttributionTimeoutSeconds = 30;

  //   Returning-launch attribution wait. Shorter — we already
  //   have a saved URL fallback if the wait expires.
  static const int returningAttributionTimeoutSeconds = 10;
}
