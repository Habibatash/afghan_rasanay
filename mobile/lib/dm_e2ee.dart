import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api_client.dart';

class DmE2eeIdentity {
  const DmE2eeIdentity({
    required this.userId,
    required this.publicKey,
    required this.fingerprint,
    required this.privateKeyBytes,
  });

  final String userId;
  final String publicKey;
  final String fingerprint;
  final List<int> privateKeyBytes;

  SimpleKeyPair keyPair() => SimpleKeyPairData(
        privateKeyBytes,
        publicKey: SimplePublicKey(
          base64Decode(publicKey),
          type: KeyPairType.x25519,
        ),
        type: KeyPairType.x25519,
      );
}

/// Optional client-side encryption for direct and group text messages.
/// Private X25519 material is kept in secure storage and never sent to PHP.
class DmE2ee {
  DmE2ee._();

  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static final X25519 _exchange = X25519();
  static final AesGcm _cipher = AesGcm.with256bits();
  static final Hkdf _kdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
  static const List<int> _context = <int>[
    97, 102, 103, 104, 97, 110, 114, 97, 115, 97, 110, 97, 121,
    45, 100, 109, 45, 101, 50, 101, 101, 45, 118, 49,
  ];

  static Future<DmE2eeIdentity> ensureIdentity(
    RasanayApi api,
    String userId,
  ) async {
    final safeId = userId.trim();
    if (safeId.isEmpty) throw const ApiException('د حساب پېژند شمېره ونه موندل شوه.');
    final privateName = 'nawa.dm.e2ee.private.$safeId';
    final publicName = 'nawa.dm.e2ee.public.$safeId';
    var privateEncoded = await _storage.read(key: privateName);
    var publicEncoded = await _storage.read(key: publicName);
    if (privateEncoded == null || publicEncoded == null) {
      final pair = await _exchange.newKeyPair();
      privateEncoded = base64Encode(await pair.extractPrivateKeyBytes());
      publicEncoded = base64Encode((await pair.extractPublicKey()).bytes);
      await _storage.write(key: privateName, value: privateEncoded);
      await _storage.write(key: publicName, value: publicEncoded);
    }
    final publicBytes = base64Decode(publicEncoded);
    final privateBytes = base64Decode(privateEncoded);
    if (publicBytes.length != 32 || privateBytes.length != 32) {
      throw const ApiException('د خوندي پیغامونو کیلي خرابه ده؛ د کیلي بیا جوړول اړین دي.');
    }
    final fingerprint = (await Sha256().hash(publicBytes))
        .bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    await api.saveDmPublicKey(publicEncoded);
    return DmE2eeIdentity(
      userId: safeId,
      publicKey: publicEncoded,
      fingerprint: fingerprint,
      privateKeyBytes: privateBytes,
    );
  }

  static Future<SecretKey> _sharedAesKey({
    required DmE2eeIdentity identity,
    required String remotePublicKey,
  }) async {
    final remoteBytes = base64Decode(remotePublicKey);
    if (remoteBytes.length != 32) {
      throw const ApiException('د مقابل لوري د کوډولو عامه کیلي ناسم ده.');
    }
    final shared = await _exchange.sharedSecretKey(
      keyPair: identity.keyPair(),
      remotePublicKey: SimplePublicKey(remoteBytes, type: KeyPairType.x25519),
    );
    return _kdf.deriveKey(
      secretKey: shared,
      nonce: const <int>[],
      info: _context,
    );
  }

  static Future<String> encryptFor({
    required DmE2eeIdentity identity,
    required String recipientPublicKey,
    required String plainText,
  }) async {
    final key = await _sharedAesKey(
      identity: identity,
      remotePublicKey: recipientPublicKey,
    );
    final box = await _cipher.encrypt(
      utf8.encode(plainText),
      secretKey: key,
    );
    final cipherAndTag = <int>[...box.cipherText, ...box.mac.bytes];
    return 'E2EE1:' + identity.publicKey + ':' + base64Encode(box.nonce) + ':' + base64Encode(cipherAndTag);
  }

  static Future<String> decrypt({
    required DmE2eeIdentity identity,
    required String envelope,
  }) async {
    final parts = envelope.split(':');
    if (parts.length != 4 || parts[0] != 'E2EE1') {
      throw const ApiException('د کوډ شوي پیغام بڼه ناسمه ده.');
    }
    final nonce = base64Decode(parts[2]);
    final combined = base64Decode(parts[3]);
    if (nonce.length != 12 || combined.length <= 16) {
      throw const ApiException('د کوډ شوي پیغام معلومات نیمګړي دي.');
    }
    final key = await _sharedAesKey(
      identity: identity,
      remotePublicKey: parts[1],
    );
    final tagAt = combined.length - 16;
    final box = SecretBox(
      combined.sublist(0, tagAt),
      nonce: nonce,
      mac: Mac(combined.sublist(tagAt)),
    );
    return utf8.decode(await _cipher.decrypt(box, secretKey: key));
  }

  static Future<Map<String, String>> encryptForGroup({
    required DmE2eeIdentity identity,
    required String plainText,
    required List<dynamic> members,
  }) async {
    final payloads = <String, String>{};
    for (final raw in members) {
      final member = RasanayApi.map(raw);
      final id = RasanayApi.str(member['id']);
      final publicKey = RasanayApi.str(member['public_key']);
      if (id.isEmpty || publicKey.isEmpty) {
        throw const ApiException('د ګروپ د ټولو غړو د کوډولو عامه کیلي لا نه ده ثبت شوې.');
      }
      payloads[id] = await encryptFor(
        identity: identity,
        recipientPublicKey: publicKey,
        plainText: plainText,
      );
    }
    return payloads;
  }

  static Future<String> decryptGroup({
    required DmE2eeIdentity identity,
    required String envelope,
  }) async {
    const prefix = 'E2EEG1:';
    if (!envelope.startsWith(prefix)) {
      throw const ApiException('د ګروپ کوډ شوی پیغام ناسم دی.');
    }
    final decoded = jsonDecode(envelope.substring(prefix.length));
    if (decoded is! Map) throw const ApiException('د ګروپ کوډ شوی متن ونه لوستل شو.');
    final ownEnvelope = decoded[identity.userId];
    if (ownEnvelope is! String) {
      throw const ApiException('دا کوډ شوی پیغام ستاسې د کیلي لپاره نه دی.');
    }
    return decrypt(identity: identity, envelope: ownEnvelope);
  }
}
