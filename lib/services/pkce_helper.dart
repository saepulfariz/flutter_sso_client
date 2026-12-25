import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

class PkcePair {
  final String codeVerifier;
  final String codeChallenge;
  final String state;

  PkcePair({
    required this.codeVerifier,
    required this.codeChallenge,
    required this.state,
  });

  static String _base64UrlNoPadding(List<int> bytes) {
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  static String _randomUrlSafeString(int byteLength) {
    final random = Random.secure();
    final bytes = List<int>.generate(byteLength, (_) => random.nextInt(256));
    return _base64UrlNoPadding(bytes);
  }

  factory PkcePair.generate() {
    final verifier = _randomUrlSafeString(64);
    final digest = sha256.convert(utf8.encode(verifier));
    final challenge = _base64UrlNoPadding(digest.bytes);
    final state = _randomUrlSafeString(24);

    return PkcePair(
      codeVerifier: verifier,
      codeChallenge: challenge,
      state: state,
    );
  }
}
