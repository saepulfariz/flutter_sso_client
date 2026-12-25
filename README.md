# Flutter SSO Client

Aplikasi klien Flutter untuk autentikasi Single Sign-On (SSO) menggunakan alur **OAuth 2.0 Authorization Code + PKCE (S256)** yang terintegrasi dengan server **Laravel Passport**.

## Fitur Utama

- **OAuth 2.0 + PKCE (S256)** — Menghasilkan `code_verifier`, `code_challenge`, dan `state` acak secara aman untuk melindungi alur otorisasi.
- **Validasi State (CSRF Protection)** — Memastikan parameter `state` pada callback sesuai dengan yang disimpan sebelum login.
- **Deep Link Callback** — Menangani redirect `flutterssoclient://oauth/callback` menggunakan `app_links` dan membuka browser sistem dengan `url_launcher`.
- **Penyimpanan Token Aman** — Menyimpan `access_token`, `refresh_token`, `code_verifier`, dan `state` menggunakan `flutter_secure_storage` (Android Keystore / iOS Keychain).
- **Auto Refresh Token** — Otomatis memperbarui `access_token` menggunakan `refresh_token` ketika endpoint `/api/user` mengembalikan status `401`.
- **Manajemen Sesi & Profil** — Mengecek sesi aktif saat aplikasi dibuka, menampilkan profil pengguna (`name`, `email`, `id`), memuat ulang profil, dan logout (menghapus token lokal).

## Alur Autentikasi

```mermaid
sequenceDiagram
    participant App as Flutter App
    participant Browser as Browser Sistem
    participant Server as SSO Server (Laravel Passport)

    App->>App: Generate PKCE (verifier, challenge S256) & state
    App->>Browser: Buka /oauth/authorize dengan challenge & state
    Browser->>Server: User login & menyetujui otorisasi
    Server-->>Browser: Redirect ke flutterssoclient://oauth/callback?code=...&state=...
    Browser-->>App: Deep link diterima oleh app_links
    App->>App: Validasi state & ambil code_verifier
    App->>Server: POST /oauth/token (code + code_verifier)
    Server-->>App: access_token & refresh_token
    App->>App: Simpan token di flutter_secure_storage
    App->>Server: GET /api/user (Bearer access_token)
    Server-->>App: Data profil pengguna
```

## Struktur Proyek

```text
lib/
├── main.dart                    # Inisialisasi aplikasi & pengecekan sesi awal
├── config/
│   └── sso_config.dart          # Konfigurasi baseUrl, clientId, redirectUri, dan scopes
├── services/
│   ├── pkce_helper.dart         # Generator PKCE (code_verifier, code_challenge S256, state)
│   └── sso_auth_service.dart    # Logika login, deep link callback, token exchange, refresh, profil, dan logout
└── screens/
    ├── login_screen.dart        # Halaman login SSO & listener callback
    └── home_screen.dart         # Halaman profil pengguna, refresh profil, dan logout
```

## Prasyarat & Dependensi

- **Dart SDK**: `^3.13.2`
- **Flutter SDK** terbaru yang kompatibel
- **Server SSO** (contoh: Laravel dengan Laravel Passport) yang menyediakan endpoint:
  - `GET /oauth/authorize`
  - `POST /oauth/token`
  - `GET /api/user`

Dependensi utama (`pubspec.yaml`):

| Paket | Versi | Fungsi |
| :--- | :--- | :--- |
| `http` | `^1.7.0` | Permintaan HTTP ke endpoint token dan profil |
| `crypto` | `^3.0.8` | Hashing SHA-256 untuk PKCE `code_challenge` |
| `flutter_secure_storage` | `^11.2.0` | Penyimpanan aman token dan state OAuth |
| `url_launcher` | `^6.3.3` | Membuka halaman otorisasi SSO di browser eksternal |
| `app_links` | `^7.2.2` | Menangkap deep link redirect callback |

## Konfigurasi

### 1. Buat Public Client di Laravel Passport

Jalankan perintah berikut pada project server SSO Anda:

```bash
php artisan passport:client --public
```

Isi prompt sesuai contoh berikut:

- **Name**: `Flutter SSO mobile`
- **Redirect URI**: `flutterssoclient://oauth/callback`
- **Device authorization flow**: `no`

Salin **Client ID** yang dihasilkan.

### 2. Sesuaikan `lib/config/sso_config.dart`

Perbarui `baseUrl`, `clientId`, `redirectUri`, dan `scopes` sesuai server Anda:

```dart
class SsoConfig {
  static const String baseUrl = 'http://192.168.1.209:8000'; // Ganti dengan URL server SSO
  static const String clientId = 'YOUR_PASSPORT_CLIENT_ID';
  static const String redirectUri = 'flutterssoclient://oauth/callback';
  static const String scopes = '*';
}
```

> **Catatan**: Untuk produksi, gunakan `https://` pada `baseUrl`. Jika menggunakan `http://` saat pengembangan lokal di Android, pastikan koneksi diizinkan oleh konfigurasi jaringan/cleartext perangkat Anda.

### 3. Konfigurasi Deep Link Platform

Konfigurasi berikut sudah disiapkan di proyek ini. Jika Anda mengubah `redirectUri`, pastikan nilai `scheme`, `host`, dan `pathPrefix` ikut disesuaikan:

- **Android** ([AndroidManifest.xml](android/app/src/main/AndroidManifest.xml)):
  - `android:launchMode="singleTask"` pada `MainActivity`
  - `<intent-filter>` dengan `scheme="flutterssoclient"`, `host="oauth"`, `pathPrefix="/callback"`
- **iOS** ([Info.plist](ios/Runner/Info.plist)):
  - `CFBundleURLTypes` dengan `CFBundleURLSchemes` berisi `flutterssoclient`

## Cara Menjalankan

1. Pasang dependensi:

   ```bash
   flutter pub get
   ```

2. Pastikan server SSO aktif dan dapat diakses dari perangkat/emulator.

3. Jalankan aplikasi:

   ```bash
   flutter run
   ```

## Catatan Keamanan & Pengembangan

- Aplikasi ini menggunakan **public client** dengan **PKCE** sehingga tidak menyimpan `client_secret` di dalam aplikasi mobile.
- `logout()` saat ini menghapus token dan state secara lokal di perangkat (`flutter_secure_storage`). Jika diperlukan pencabutan sesi di sisi server, tambahkan pemanggilan endpoint revoke/logout ke server SSO.
- Respons `GET /api/user` yang ditampilkan pada `HomeScreen` mengharapkan field `id`, `name`, dan `email`.
