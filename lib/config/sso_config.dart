class SsoConfig {
  // static const String baseUrl = 'https://sso.example.com';
  static const String baseUrl = 'http://192.168.1.209:8000';
  static const String clientId =
      '01a26e75-d803-79e3-ad96-306dd23d836e'; // PASTE_CLIENT_ID_DARI_PASSPORT`
  //   php artisan passport:client --public

  //   What should we name the client? [Laravel]
  // ❯ Flutter SSO mobile

  //   Where should we redirect the request after authorization? [http://localhost/auth/callback]
  // ❯ flutterssoclient://oauth/callback

  //   Would you like to enable the device authorization flow for this client? (yes/no) [no]
  // ❯ no

  //    INFO  New client created successfully.

  //   Client ID ............................................................................................ 01a26e75-d803-79e3-ad96-306dd23d836e

  static const String redirectUri = 'flutterssoclient://oauth/callback';
  static const String scopes = '*';
}
