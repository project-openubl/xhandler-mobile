import 'package:flutter/widgets.dart';

/// Material 3's window size classes, by the width of the window (not the
/// device: a desktop window can be narrow and a phone can split its screen)
enum WindowSize {
  /// Phones in portrait
  compact,

  /// Tablets in portrait, phones in landscape, narrow windows
  medium,

  /// Tablets in landscape, laptops: room for a list and its detail
  expanded,

  /// Wide windows: also room for a permanent side menu
  large;

  static WindowSize of(BuildContext context) =>
      switch (MediaQuery.sizeOf(context).width) {
        < 600 => compact,
        < 840 => medium,
        < 1200 => expanded,
        _ => large,
      };
}
