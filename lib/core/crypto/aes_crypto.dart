import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:argon2/argon2.dart';

import '../models/password_entry.dart';
import 'package:encrypt/encrypt.dart';

class AesCrypto {
  // Fixed salt used solely for deriving the AES-256 encryption key.
  // Verification uses a separate random salt (stored in SharedPreferences).
  static final _keySalt = Uint8List.fromList([
    0x50, 0x4d, 0x5f, 0x4b, 0x45, 0x59, 0x5f, 0x53,
    0x41, 0x4c, 0x54, 0x5f, 0x56, 0x31, 0x30, 0x30,
  ]);

  Uint8List? _cachedKey;
  String? _cachedPassword;

  Uint8List _argon2id(String password, Uint8List salt) {
    final params = Argon2Parameters(
      Argon2Parameters.ARGON2_id,
      salt,
      version: Argon2Parameters.ARGON2_VERSION_13,
      iterations: 3,
      memory: 4096,
      lanes: 1,
    );
    final gen = Argon2BytesGenerator()..init(params);
    final result = Uint8List(32);
    gen.generateBytes(params.converter.convert(password), result, 0, 32);
    return result;
  }

  Future<Uint8List> _getKey(String masterPassword) async {
    if (_cachedKey != null && _cachedPassword == masterPassword) {
      return _cachedKey!;
    }
    final key = await Future(() => _argon2id(masterPassword, _keySalt));
    _cachedKey = key;
    _cachedPassword = masterPassword;
    return key;
  }

  /// Returns "base64(salt):base64(hash)" for storage in SharedPreferences.
  Future<String> hashMasterPassword(String password) async {
    final salt = Uint8List(16);
    final rng = Random.secure();
    for (var i = 0; i < salt.length; i++) {
      salt[i] = rng.nextInt(256);
    }
    final hash = await Future(() => _argon2id(password, salt));
    return '${base64.encode(salt)}:${base64.encode(hash)}';
  }

  /// Verifies password against stored "base64(salt):base64(hash)".
  Future<bool> verifyMasterPassword(String password, String stored) async {
    try {
      final parts = stored.split(':');
      if (parts.length != 2) return false;
      final salt = base64.decode(parts[0]);
      final expected = base64.decode(parts[1]);
      final actual = await Future(() => _argon2id(password, salt));
      if (actual.length != expected.length) return false;
      var diff = 0;
      for (var i = 0; i < actual.length; i++) {
        diff |= actual[i] ^ expected[i];
      }
      return diff == 0;
    } catch (_) {
      return false;
    }
  }

  /// Encrypts [plaintext] and returns "base64(iv):base64(ciphertext+tag)".
  Future<String> encrypt(String plaintext, String masterPassword) async {
    final keyBytes = await _getKey(masterPassword);
    final key = Key(keyBytes);
    final iv = IV.fromSecureRandom(12);
    final encrypter = Encrypter(AES(key, mode: AESMode.gcm));
    final encrypted = encrypter.encrypt(plaintext, iv: iv);
    return '${base64.encode(iv.bytes)}:${base64.encode(encrypted.bytes)}';
  }

  /// Decrypts "base64(iv):base64(ciphertext+tag)" back to plaintext.
  Future<String> decrypt(String encryptedData, String masterPassword) async {
    final parts = encryptedData.split(':');
    if (parts.length != 2) throw ArgumentError('Invalid encrypted format');
    final keyBytes = await _getKey(masterPassword);
    final key = Key(keyBytes);
    final iv = IV(base64.decode(parts[0]));
    final ciphertext = Encrypted(base64.decode(parts[1]));
    final encrypter = Encrypter(AES(key, mode: AESMode.gcm));
    return encrypter.decrypt(ciphertext, iv: iv);
  }

  /// Serialises [entry] to JSON and encrypts the whole blob for server storage.
  /// The server never sees any plaintext — all fields travel encrypted.
  Future<String> encryptEntry(
      PasswordEntry entry, String masterPassword) async {
    final json = jsonEncode({
      'id': entry.id,
      'title': entry.title,
      'username': entry.username,
      'encrypted_password': entry.encryptedPassword,
      'url': entry.url,
      'notes': entry.notes,
      'created_at': entry.createdAt.toUtc().toIso8601String(),
      'updated_at': entry.updatedAt.toUtc().toIso8601String(),
    });
    return encrypt(json, masterPassword);
  }

  /// Decrypts a server vault blob back into a [PasswordEntry].
  Future<PasswordEntry> decryptEntry(
      String blob, String masterPassword) async {
    final json = await decrypt(blob, masterPassword);
    final m = jsonDecode(json) as Map<String, dynamic>;
    return PasswordEntry(
      id: m['id'] as String,
      title: m['title'] as String,
      username: m['username'] as String,
      encryptedPassword: m['encrypted_password'] as String,
      url: m['url'] as String? ?? '',
      notes: m['notes'] as String? ?? '',
      createdAt: DateTime.parse(m['created_at'] as String),
      updatedAt: DateTime.parse(m['updated_at'] as String),
    );
  }

  void clearCache() {
    _cachedKey = null;
    _cachedPassword = null;
  }
}
