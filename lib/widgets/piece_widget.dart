import 'dart:io' show Platform;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show SynchronousFuture, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../models/chess_engine.dart' as engine;
import '../services/settings_service.dart';

/// Tek bir satranç taşını, seçili taş takımından çizer.
class PieceWidget extends StatelessWidget {
  final engine.Piece piece;
  final double size;

  /// Belirtilmezse ayarlardaki takım kullanılır.
  final String? pieceSet;

  const PieceWidget({
    super.key,
    required this.piece,
    required this.size,
    this.pieceSet,
  });

  /// "wp", "bq" gibi dosya kodu.
  static String codeFor(engine.Piece piece) {
    final color = piece.color == engine.Color.white ? 'w' : 'b';
    final type = switch (piece.type) {
      engine.PieceType.pawn => 'p',
      engine.PieceType.knight => 'n',
      engine.PieceType.bishop => 'b',
      engine.PieceType.rook => 'r',
      engine.PieceType.queen => 'q',
      engine.PieceType.king => 'k',
    };
    return '$color$type';
  }

  static String unicodeFor(engine.Piece piece) {
    final isWhite = piece.color == engine.Color.white;
    return switch (piece.type) {
      engine.PieceType.king => isWhite ? '♔' : '♚',
      engine.PieceType.queen => isWhite ? '♕' : '♛',
      engine.PieceType.rook => isWhite ? '♖' : '♜',
      engine.PieceType.bishop => isWhite ? '♗' : '♝',
      engine.PieceType.knight => isWhite ? '♘' : '♞',
      engine.PieceType.pawn => isWhite ? '♙' : '♟',
    };
  }

  @override
  Widget build(BuildContext context) {
    final set = pieceSet ?? SettingsService.instance.pieceSet;
    final path = BoardAssets.piecePath(set, codeFor(piece));
    final view = View.of(context);
    if (!kIsWeb &&
        Platform.isAndroid &&
        view.physicalSize.shortestSide <= 720 &&
        set != 'pixel' &&
        size * view.devicePixelRatio <= 120) {
      return Image(
        image: SmoothPieceImage(path),
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, error, stack) => SvgPicture.asset(path,
            width: size, height: size, fit: BoxFit.contain),
      );
    }
    // Taşlar vektör (SVG) olarak saklanır: her ölçüde net çıkar ve dosya
    // boyutu küçüktür. Çözümlenen çizim flutter_svg tarafından
    // önbelleklenir, uzun listelerde yeniden ayrıştırılmaz.
    return SvgPicture.asset(
      path,
      width: size,
      height: size,
      fit: BoxFit.contain,
      placeholderBuilder: (context) => SizedBox(width: size, height: size),
    );
  }
}

/// Use a single supersampled texture per piece, shared by the board, drag
/// overlay and animations via Flutter's bounded image cache.
class SmoothPieceImage extends ImageProvider<SmoothPieceImage> {
  const SmoothPieceImage(this.path);
  final String path;

  @override
  Future<SmoothPieceImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
          SmoothPieceImage key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(_render());

  Future<ImageInfo> _render() async {
    const side = 240;
    final svg = await vg.loadPicture(SvgAssetLoader(path), null);
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final scale = side / svg.size.longestSide;
      canvas.translate((side - svg.size.width * scale) / 2,
          (side - svg.size.height * scale) / 2);
      canvas.scale(scale);
      canvas.drawPicture(svg.picture);
      final picture = recorder.endRecording();
      try {
        return ImageInfo(image: await picture.toImage(side, side));
      } finally {
        picture.dispose();
      }
    } finally {
      svg.picture.dispose();
    }
  }

  @override
  bool operator ==(Object other) =>
      other is SmoothPieceImage && path == other.path;
  @override
  int get hashCode => path.hashCode;
}
