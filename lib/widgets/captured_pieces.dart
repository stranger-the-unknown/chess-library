import 'package:flutter/material.dart';

import '../models/chess_engine.dart' as engine;
import 'active_pieces.dart';

/// Bir tarafın aldığı taşları ve materyal farkını gösterir.
class CapturedPieces extends StatelessWidget {
  /// Taşları gösterilecek olan taraf (yani rakibinden aldığı taşlar).
  final engine.Color side;
  final engine.ChessGame game;
  final double size;

  const CapturedPieces({
    super.key,
    required this.side,
    required this.game,
    this.size = 18,
  });

  static const Map<engine.PieceType, int> _startCounts = {
    engine.PieceType.pawn: 8,
    engine.PieceType.knight: 2,
    engine.PieceType.bishop: 2,
    engine.PieceType.rook: 2,
    engine.PieceType.queen: 1,
  };

  @override
  Widget build(BuildContext context) {
    final opponent =
        side == engine.Color.white ? engine.Color.black : engine.Color.white;
    final remaining = game.pieceCounts(opponent);

    // Terfi eden piyon "alınmış" sayılmamalı.
    //
    // Sayım başlangıç takımına göre yapılıyor: rakip bir piyonu vezire
    // çevirdiğinde piyon eksiliyor ve şeritte alınmış gibi görünüyordu;
    // ikinci vezir de fazladan sayıldığı için "eksi" çıkıp hiç
    // gösterilmiyordu. Fazla taş sayısı kadar piyon düşülüyor.
    int promoted = 0;
    _startCounts.forEach((type, start) {
      if (type == engine.PieceType.pawn) return;
      final extra = (remaining[type] ?? 0) - start;
      if (extra > 0) promoted += extra;
    });

    final captured = <engine.PieceType, int>{};
    _startCounts.forEach((type, start) {
      var missing = start - (remaining[type] ?? 0);
      if (type == engine.PieceType.pawn) missing -= promoted;
      if (missing > 0) captured[type] = missing;
    });

    final balance = game.materialBalance;
    final advantage = side == engine.Color.white ? balance : -balance;

    // Şerit oyuncu satırının yarısı kadar yer alıyor (360 dp'lik bir
    // telefonda ~151 dp), dolu bir takım ise ~190 dp istiyor: çok taş
    // alınan oyunlarda son taşlar ve "+5" yazısı ekranın kenarında
    // kesiliyordu. `FittedBox` yer yetmediğinde şeridin tamamını
    // küçültüp sığdırıyor; yer varsa hiçbir şey değişmiyor.
    if (captured.isEmpty && advantage <= 0) return SizedBox(height: size + 2);
    return ActivePieces(
        builder: (icon) => SizedBox(
              height: size + 2,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final type in const [
                      engine.PieceType.pawn,
                      engine.PieceType.knight,
                      engine.PieceType.bishop,
                      engine.PieceType.rook,
                      engine.PieceType.queen,
                    ])
                      if (captured[type] != null)
                        _stack(
                            icon,
                            engine.Piece(type, opponent),
                            captured[type]!,
                            opponent == engine.Color.black &&
                                Theme.of(context).brightness ==
                                    Brightness.dark),
                    if (advantage > 0)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Text(
                          '+$advantage',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ));
  }

  /// Aynı türden taşlar üst üste bindirilerek yer kazanılır.
  Widget _stack(PieceIcon render, engine.Piece piece, int count, bool outline) {
    final glyph = render(piece, size);
    final icon = !outline
        ? glyph
        : Stack(
            clipBehavior: Clip.none,
            children: [
              for (final offset in const [
                Offset(-1, 0),
                Offset(1, 0),
                Offset(0, -1),
                Offset(0, 1)
              ])
                Transform.translate(
                  offset: offset,
                  child: ColorFiltered(
                    colorFilter:
                        const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                    child: glyph,
                  ),
                ),
              glyph,
            ],
          );
    final overlap = size * 0.42;
    return Padding(
      padding: const EdgeInsets.only(right: 5),
      child: SizedBox(
        width: size + overlap * (count - 1),
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (int i = 0; i < count; i++)
              Positioned(
                left: i * overlap,
                child: icon,
              ),
          ],
        ),
      ),
    );
  }
}
