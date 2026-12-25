import 'dart:async';
import 'dart:convert';

import 'package:app_links/app_links.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../config/sso_config.dart';
import 'pkce_helper.dart';

typedef UserProfile = Map<String, dynamic>;

class SsoAuthService {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  static const _kAccessToken = 'sso_access_token';
  static const _kRefreshToken = 'sso_refresh_token';
  static const _kCodeVerifier = 'sso_code_verifier';
  static const _kOauthState = 'sso_oauth_state';

  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSub;

  Future<bool> hasValidSession() async {
    final token = await _storage.read(key: _kAccessToken);
    return token != null && token.isNotEmpty;
  }

  Future<void> startLogin() async {
    final pkce = PkcePair.generate();

    await _storage.write(key: _kCodeVerifier, value: pkce.codeVerifier);
    await _storage.write(key: _kOauthState, value: pkce.state);

    final authUri = Uri.parse('${SsoConfig.baseUrl}/oauth/authorize').replace(
      queryParameters: {
        'client_id': SsoConfig.clientId,
        'redirect_uri': SsoConfig.redirectUri,
        'response_type': 'code',
        'scope': SsoConfig.scopes,
        'state': pkce.state,
        'code_challenge': pkce.codeChallenge,
        'code_challenge_method': 'S256',
      },
    );

    final launched = await launchUrl(
      authUri,
      mode: LaunchMode.externalApplication,
    );

    if (!launched) {
      throw Exception('Gagal membuka browser sistem untuk login SSO.');
    }
  }

  void listenForCallback({
    required Future<void> Function(UserProfile user) onSuccess,
    required void Function(Object error) onError,
  }) {
    _linkSub?.cancel();

    _appLinks
        .getInitialLink()
        .then((uri) {
          if (uri != null) {
            _handleCallbackUri(uri, onSuccess, onError);
          }
        })
        .catchError(onError);

    _linkSub = _appLinks.uriLinkStream.listen(
      (uri) => _handleCallbackUri(uri, onSuccess, onError),
      onError: onError,
    );
  }

  Future<void> _handleCallbackUri(
    Uri uri,
    Future<void> Function(UserProfile user) onSuccess,
    void Function(Object error) onError,
  ) async {
    final expected = Uri.parse(SsoConfig.redirectUri);
    if (uri.scheme != expected.scheme || uri.host != expected.host) return;

    try {
      if (uri.queryParameters['error'] != null) {
        throw Exception(
          'OAuth Error: ${uri.queryParameters['error']} - ${uri.queryParameters['error_description'] ?? ''}',
        );
      }

      final code = uri.queryParameters['code'];
      final state = uri.queryParameters['state'];
      final savedState = await _storage.read(key: _kOauthState);
      final verifier = await _storage.read(key: _kCodeVerifier);

      if (code == null || code.isEmpty) {
        throw Exception('Authorization code tidak ditemukan.');
      }
      if (savedState == null || state != savedState) {
        throw Exception('State tidak cocok. Silakan ulangi login.');
      }
      if (verifier == null || verifier.isEmpty) {
        throw Exception('PKCE code_verifier hilang.');
      }

      await _storage.delete(key: _kOauthState);
      await _storage.delete(key: _kCodeVerifier);

      final res = await http.post(
        Uri.parse('${SsoConfig.baseUrl}/oauth/token'),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          'Accept': 'application/json',
        },
        body: {
          'grant_type': 'authorization_code',
          'client_id': SsoConfig.clientId,
          'redirect_uri': SsoConfig.redirectUri,
          'code': code,
          'code_verifier': verifier,
        },
      );

      if (res.statusCode != 200) {
        throw Exception('Gagal menukar token (${res.statusCode}): ${res.body}');
      }

      await _saveTokenResponse(jsonDecode(res.body) as UserProfile);

      final user = await getUserProfile();
      await onSuccess(user);
    } catch (e) {
      onError(e);
    }
  }

  Future<void> _saveTokenResponse(UserProfile data) async {
    final accessToken = data['access_token'] as String?;
    final refreshToken = data['refresh_token'] as String?;

    if (accessToken == null || accessToken.isEmpty) {
      throw Exception('Respons server tidak mengandung access_token.');
    }

    await _storage.write(key: _kAccessToken, value: accessToken);
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _storage.write(key: _kRefreshToken, value: refreshToken);
    }
  }

  Future<bool> refreshAccessToken() async {
    final refreshToken = await _storage.read(key: _kRefreshToken);
    if (refreshToken == null || refreshToken.isEmpty) return false;

    final res = await http.post(
      Uri.parse('${SsoConfig.baseUrl}/oauth/token'),
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded',
        'Accept': 'application/json',
      },
      body: {
        'grant_type': 'refresh_token',
        'refresh_token': refreshToken,
        'client_id': SsoConfig.clientId,
        'scope': SsoConfig.scopes,
      },
    );

    if (res.statusCode != 200) {
      await logout();
      return false;
    }

    await _saveTokenResponse(jsonDecode(res.body) as UserProfile);
    return true;
  }

  Future<UserProfile> getUserProfile() async {
    var token = await _storage.read(key: _kAccessToken);
    if (token == null) throw Exception('Sesi tidak ditemukan.');

    var res = await http.get(
      Uri.parse('${SsoConfig.baseUrl}/api/user'),
      headers: {'Authorization': 'Bearer $token', 'Accept': 'application/json'},
    );

    if (res.statusCode == 401) {
      final refreshed = await refreshAccessToken();
      if (!refreshed) throw Exception('Sesi berakhir, silakan login ulang.');

      token = await _storage.read(key: _kAccessToken);
      res = await http.get(
        Uri.parse('${SsoConfig.baseUrl}/api/user'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );
    }

    if (res.statusCode != 200) {
      throw Exception('Gagal memuat profil (${res.statusCode}): ${res.body}');
    }

    return jsonDecode(res.body) as UserProfile;
  }

  Future<void> logout() async {
    await _storage.delete(key: _kAccessToken);
    await _storage.delete(key: _kRefreshToken);
    await _storage.delete(key: _kCodeVerifier);
    await _storage.delete(key: _kOauthState);
  }

  void dispose() {
    _linkSub?.cancel();
  }
}
