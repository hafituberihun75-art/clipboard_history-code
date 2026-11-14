import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography_flutter/cryptography_flutter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'password-based PBKDF2 matches the existing ASCII-key derivation',
    () async {
      const secret = '1234';
      final salt = List<int>.generate(16, (index) => index);
      const iterations = 10;

      final legacyKey = await Pbkdf2(
        macAlgorithm: Hmac.sha256(),
        iterations: iterations,
        bits: 256,
      ).deriveKey(secretKey: SecretKey(utf8.encode(secret)), nonce: salt);

      final optimizedKey = await FlutterCryptography.defaultInstance
          .pbkdf2(
            macAlgorithm: Hmac.sha256(),
            iterations: iterations,
            bits: 256,
          )
          .deriveKeyFromPassword(password: secret, nonce: salt);

      expect(await optimizedKey.extractBytes(), await legacyKey.extractBytes());
    },
  );
}
