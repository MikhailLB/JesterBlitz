// ============================================================
// SITE LINKS — Public web pages opened from the game menu
// ============================================================
// These are non-sensitive marketing pages used by the white
// (offline) experience. They appear in plaintext because they
// are legal/support links a Play Store reviewer is expected to
// reach with a single tap.
// ============================================================

const String privacyPolicyPage = 'https://jesterbliitz.com/privacy-policy.html';
const String supportContactPage = 'https://jesterbliitz.com/support.html';
const String studioHomePage = 'https://jesterbliitz.com';

const String leaderboardFeedUrl = 'https://jesterbliitz.com/leaderboard.json';
const String dailyTrickUrl = 'https://jesterbliitz.com/daily-trick.json';
const String storeCatalogueUrl = 'https://jesterbliitz.com/skins/catalogue.json';

String dailyTrickFor(String dateIso) => '$dailyTrickUrl?d=$dateIso';
