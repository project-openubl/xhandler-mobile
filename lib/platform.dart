import 'package:flutter/foundation.dart';

/// Linux, macOS or Windows, rather than a phone or tablet (Android, iOS).
/// Follows [defaultTargetPlatform], so tests can switch it with
/// `debugDefaultTargetPlatformOverride`.
bool get isDesktop => switch (defaultTargetPlatform) {
  TargetPlatform.linux ||
  TargetPlatform.macOS ||
  TargetPlatform.windows => true,
  _ => false,
};
