import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// A random value that ties an identity token to the app that asked for it.
/// The provider puts [hashed] in the token it signs; the backend gets [raw]
/// and compares. Whoever only copied the token cannot use it.
class SignInNonce {
  SignInNonce([Random? random]) : raw = _random(random ?? Random.secure());

  final String raw;

  String get hashed => sha256.convert(utf8.encode(raw)).toString();

  static String _random(Random random) =>
      base64Url.encode(List.generate(32, (_) => random.nextInt(256))).replaceAll('=', '');
}
