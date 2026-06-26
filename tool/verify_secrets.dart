// ignore_for_file: avoid_print
// =============================================================
// VERIFY SECRETS — Decodes the masked byte arrays and prints
// the plaintext to confirm the cipher seed and encode/decode
// paths agree. Run after editing the seed in cipher/byte_mask.
// =============================================================

import 'package:jester_blitz/setup/attribution_secrets.dart';
import 'package:jester_blitz/setup/blitz_facade.dart';
import 'package:jester_blitz/setup/gateway_secrets.dart';

void main() {
  print('oracle endpoint: ${oracleEndpoint()}');
  print('appsflyer key  : ${attributionKey()}');
  print('messaging id   : ${messagingSender()}');
  print('gcd sample url : '
      '${gcdEndpoint('com.chaosjest.jesterblitz', 'AAAA-BBBB-CCCC')}');
  print('---');
  print('Facade.packageId        : ${BlitzFacade.packageId}');
  print('Facade.displayName      : ${BlitzFacade.displayName}');
  print('Facade.userAgentTag     : ${BlitzFacade.userAgentTag}');
  print('Facade.oracleUrl        : ${BlitzFacade.oracleUrl}');
  print('Facade.firebaseSenderId : ${BlitzFacade.firebaseSenderId}');
}
