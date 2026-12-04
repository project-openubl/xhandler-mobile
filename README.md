[![License](https://img.shields.io/github/license/project-openubl/xhandler-mobile?logo=apache)](https://www.apache.org/licenses/LICENSE-2.0)

[![Project Chat](https://img.shields.io/badge/zulip-join_chat-brightgreen.svg?style=for-the-badge&logo=zulip)](https://projectopenubl.zulipchat.com/)

# xhandler-mobile

App (Android/iOS, and Linux, Windows and macOS desktops) for a company to
create, sign and send SUNAT electronic documents, deliver them to its
customers and keep them backed up. Built with Flutter and
[flutter_rust_bridge](https://github.com/fzyzcjy/flutter_rust_bridge) on top of
[xhandler-rust](https://github.com/project-openubl/xhandler-rust).

Design: [docs/DESIGN.md](docs/DESIGN.md).

## Development

Requirements: Flutter (stable, see `FLUTTER_VERSION` in
`.github/workflows/ci.yml`), Rust, the Android SDK/NDK for Android builds
and Xcode for iOS and macOS builds. Windows builds need Visual Studio with
"Desktop development with C++" (including the C++ ATL). Linux builds need
clang, CMake, Ninja, GTK 3 and libsecret (Fedora: `sudo dnf install clang
cmake ninja-build gtk3-devel libsecret-devel`; Debian/Ubuntu: `sudo apt
install clang cmake ninja-build libgtk-3-dev libsecret-1-dev`).

On Linux the app keeps its data in
`~/.local/share/io.github.projectopenubl.xhandler/` and its keys in the
desktop's keyring (GNOME Keyring, KWallet), and opens and saves files through
the XDG desktop portal (`xdg-desktop-portal` with its GTK or KDE backend).

```shell
flutter run                         # on a connected device or emulator
flutter run -d linux                # as a desktop app (or -d windows, -d macos)
flutter test                        # Dart tests
(cd rust && cargo test)             # Rust bridge tests
(cd rust && cargo test -- --ignored)  # also sends to SUNAT beta
```

End-to-end walk through the app (company, catalog, quick sale, factura, nota de
crédito, voiding, PDF, reports) on a device or emulator, against SUNAT beta. It
starts from the welcome page, so uninstall the app first (`flutter drive`
reinstalls it but keeps its data). It needs internet and isn't run in CI, since
it depends on SUNAT beta being up. Screenshots of every step go to
`build/e2e_screenshots/`:

```shell
flutter drive --driver test_driver/integration_test.dart \
  --target integration_test/app_flow_test.dart -d <device>
```

On a desktop, `--dart-define=E2E_SIZE=390x844` walks through the app laid out
at that size (logical pixels), e.g. a phone's.

The Rust code the app calls lives in `rust/src/api/`. After changing it,
regenerate the Dart bindings (`lib/src/rust/`):

```shell
cargo install flutter_rust_bridge_codegen --version 2.13.0
flutter_rust_bridge_codegen generate
```

On desktops flutter_rust_bridge loads `rust/target/release/libxhandler_bridge.so`
before the app's own library when it exists: delete it if a `cargo build
--release` left an old one behind ("Content hash on Dart side ... is different
from Rust side").

`rust/Cargo.toml` pins
[xhandler-rust](https://github.com/project-openubl/xhandler-rust) by commit.
To work on both at once, temporarily point it to a local checkout:
`xhandler = { path = "../../xhandler-rust/xhandler" }`.

## License

- [Apache License, Version 2.0](https://www.apache.org/licenses/LICENSE-2.0)
