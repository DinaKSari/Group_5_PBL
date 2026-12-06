import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';

typedef IdTokenSupplier = Future<String?> Function();

/// Naik setiap kali backend membalas 401; didengarkan guard GoRouter.
final sessionExpiredNotifier = ValueNotifier<int>(0);

/// Beri tahu guard bahwa autentikasi API ditolak. Jangan menghapus sesi Firebase
/// hanya berdasarkan satu respons backend; konfigurasi server yang keliru juga
/// dapat menghasilkan 401 dan tidak seharusnya mengeluarkan pengguna dari app.
void _notifyUnauthorized() {
  sessionExpiredNotifier.value = sessionExpiredNotifier.value + 1;
}

/// Satu-satunya tempat yang tahu cara memanggil API Flask: base URL, header,
/// dan ID token Firebase yang menempel padanya.
///
/// Identitas user TIDAK dikirim sebagai field body/query lagi — server membaca
/// uid dari token yang diverifikasi, jadi tidak ada jalur untuk mengaku sebagai
/// petani lain (`docs/PLAN.md` §6 M1.4).
class ApiClient {
  ApiClient({
    this.client,
    IdTokenSupplier? idToken,
    IdTokenSupplier? forceRefreshIdToken,
    void Function()? onUnauthorized,
  }) : _idToken = idToken ?? _firebaseIdToken,
       _forceRefreshIdToken =
           forceRefreshIdToken ?? _firebaseForceRefreshIdToken,
       _onUnauthorized = onUnauthorized ?? _notifyUnauthorized;

  /// null = setiap panggilan memakai `http.Client()` baru lalu ditutup.
  final http.Client? client;
  final IdTokenSupplier _idToken;
  final IdTokenSupplier _forceRefreshIdToken;
  final void Function() _onUnauthorized;

  static const Duration defaultTimeout = Duration(seconds: 10);

  /// ID token segar; Firebase me-refresh otomatis bila mendekati kedaluwarsa.
  /// `null` berarti tidak ada sesi (tamuan / token tidak tersedia).
  Future<String?> idToken() async {
    try {
      return await _idToken();
    } catch (e) {
      debugPrint('[ApiClient] ID token tidak tersedia: $e');
      return null;
    }
  }

  Future<http.Response> get(
    String path, {
    Map<String, String>? query,
    Duration? timeout,
  }) => _send('GET', path, query: query, timeout: timeout);

  Future<http.Response> postJson(
    String path,
    Map<String, dynamic> json, {
    Duration? timeout,
  }) => _send('POST', path, body: json, timeout: timeout);

  Future<http.Response> patchJson(
    String path,
    Map<String, dynamic> json, {
    Duration? timeout,
  }) => _send('PATCH', path, body: json, timeout: timeout);

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    Duration? timeout,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}$path');
    final token = await idToken();
    final activeClient = client ?? http.Client();
    try {
      var response = await _sendOnce(
        activeClient,
        method,
        uri,
        query,
        body,
        token,
        timeout,
      );

      // Firebase may have a cached token that became invalid/revoked after the
      // last request. Force-refresh once before surfacing an auth failure.
      if (response.statusCode == 401) {
        final refreshedToken = await _forceRefreshToken();
        if (refreshedToken != null && refreshedToken.isNotEmpty) {
          response = await _sendOnce(
            activeClient,
            method,
            uri,
            query,
            body,
            refreshedToken,
            timeout,
          );
        }
      }

      if (response.statusCode == 401) {
        if (kDebugMode) {
          final message = jsonBody(response)?['message'];
          debugPrint(
            '[ApiClient] 401 $method ${uri.path}; '
            'firebaseUser=${_hasFirebaseUser()}; '
            'tokenPresent=${token?.isNotEmpty == true}; '
            'tokenAudience=${_jwtAudience(token)}; '
            'serverMessage=$message',
          );
        }
        _onUnauthorized();
      }

      return response;
    } finally {
      // Instance milik sendiri ditutup; client injeksi (repo/persisten) bukan
      // milik kita dan dipakai ulang oleh pemanggil lain.
      if (client == null) activeClient.close();
    }
  }

  Future<String?> _forceRefreshToken() async {
    try {
      return await _forceRefreshIdToken();
    } catch (e) {
      debugPrint('[ApiClient] Gagal memperbarui ID token: $e');
      return null;
    }
  }

  Future<http.Response> _sendOnce(
    http.Client activeClient,
    String method,
    Uri uri,
    Map<String, String>? query,
    Map<String, dynamic>? body,
    String? token,
    Duration? timeout,
  ) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    if (body != null) headers['Content-Type'] = 'application/json';
    // ngrok menampilkan interstitial untuk browser; header ini menandai kita
    // sebagai client programatik sehingga JSON murni yang diterima.
    headers['ngrok-skip-browser-warning'] = 'smart-farming';

    final request = http.Request(method, uri.replace(queryParameters: query))
      ..headers.addAll(headers);
    if (body != null) request.body = jsonEncode(body);
    final streamed = await activeClient
        .send(request)
        .timeout(timeout ?? defaultTimeout);
    final response = await http.Response.fromStream(streamed);

    if (kDebugMode) {
      debugPrint('[ApiClient] $method ${uri.path} -> ${response.statusCode}');
    }
    return response;
  }

  /// Body JSON, atau `null` kalau server mengirim bukan JSON — misalnya halaman
  /// HTML dari tunnel/server lain saat Flask mati. Membedakan keduanya di sini
  /// mencegah `jsonDecode` melempar di perangkat user.
  static Map<String, dynamic>? jsonBody(http.Response response) {
    final type = response.headers['content-type'] ?? '';
    if (!type.contains('json')) return null;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }
}

Future<String?> _firebaseIdToken() async =>
    FirebaseAuth.instance.currentUser?.getIdToken();

Future<String?> _firebaseForceRefreshIdToken() async =>
    FirebaseAuth.instance.currentUser?.getIdToken(true);

String? _jwtAudience(String? token) {
  final parts = token?.split('.');
  if (parts == null || parts.length < 2) return null;
  try {
    final payload = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    return payload is Map<String, dynamic> ? payload['aud']?.toString() : null;
  } catch (_) {
    return null;
  }
}

bool _hasFirebaseUser() {
  try {
    return FirebaseAuth.instance.currentUser != null;
  } catch (_) {
    // Contract tests can exercise ApiClient without initializing Firebase.
    return false;
  }
}
