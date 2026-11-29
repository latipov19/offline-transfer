# 📡 Offline Transfer

> **No internet. No cloud. No server.** — Peer-to-peer file transfer app built with Flutter.

Offline Transfer lets you send and receive files between devices over Wi-Fi Direct and Bluetooth — completely offline, with no servers or cloud storage involved.

---

## ✨ Features

- 🔗 **Peer-to-Peer Connection** — Wi-Fi Direct via Nearby Connections API
- 📷 **QR Code Pairing** — Fast and easy device discovery
- ⚡ **Native data plane** — files stream as 1 MiB records with hardware-accelerated AES-256-GCM
- 📦 **Any size** — files stream straight from the system picker; nothing is copied first
- ✅ **SHA-256 Integrity Check** — a file only counts as delivered once both hashes match
- ⏸️ **Resume Support** — fsynced checkpoints every 16 MiB; resend to continue
- 📂 **All File Types** — Images, videos, documents, archives, and more
- 📜 **Transfer History** — Persistent history stored locally with Hive
- 🪟 **Liquid-glass UI** — iOS-style glass, large titles, live dark / light / system theme
- 🌐 **Three languages** — O‘zbekcha, Русский, English (switch live in Settings, or follow the phone)
- ✨ **Animated intro** — the logo assembles and flies into the home screen; tap to skip

---

## 🛠️ Tech Stack

| Technology | Purpose |
|------------|---------|
| **Flutter 3.x** | Cross-platform UI framework |
| `nearby_connections` | Wi-Fi Direct / Bluetooth P2P |
| `qr_flutter` + `mobile_scanner` | QR code generation & scanning |
| `hive` + `hive_flutter` | Local database for history & settings |
| Kotlin `TransferEngine` | Nearby STREAM payloads, AES-256-GCM, SHA-256, checkpoints, document picker |
| `crypto` (HMAC-SHA256) | Authenticated control messages |
| `permission_handler` | Runtime permissions management |

---

## 📱 Platform Support

| Platform | Status |
|----------|--------|
| Android | ✅ Supported |
| iOS | 🔄 In progress |
| Web | ⚠️ Limited (Nearby API unavailable) |

---

## 🚀 Getting Started

### Prerequisites
- Flutter SDK `^3.13.4`
- Dart SDK `^3.13.4`
- Android Studio or VS Code

### Installation

```bash
# Clone the repository
git clone https://github.com/latipov19/offline-transfer.git
cd offline-transfer

# Install dependencies
flutter pub get

# Generate Hive adapters
dart run build_runner build

# Run the app
flutter run
```

---

## 📁 Project Structure

```
android/app/src/main/kotlin/.../
├── TransferEngine.kt  # Native data plane (Nearby streams, picker, storage)
└── SecureStream.kt    # Record format: AES-256-GCM + SHA-256 + checkpoints
lib/
├── core/
│   ├── constants/     # App-wide constants
│   ├── permissions/   # Permission handling
│   └── utils/         # Formatting helpers
├── models/            # Data models (Hive adapters, protocol messages)
├── repositories/      # Data access layer
├── screens/           # UI screens
│   ├── home_screen.dart
│   ├── send_screen.dart
│   ├── receive_screen.dart
│   ├── transfer_screen.dart
│   ├── history_screen.dart
│   └── settings_screen.dart
├── services/          # Business logic
│   ├── nearby_service.dart
│   ├── transfer_engine.dart    # Dart side of the native engine
│   ├── transfer_service.dart   # Protocol v3 orchestration
│   ├── encryption_service.dart
│   └── storage_service.dart
├── theme/             # Glass palette, typography, theme controller
├── widgets/           # Glass components, transfer panels
└── main.dart
tool/
└── generate_icon_sources.dart  # Rebuilds icons from icon/*.webp
```

### Translations

Texts live in `lib/l10n/app_en.arb` (template), `app_uz.arb` and `app_ru.arb`.
Edit them, then run `flutter gen-l10n` (it also runs automatically on build).

### App icon

The artwork lives in `icon/`. To regenerate every launcher size:

```bash
dart run tool/generate_icon_sources.dart
dart run flutter_launcher_icons
```

---

## 🔐 Security

- A fresh 256-bit session key is shared only through the receiver's QR code
- File data: **AES-256-GCM** per 1 MiB record, bound to the transfer, record index and size
- Control messages: **HMAC-SHA256**
- **SHA-256** of every file is compared before it is reported as delivered
- No internet connection required — your data never leaves the two devices

See [docs/TRANSFER_VALIDATION.md](docs/TRANSFER_VALIDATION.md) for the protocol details.

---

## 🧪 Tests

```bash
flutter test                                   # protocol, localization, UI in 3 languages
cd android && ./gradlew :app:testDebugUnitTest # native AES-GCM record codec
```

---

## 👨‍💻 Author

**Latipov** — [@latipov19](https://github.com/latipov19)

---

## 📄 License

This project is licensed under the [MIT License](LICENSE).
