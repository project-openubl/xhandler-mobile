import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Linux, macOS or Windows, rather than a phone or tablet (Android, iOS).
/// Follows [defaultTargetPlatform], so tests can switch it with
/// `debugDefaultTargetPlatformOverride`.
bool get isDesktop => switch (defaultTargetPlatform) {
  TargetPlatform.linux ||
  TargetPlatform.macOS ||
  TargetPlatform.windows => true,
  _ => false,
};

bool get _apple => switch (defaultTargetPlatform) {
  TargetPlatform.macOS || TargetPlatform.iOS => true,
  _ => false,
};

/// A keyboard shortcut: Ctrl+[key], or ⌘[key] on Apple's keyboards
SingleActivator shortcut(LogicalKeyboardKey key) =>
    SingleActivator(key, control: !_apple, meta: _apple);

/// How [shortcut] of [key] is written, e.g. "Ctrl+N" or "⌘N"
String shortcutLabel(LogicalKeyboardKey key) =>
    _apple ? '⌘${key.keyLabel}' : 'Ctrl+${key.keyLabel}';
