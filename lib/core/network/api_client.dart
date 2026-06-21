import 'dart:convert';

import 'package:http/http.dart' as http;

/// Remote vault item — the only shape the server ever sees.
class VaultItem {
  final String itemId;
  final String encryptedData;
  final DateTime updatedAt;

  const VaultItem({
    required this.itemId,
    required this.encryptedData,
    required this.updatedAt,
  });

  factory VaultItem.fromJson(Map<String, dynamic> j) => VaultItem(
        itemId: j['item_id'] as String,
        encryptedData: j['encrypted_data'] as String,
        updatedAt: DateTime.parse(j['updated_at'] as String),
      );

  Map<String, dynamic> toJson() => {
        'item_id': itemId,
        'encrypted_data': encryptedData,
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };
}

class ApiException implements Exception {
  final int statusCode;
  final String message;

  const ApiException(this.statusCode, this.message);

  @override
  String toString() => 'ApiException($statusCode): $message';
}

class ApiClient {
  final String baseUrl;
  String? _token;

  ApiClient({required this.baseUrl});

  bool get isAuthenticated => _token != null;

  void setToken(String token) => _token = token;
  void clearToken() => _token = null;

  Map<String, String> get _jsonHeaders => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  void _checkStatus(http.Response r, int expected) {
    if (r.statusCode != expected) {
      String detail = r.body;
      try {
        detail = (jsonDecode(r.body) as Map)['detail']?.toString() ?? r.body;
      } catch (_) {}
      throw ApiException(r.statusCode, detail);
    }
  }

  // ── Auth ──────────────────────────────────────────────────────────────────

  Future<void> register(String email, String password) async {
    final r = await http.post(
      Uri.parse('$baseUrl/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );
    _checkStatus(r, 201);
  }

  Future<String> login(String email, String password) async {
    final r = await http.post(
      Uri.parse('$baseUrl/auth/token'),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body:
          'username=${Uri.encodeComponent(email)}&password=${Uri.encodeComponent(password)}',
    );
    _checkStatus(r, 200);
    final token = (jsonDecode(r.body) as Map)['access_token'] as String;
    _token = token;
    return token;
  }

  // ── Vault ─────────────────────────────────────────────────────────────────

  Future<List<VaultItem>> getVault() async {
    final r = await http.get(
      Uri.parse('$baseUrl/vault'),
      headers: _jsonHeaders,
    );
    _checkStatus(r, 200);
    final list = jsonDecode(r.body) as List;
    return list
        .cast<Map<String, dynamic>>()
        .map(VaultItem.fromJson)
        .toList();
  }

  Future<void> pushItem(VaultItem item) async {
    final r = await http.post(
      Uri.parse('$baseUrl/vault'),
      headers: _jsonHeaders,
      body: jsonEncode(item.toJson()),
    );
    _checkStatus(r, 200);
  }

  Future<void> deleteItem(String itemId) async {
    final r = await http.delete(
      Uri.parse('$baseUrl/vault/$itemId'),
      headers: _jsonHeaders,
    );
    _checkStatus(r, 204);
  }
}
