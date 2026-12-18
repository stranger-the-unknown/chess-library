import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../models/book_view.dart';
import '../widgets/responsive.dart';

abstract final class DisplayOrientation {
  static bool get mobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  // Classify the physical display, independent of the current window rotation.
  static ReadingRotation get standard {
    final display =
        WidgetsBinding.instance.platformDispatcher.views.first.display;
    return defaultFor(display.size / display.devicePixelRatio);
  }

  static ReadingRotation defaultFor(Size size) => Layout.isTabletScreen(size)
      ? ReadingRotation.landscape
      : ReadingRotation.portrait;

  static Future<void> restore() async {
    if (!mobile) return;
    await SystemChrome.setPreferredOrientations(
        standard == ReadingRotation.landscape
            ? const [
                DeviceOrientation.landscapeLeft,
                DeviceOrientation.landscapeRight
              ]
            : const [DeviceOrientation.portraitUp]);
  }

  // While reading, request a single fixed orientation. Never subscribe the
  // page to the accelerometer, even if system auto-rotate is enabled.
  static Future<void> reading(ReadingRotation? mode) async {
    if (!mobile) return;
    await SystemChrome.setPreferredOrientations(switch (mode ?? standard) {
      ReadingRotation.portrait => const [DeviceOrientation.portraitUp],
      ReadingRotation.landscape => const [DeviceOrientation.landscapeLeft],
    });
  }
}
