import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../models/book_view.dart';
import '../widgets/responsive.dart';

abstract final class DisplayOrientation {
  static bool get mobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);
  static const _landscape = [
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight
  ];
  static const _portrait = [DeviceOrientation.portraitUp];

  static Future<void> restore() async {
    if (!mobile) return;
    final display =
        WidgetsBinding.instance.platformDispatcher.views.first.display;
    final logical = display.size / display.devicePixelRatio;
    await SystemChrome.setPreferredOrientations(
        Layout.isTabletScreen(logical) ? _landscape : _portrait);
  }

  static Future<void> reading(ReadingRotation mode) async {
    if (!mobile) return;
    await SystemChrome.setPreferredOrientations(switch (mode) {
      ReadingRotation.auto => DeviceOrientation.values,
      ReadingRotation.portrait => _portrait,
      ReadingRotation.landscape => _landscape,
    });
  }
}
