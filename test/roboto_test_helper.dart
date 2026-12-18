import 'dart:io';

import 'package:flutter/services.dart';

/// Android'in yazı tipi (Roboto) Flutter'ın önbelleğinden.
///
/// Test ortamının varsayılan yazı tipi her harfi kare çiziyor; adlar
/// gerçekte olduğundan çok daha geniş ölçülür ve "telefonda sığıyor mu"
/// sorusu anlamsızlaşır.
Future<void> loadRoboto() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final dir = '$root/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  for (final file in ['Roboto-Regular.ttf', 'Roboto-Bold.ttf']) {
    final bytes = File('$dir/$file').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}
