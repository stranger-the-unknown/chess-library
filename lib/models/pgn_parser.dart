import 'dart:convert';

import '../l10n/app_strings.dart';
import 'chess_engine.dart' as engine;
import 'move_count.dart';

/// PGN metinlerini okur ve yazar.
///
/// Hamle eşleştirmesi, SAN gösterimini elle çözümlemek yerine pozisyondaki
/// tüm yasal hamlelerin SAN karşılığını üretip metinle karşılaştırarak
/// yapılır. Böylece ayırt etme ("Nbd2"), az terfi ("e8=N"), en passant ve
/// rok gibi tüm özel durumlar motorun kendi kurallarıyla tutarlı olur.
class PgnParser {
  late engine.ChessGame game;

  /// Okunan hamleler, UCI gösteriminde.
  final List<String> moves = <String>[];
  final List<List<String>> variations = [];

  /// PGN başlıkları (Event, White, Black, Date, Result, FEN ...).
  final Map<String, String> headers = <String, String>{};

  /// PGN'de `[FEN "..."]` varsa başlangıç pozisyonu; yoksa `null`.
  String? startFen;

  /// Oyun sonucu: "1-0", "0-1", "1/2-1/2" veya `null`.
  String? gameResult;

  /// Çözümlenemeyen hamle metinleri (kullanıcıya uyarı göstermek için).
  final List<String> skippedTokens = <String>[];

  /// `[FEN "..."]` başlığı vardı ama okunamadı mı?
  ///
  /// Böyle bir oyunda hamleler **standart açılıştan** oynanıyor ve
  /// ortaya bambaşka bir parti çıkabiliyor. Eskiden bu sessizdi.
  bool startFenRejected = false;

  /// Bir `{` yorumu ya da `(` varyantı kapanmadan dosya bitti mi?
  ///
  /// Böyle bir oyunda açılan parantezden sonrası yorum sayılıyor, yani
  /// geri kalan hamleler okunmuyor. Eskiden bu sessizdi: oyun tek hamleyle
  /// ve hiçbir uyarı olmadan geliyordu.
  bool unclosedAnnotation = false;

  PgnParser() {
    game = engine.ChessGame();
  }

  bool parse(String pgn, {bool Function(PgnGame)? include}) {
    moves.clear();
    variations.clear();
    headers.clear();
    skippedTokens.clear();
    startFenRejected = false;
    unclosedAnnotation = false;
    startFen = null;
    gameResult = null;

    try {
      pgn = pgn.replaceFirst('\uFEFF', '');
      _readHeaders(pgn);

      final fenHeader = headers['FEN'];
      if (fenHeader != null &&
          engine.ChessGame.validateFen(fenHeader) == null) {
        startFen = fenHeader;
        game = engine.ChessGame.fromFen(fenHeader);
      } else {
        startFenRejected = fenHeader != null;
        game = engine.ChessGame();
      }

      final annotated = _normalizeUnicode(_stripDecorations(pgn));
      var body = _stripParentheses(annotated);
      // Boşluklu yazılmış sonuç ("1/2 - 1/2") da sonuçtur.
      body = body.replaceAllMapped(
        RegExp(r'(?<![\w/])(1/2|1|0)\s+-\s+(1/2|1|0)(?![\w/])'),
        (m) {
          final joined = '${m[1]}-${m[2]}';
          return const {'1-0', '0-1', '1/2-1/2'}.contains(joined)
              ? joined
              : m[0]!;
        },
      );

      final resultMatch = RegExp(r'(1-0|0-1|1/2-1/2)').firstMatch(body);
      gameResult = resultMatch?.group(1) ?? headers['Result'];
      if (gameResult == '*') gameResult = null;

      // Filter using the same normalized result as the saved game (the
      // movetext can override the Result tag), before expensive SAN work.
      if (include != null && !include(PgnGame(headers: headers, result: gameResult, uciMoves: const []))) return false;

      for (final token in _tokenize(body)) {
        // Hamle olmayan işaretler ("e.p.", tek başına "!", "+-", "=") hamle
        // kaybı değil: "okunamayan hamle" sayılmıyor.
        if (_isAnnotationOnly(token)) continue;
        final uci = _matchSanToken(token);
        if (uci == null) {
          skippedTokens.add(token);
          continue;
        }
        game.makeUciMove(uci);
        moves.add(uci);
      }
      if (annotated.contains('(') && !unclosedAnnotation && skippedTokens.isEmpty) {
        _readBranches(annotated);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  // A PGN parenthesis replaces the immediately preceding move. Keep
  // parser state for the main line separate from optional annotations.
  void _readBranches(String text) {
    final reader = PgnParser();
    reader.game = startFen == null
        ? engine.ChessGame()
        : engine.ChessGame.fromFen(startFen!);
    var path = <String>[];
    engine.ChessGame? before;
    final stack = <(engine.ChessGame, engine.ChessGame?, List<String>, bool)>[];
    var valid = true;
    var total = 0;
    final ordered = <List<String>>[];
    for (final token in _tokenize(text.replaceAll('(', ' ( ').replaceAll(')', ' ) '))) {
      if (token == '(') {
        // Limit expansion of deeply nested or malformed input.
        if (stack.length >= 64 || total + path.length > 100000) return;
        stack.add((reader.game, before, path, valid));
        valid = valid && before != null && path.isNotEmpty;
        if (valid) {
          reader.game = before.copy();
          path = path.sublist(0, path.length - 1);
          total += path.length;
          ordered.add(path);
        }
        before = null;
      } else if (token == ')') {
        if (stack.isEmpty) continue;
        if (path != stack.last.$3 && (!valid || before == null)) {
          ordered.remove(path);
        }
        final previous = stack.removeLast();
        reader.game = previous.$1;
        before = previous.$2;
        path = previous.$3;
        valid = previous.$4;
      } else if (valid && !_isAnnotationOnly(token)) {
        final uci = reader._matchSanToken(token);
        if (uci == null) {
          valid = false;
          continue;
        }
        before = reader.game.copy();
        reader.game.makeUciMove(uci);
        path.add(uci);
      }
    }
    variations.addAll(ordered);
  }

  void _readHeaders(String pgn) {
    // Değer, kaçırılmış tırnak içerebilir. Yazan taraf `"` yerine `\"`,
    // `\` yerine `\\` yazıyor ([_escapeTag]); okuyan taraf bu kuralı
    // bilmiyordu. `"([^"]*)"` deseni kaçırılmış tırnağı bitiş sanıyor,
    // ardından `]` bulamayıp eşleşmenin tamamını düşürüyordu: adında
    // tırnak olan bir oyuncunun başlığı **tümden kayboluyordu**. Kendi
    // ürettiğimiz dosyayı kendimiz okuyamıyorduk.
    final regex = RegExp(r'\[\s*(\w+)\s*"((?:[^"\\]|\\.)*)"\s*\]');
    for (final match in regex.allMatches(pgn)) {
      headers[_canonicalTag(match.group(1)!)] = _unescapeTag(match.group(2)!);
    }
  }

  /// [_escapeTag]'in tersi.
  ///
  /// Yalnızca yazarken ürettiğimiz iki kaçış çözülüyor. Standart dışı
  /// üreticilerden gelen `\t` gibi diziler olduğu gibi kalsın: onları da
  /// çözmek, kaçış niyeti olmayan ters bölüleri sessizce silerdi.
  static String _unescapeTag(String value) =>
      value.replaceAllMapped(RegExp(r'\\([\\"])'), (m) => m.group(1)!);

  /// Bilinen PGN başlıklarını standart yazıma çeker.
  ///
  /// Çevrimiçi sitelerin kimi dışa aktarması `[white "ad"]` gibi küçük
  /// harfle yazıyor; o zaman oyuncu adı okunmuyordu ve kartta tek satır
  /// kalıyordu.
  static String _canonicalTag(String key) {
    const known = {
      'event': 'Event',
      'site': 'Site',
      'date': 'Date',
      'round': 'Round',
      'white': 'White',
      'black': 'Black',
      'result': 'Result',
      'fen': 'FEN',
      'setup': 'SetUp',
      'utcdate': 'UTCDate',
      'utctime': 'UTCTime',
      'whiteelo': 'WhiteElo',
      'blackelo': 'BlackElo',
      'timecontrol': 'TimeControl',
      'termination': 'Termination',
      'eco': 'ECO',
      'opening': 'Opening',
    };
    return known[key.toLowerCase()] ?? key;
  }

  /// Gövdedeki Unicode süsleri düz karşılıklarına çevirir.
  ///
  /// `1… e5` biçimindeki üç nokta hamle numarası süzgecine takılmıyor,
  /// `½-½` de sonuç olarak tanınmıyordu: ikisi de "okunamayan hamle"
  /// sayılıp uyarı üretiyordu. Yalnızca gövdeye uygulanıyor; başlıklar
  /// (oyuncu adlarındaki uzun tire gibi) olduğu gibi kalıyor.
  static String _normalizeUnicode(String body) {
    return body
        .replaceAll('\u2026', '...')
        .replaceAll('\u00bd', '1/2')
        .replaceAll('\u2013', '-')
        .replaceAll('\u2014', '-');
  }

  /// Başlıkları, yorumları, varyasyonları ve NAG işaretlerini temizler.
  String _stripDecorations(String pgn) {
    var clean = pgn.replaceAll(RegExp(r'^\s*%.*$', multiLine: true), ' ');
    // Başlıklar tırnağa bakılarak siliniyor ([_readHeaders] ile aynı kalıp).
    // Eskiden ilk `]`'e kadar siliniyordu: değerinde köşeli ayraç olan bir
    // başlık (`[Event "Titled Tuesday [Early] 2024"]`) hamle metnine artık
    // bırakıyor, sorunsuz okunan oyun "eksik okundu" diye işaretleniyordu;
    // kalan artıkta açık bir `(` varsa oyunun bütün hamleleri yutuluyordu.
    clean = clean.replaceAll(
        RegExp(r'\[\s*\w+\s*"(?:[^"\\]|\\.)*"\s*\]'), ' ');
    // Yorumlar köşeli ayraçlardan önce: yorumun içindeki tek bir `[`,
    // sonraki `[%clk …]`'in `]`'ine kadar aradaki hamleleri de siliyordu.
    clean = _stripBraces(clean);
    clean = clean.replaceAll(RegExp(r';[^\n]*'), ' ');
    clean = clean.replaceAll(RegExp(r'\[[^\]]*\]'), ' ');
    clean = clean.replaceAll(RegExp(r'\$\d+'), ' ');
    return clean;
  }

  /// Süslü parantezli yorumları kaldırır.
  ///
  /// Önce iç içe sayarak: dengeli iç içe yorumlar (`{a {b} c}`) tek yorum
  /// sayılıyor; çevrimiçi PGN'lerde saat ve değerlendirme
  /// `{[%clk 0:10:00]}` biçiminde geliyor ve düz regex artan `}`
  /// bırakıyordu.
  ///
  /// Ayraçlar dengeli çıkmazsa PGN'in kendi kuralı deneniyor: yorumlar iç
  /// içe olmaz, yorum ilk `}` ile biter, içindeki `{` sıradan bir harftir.
  /// Eskiden içinde tek bir `{` geçen yorum (`{ a { b } e5 ...`) oyunun
  /// geri kalanını yutuyordu. O da kapanmıyorsa yorum gerçekten açık
  /// kalmış.
  String _stripBraces(String input) {
    final nested = StringBuffer();
    int depth = 0;
    for (final rune in input.runes) {
      final char = String.fromCharCode(rune);
      if (char == '{') {
        depth++;
      } else if (char == '}') {
        if (depth > 0) depth--;
      } else if (depth == 0) {
        nested.write(char);
      }
    }
    if (depth == 0) return nested.toString();

    final flat = StringBuffer();
    var inComment = false;
    for (final rune in input.runes) {
      final char = String.fromCharCode(rune);
      if (inComment) {
        if (char == '}') inComment = false;
      } else if (char == '{') {
        inComment = true;
      } else if (char != '}') {
        flat.write(char);
      }
    }
    if (!inComment) return flat.toString();
    unclosedAnnotation = true;
    return nested.toString();
  }

  /// İç içe olsa dahi parantezli varyasyonları kaldırır.
  String _stripParentheses(String input) {
    final buffer = StringBuffer();
    int depth = 0;
    for (final rune in input.runes) {
      final char = String.fromCharCode(rune);
      if (char == '(') {
        depth++;
      } else if (char == ')') {
        if (depth > 0) depth--;
      } else if (depth == 0) {
        buffer.write(char);
      }
    }
    if (depth > 0) unclosedAnnotation = true;
    return buffer.toString();
  }

  List<String> _tokenize(String body) {
    var text = body
        .replaceAll('1-0', ' ')
        .replaceAll('0-1', ' ')
        .replaceAll('1/2-1/2', ' ')
        .replaceAll('*', ' ');
    // Hamle numaraları: "12." veya "12..."
    text = text.replaceAll(RegExp(r'\b\d+\.(\.\.)?'), ' ');
    return text
        .split(RegExp(r'\s+'))
        // "1. ...e5" ya da "1. ... e5": numaradan kalan noktalar hamlenin
        // parçası değil. Yapışık yazılınca ("...e5") hamle kayboluyor, ayrı
        // yazılınca "..." okunamayan hamle sayılıyordu.
        .map((token) => token.trim().replaceFirst(RegExp(r'^\.+'), ''))
        .where((token) => token.isNotEmpty)
        .toList();
  }

  /// Hamle taşımayan belirteç: "e.p.", ya da yalnızca değerlendirme
  /// işaretlerinden oluşan bir parça.
  static bool _isAnnotationOnly(String token) =>
      RegExp(r'^(e\.?p\.?|[!?+\-=/~]+)$', caseSensitive: false)
          .hasMatch(token) ||
      _normalizeSan(token).isEmpty;

  /// SAN metnini bu pozisyondaki bir hamleyle eşler.
  String? _matchSanToken(String token) {
    final wanted = _normalizeSan(token);
    if (wanted.isEmpty) return null;

    final moves = game.allLegalMoves();

    // Önce hedef karesi tutan hamleleri dene: SAN üretmek pozisyon kopyası
    // gerektirdiği için bu eleme uzun dosyalarda büyük fark yaratır.
    final target = _targetSquareOf(token);
    if (target != null) {
      for (final move in moves) {
        if (move.to.algebraic != target) continue;
        if (_matchesSan(move, wanted, moves)) return move.uci;
      }
    }

    for (final move in moves) {
      if (target != null && move.to.algebraic == target) continue;
      if (_matchesSan(move, wanted, moves)) return move.uci;
    }
    return _matchLooseSan(wanted, moves);
  }

  /// Gereğinden fazla ayrıntıyla yazılmış hamleyi eşler: "Nge7" (öteki at
  /// açmazda olduğu için yalın yazımı "Ne7"), "N1f3", uzun yazım
  /// ("Ng1f3", "Ng1-f3", "e2e4").
  ///
  /// Yukarıdaki eşleme metni harfi harfine karşılaştırıyor; böyle bir hamle
  /// atlanınca sıra kayıyor ve oyunun geri kalanı yanlış konumdan okunup
  /// bozuluyordu. Eski veritabanlarında ve elle yazılmış dosyalarda bu
  /// yazımlar var; PGN standardı okuyan tarafın kabul etmesini istiyor.
  /// Yalnızca **tek** bir yasal hamleye uyuyorsa kabul ediliyor.
  String? _matchLooseSan(String wanted, List<engine.ChessMove> moves) {
    final match = RegExp(
      r'^([KQRBN])?([a-h])?([1-8])?([a-h][1-8])(?:=?([QRBN]))?$',
    ).firstMatch(wanted);
    if (match == null) return null;
    const pieces = {
      'K': engine.PieceType.king,
      'Q': engine.PieceType.queen,
      'R': engine.PieceType.rook,
      'B': engine.PieceType.bishop,
      'N': engine.PieceType.knight,
    };
    final piece = pieces[match[1]] ?? engine.PieceType.pawn;
    final fromFile = match[2];
    final fromRank = match[3];
    final target = match[4]!;
    final promotion = pieces[match[5]];
    engine.ChessMove? found;
    for (final move in moves) {
      if (move.to.algebraic != target) continue;
      if (game.pieceAt(move.from)?.type != piece) continue;
      final from = move.from.algebraic;
      if (fromFile != null && from[0] != fromFile) continue;
      if (fromRank != null && from[1] != fromRank) continue;
      if (move.promotion != promotion) continue;
      if (found != null) return null;
      found = move;
    }
    return found?.uci;
  }

  /// Hamlenin SAN karşılığı aranan metinle aynı mı?
  ///
  /// `+` / `#` eki karşılaştırmada zaten atıldığı için üretilmez de: eki
  /// bulmak hamleyi bir kopya üzerinde oynamayı gerektirir ve uzun
  /// dosyalarda sürenin çoğunu bu alır.
  bool _matchesSan(
    engine.ChessMove move,
    String wanted,
    List<engine.ChessMove> legalMoves,
  ) {
    final san = game.sanFor(
      move,
      includeCheckSuffix: false,
      legalMoves: legalMoves,
    );
    return _normalizeSan(san) == wanted;
  }

  /// SAN metninden hedef kareyi ("Nxe5+!" -> "e5") okur; çıkaramazsa null.
  static String? _targetSquareOf(String token) {
    var text = token.replaceAll(RegExp(r'[+#!?]'), '');
    final promotion = text.indexOf('=');
    if (promotion >= 0) text = text.substring(0, promotion);
    // "e8Q" gibi eşitliksiz terfide son harf taşı gösterir, kareyi değil.
    if (text.length >= 3 && RegExp(r'[QRBNqrbn]$').hasMatch(text)) {
      text = text.substring(0, text.length - 1);
    }
    if (text.length < 2) return null;
    final square = text.substring(text.length - 2);
    return RegExp(r'^[a-h][1-8]$').hasMatch(square) ? square : null;
  }

  /// Karşılaştırmayı bozan süsleri atar: "Nxe5+!?" -> "Ne5".
  ///
  /// **Büyük/küçük harf korunur.** SAN'da harfin kasası anlam taşır: `b`
  /// b sütunundaki piyon, `B` fildir. Eskiden metin büyük harfe
  /// çevrilerek karşılaştırılıyordu; `bxc3` ile `Bxc3` aynı görünüyor ve
  /// ikisi de oynanabilir olduğunda listede önce gelen seçiliyordu.
  /// Pozisyon oradan sapınca oyunun geri kalanı da okunamıyordu —
  /// bildirilen bir oyunda yetmiş iki hamle böyle kaybolmuştu.
  ///
  /// Bunun bedeli, hamlelerini tümü büyük harfle yazan eski bir dosyanın
  /// artık okunamaması. Orası zaten çözülemez: `BXC3` gerçekten de iki
  /// hamleyi birden gösteriyor. Okunamayan hamle sayısı kullanıcıya
  /// bildiriliyor; sessizce yanlış taşı oynamaktan iyidir.
  static String _normalizeSan(String san) {
    final buffer = StringBuffer();
    for (final rune in san.runes) {
      final char = String.fromCharCode(rune);
      if (char == '+' ||
          char == '#' ||
          char == '!' ||
          char == '?' ||
          char == '-' ||
          char == 'x' ||
          char == 'X') {
        continue;
      }
      buffer.write(char == '0' ? 'O' : char);
    }

    final text = buffer.toString();

    // Rokta kasa anlam taşımıyor ve bazı dosyalar "o-o" yazıyor.
    final upper = text.toUpperCase();
    if (upper == 'OO' || upper == 'OOO') return upper;

    // Eşitliksiz terfi: "e8Q" / "exd8N". PGN standardı "=" ister ama
    // eski dosyalarda ve bazı üreticilerde bu biçim yaygın. Eskiden
    // eşleşmiyordu: hamle atlanıyor, konum sapıyor ve oyunun geri kalanı
    // da okunamıyordu.
    if (!text.contains('=')) {
      final bare = RegExp(r'^(.*[a-h][1-8])([QRBNqrbn])$').firstMatch(text);
      if (bare != null) {
        return '${bare.group(1)}=${bare.group(2)!.toUpperCase()}';
      }
    }

    // Terfi taşı da ayırt edici değil: "e8=q" ile "e8=Q" aynı hamle.
    final equals = text.indexOf('=');
    if (equals >= 0 && equals < text.length - 1) {
      return text.substring(0, equals + 1) +
          text.substring(equals + 1).toUpperCase();
    }
    return text;
  }

  // -------------------------------------------------------------------------
  // ÇOK OYUNLU DOSYALAR
  // -------------------------------------------------------------------------

  /// Bir dosya içindeki oyunları ayırır.
  ///
  /// Yeni bir oyun, hamleler görüldükten sonra gelen ilk başlık satırıyla
  /// ("[Event ...]") başlar. Başlıksız tek oyunlar da doğru çalışır.
  ///
  /// Başlıksız oyunlar art arda da gelebilir (yalnızca boş satırla
  /// ayrılmış): sonuçla ("1-0", "*") biten hamle satırından sonraki boş
  /// satır oyunu bitirir. Eskiden hepsi tek oyun sayılıyor, ikinci oyunun
  /// yasal görünen hamleleri birincinin sonuna ekleniyordu.
  static List<String> splitGames(String text) => _chunks(text).toList();

  // Yield one game at a time instead of allocating every line and game
  // string up front. Use consumed text length for large-file progress.
  static Iterable<String> _chunks(String text) sync* {
    var buffer = StringBuffer();
    var seenMoves = false;
    var endedWithResult = false;
    for (final line in LineSplitter.split(text)) {
      final trimmed = line.trim();
      if (trimmed.startsWith('%')) continue;
      final isTag = trimmed.startsWith('[') && trimmed.endsWith(']');
      if (seenMoves && (isTag || (trimmed.isEmpty && endedWithResult))) {
        yield buffer.toString().trim();
        buffer = StringBuffer();
        seenMoves = false;
        endedWithResult = false;
      }
      if (!isTag && trimmed.isNotEmpty) {
        seenMoves = true;
        endedWithResult = _endsWithResult.hasMatch(trimmed);
      }
      buffer.writeln(line);
    }
    final last = buffer.toString().trim();
    if (last.isNotEmpty) yield last;
  }

  /// Satırın sonunda oyun sonucu.
  static final RegExp _endsWithResult =
      RegExp(r'(^|\s)(1-0|0-1|1/2-1/2|\*)$');

  /// Dosyadaki tüm oyunları çözümler. Okunamayan oyunlar atlanır.
  ///
  /// Desteklenmeyen varyantlar (Chess960 vb.) alınmıyor; kaç tane
  /// olduklarını [onSkippedVariants] bildiriyor.
  static List<PgnGame> parseAll(
    String text, {
    void Function(int count)? onSkippedVariants,
  }) {
    final games = <PgnGame>[];
    var variants = 0;
    for (final chunk in splitGames(text)) {
      if (_isUnsupportedVariant(chunk)) {
        variants++;
        continue;
      }
      final game = _parseOne(chunk);
      if (game != null) games.add(game);
    }
    if (variants > 0) onSkippedVariants?.call(variants);
    return games;
  }

  /// Oyun standart satranç dışında bir varyant mı?
  ///
  /// Chess960'ta başlangıç dizilişi ve rok kuralları farklı: hamleler
  /// standart kurallarla okunamıyordu ve oyun hiç uyarı olmadan
  /// kayboluyordu (ya da daha kötüsü, rok atlanıp bambaşka bir parti
  /// olarak alınıyordu). Artık açıkça sayılıp bildiriliyor.
  static bool _isUnsupportedVariant(String chunk) {
    final match = RegExp(r'\[\s*Variant\s+"([^"]*)"\s*\]').firstMatch(chunk);
    if (match == null) return false;
    final variant = match.group(1)!.trim().toLowerCase();
    return variant.isNotEmpty &&
        variant != 'standard' &&
        variant != 'from position';
  }

  /// [parseAll] ile aynı işi yapar, ama arada olay döngüsüne dönerek
  /// arayüzün donmasını önler ve ilerlemeyi bildirir. Yüzlerce oyunluk
  /// dosyalarda bunu kullan.
  static const prefilterThreshold = 1024 * 1024;

  static Future<List<PgnGame>> parseAllAsync(
    String text, {
    void Function(int done, int total)? onProgress,
    void Function(int count)? onSkippedVariants,
    bool Function(PgnGame)? include,
  }) async {
    // Small files report games. For large files, report text consumed so
    // progress never needs a second pass or a full list of chunks.
    final large = text.length >= prefilterThreshold;
    final chunks = large ? _chunks(text) : splitGames(text);
    final total = large ? text.length : chunks.length;
    final games = <PgnGame>[];
    final clock = Stopwatch()..start();
    var variants = 0;
    var number = 0;
    var done = 0;
    for (final chunk in chunks) {
      number++;
      done += large ? chunk.length : 1;
      if (_isUnsupportedVariant(chunk)) {
        variants++;
      } else {
        final game = _parseOne(chunk, include:include, number:number);
        if (game != null) games.add(game);
      }
      if (clock.elapsedMilliseconds >= 12) {
        onProgress?.call(done,total);
        await Future<void>.delayed(Duration.zero);
        clock.reset();
      }
    }
    if(total>0) onProgress?.call(total,total);
    if (variants > 0) onSkippedVariants?.call(variants);
    return games;
  }

  static PgnGame? _parseOne(String chunk,{bool Function(PgnGame)? include, int? number}) {
    final parser = PgnParser();
    if (!parser.parse(chunk,include:include) || parser.moves.isEmpty) return null;
    return PgnGame(
      sourceNumber: number,
      headers: Map<String, String>.from(parser.headers),
      uciMoves: List<String>.from(parser.moves),
      variations: parser.variations,
      startFen: parser.startFen,
      result: parser.gameResult,
      skippedCount: parser.skippedTokens.length,
      fenRejected: parser.startFenRejected,
      unclosed: parser.unclosedAnnotation,
    );
  }

  // -------------------------------------------------------------------------
  // PGN ÜRETİMİ
  // -------------------------------------------------------------------------

  /// UCI hamle listesinden okunabilir bir PGN metni üretir.
  static String buildPgn({
    required List<String> uciMoves,
    List<List<String>> variations = const [],
    Map<String, String>? tags,
    String? startFen,
    String? result,
  }) {
    // Bozuk bir kayıttan gelen FEN burada da ekranı düşürüyordu:
    // `fromFen` FormatException atıyor ve "PGN kopyala" / dışa aktarma
    // yolunda kimse yakalamıyordu. Okunamayan konum yok sayılıyor.
    final validFen =
        startFen != null && engine.ChessGame.validateFen(startFen) == null
            ? startFen
            : null;
    final position = validFen != null
        ? engine.ChessGame.fromFen(validFen)
        : engine.ChessGame();

    final buffer = StringBuffer();
    final headerTags = <String, String>{
      'Event': tags?['Event'] ?? t('app.title'),
      'Site': tags?['Site'] ?? '-',
      'Date': tags?['Date'] ??
          DateTime.now()
              .toIso8601String()
              .substring(0, 10)
              .replaceAll('-', '.'),
      'Round': tags?['Round'] ?? '-',
      'White': tags?['White'] ?? '?',
      'Black': tags?['Black'] ?? '?',
      'Result': result ?? tags?['Result'] ?? '*',
    };
    if (validFen != null) {
      headerTags['SetUp'] = '1';
      headerTags['FEN'] = validFen;
    }
    if (tags != null) {
      for (final entry in tags.entries) {
        if (headerTags.containsKey(entry.key)) continue;
        // Başlangıç konumu yalnızca geçerli [startFen]'den yazılıyor:
        // içe alınırken reddedilmiş bir FEN başlıklarda kalmış olabilir,
        // onu yazmak hamlelerin ait olmadığı bir konum bildirirdi.
        if (entry.key == 'FEN' || entry.key == 'SetUp') continue;
        final value = entry.value.trim();
        if (value.isEmpty || value == '?' || value == '-') continue;
        headerTags[entry.key] = entry.value;
      }
    }
    headerTags.forEach((key, value) {
      buffer.writeln('[$key "${_escapeTag(value)}"]');
    });
    buffer.writeln();

    final parts = <String>[];
    // Group by next move, keeping the original game first. Repeat the
    // move number after a side line, including when Black moves next.
    void writeLine(engine.ChessGame board, List<List<String>> lines, int i) {
      var showNumber = true;
      while (lines.isNotEmpty && i < lines.first.length) {
        final uci = lines.first[i];
        final move = board.moveFromUci(uci);
        if (move == null) break;
        final san = board.sanFor(move);
        if (board.sideToMove == engine.Color.white) {
          parts.add('${board.fullmoveNumber}. $san');
        } else {
          parts.add(showNumber ? '${board.fullmoveNumber}... $san' : san);
        }
        showNumber = false;
        if (lines.length > 1) {
          final groups = <String, List<List<String>>>{};
          for (final line in lines) {
            if (i < line.length) (groups[line[i]] ??= []).add(line);
          }
          lines = groups.remove(uci)!;
          for (final group in groups.values) {
            final start = parts.length;
            writeLine(board.copy(), group, i);
            if (parts.length == start) continue;
            parts[start] = '(${parts[start]}';
            parts.last = '${parts.last})';
            showNumber = true;
          }
        }
        board.makeMove(move);
        i++;
      }
    }
    writeLine(position, [uciMoves, ...variations], 0);
    parts.add(result ?? '*');

    // Satırları 80 karaktere sığdır.
    var line = StringBuffer();
    for (final part in parts) {
      if (line.length + part.length + 1 > 80) {
        buffer.writeln(line.toString());
        line = StringBuffer();
      }
      if (line.isNotEmpty) line.write(' ');
      line.write(part);
    }
    if (line.isNotEmpty) buffer.writeln(line.toString());

    return buffer.toString();
  }

  /// PGN başlık değerindeki tırnak ve ters eğik çizgi.
  static String _escapeTag(String value) =>
      value.replaceAll('\\', r'\\').replaceAll('"', r'\"');
}

/// Bir PGN dosyasından okunmuş tek oyun.
class PgnGame {
  /// Original game number, unchanged by filtering.
  final int? sourceNumber;
  final Map<String, String> headers;
  final List<String> uciMoves;
  final List<List<String>> variations;
  final String? startFen;
  final String? result;

  /// Çözümlenemeyen hamle sayısı (0 değilse oyun eksik okunmuştur).
  final int skippedCount;

  /// Başlıktaki konum okunamadı; hamleler standart açılıştan oynandı.
  final bool fenRejected;

  /// Kapanmamış bir yorum ya da varyant yüzünden devamı okunamadı.
  final bool unclosed;

  /// Oyun olduğu gibi okunabildi mi?
  bool get isClean => skippedCount == 0 && !fenRejected && !unclosed;

  /// Oyun eksik okunduysa kullanıcıya söylenecek metin; temizse `null`.
  ///
  /// Çoklu içe aktarmada bunlar listede rozet olarak görünüyor. Tek
  /// oyunluk dosya ise doğrudan tahtaya gidiyordu ve hiçbiri
  /// söylenmiyordu; tahta ekranı artık bu metni gösteriyor.
  String? get warningText {
    final notes = <String>[
      if (skippedCount > 0) t('pgn.partial', {'count': skippedCount}),
      if (fenRejected) t('pgn.fenIgnored'),
      if (unclosed) t('pgn.unclosed'),
    ];
    return notes.isEmpty ? null : notes.join('  ·  ');
  }

  const PgnGame({
    this.sourceNumber,
    required this.headers,
    required this.uciMoves,
    this.variations = const [],
    this.startFen,
    this.result,
    this.skippedCount = 0,
    this.fenRejected = false,
    this.unclosed = false,
  });

  String get white => _headerOrUnknown('White');
  String get black => _headerOrUnknown('Black');

  String _headerOrUnknown(String key) {
    final value = headers[key]?.trim();
    if (value == null || value.isEmpty || value == '?' || value == '-') {
      return '?';
    }
    return value;
  }
  String get event => headers['Event'] ?? '';
  String get date {
    final value = headers['Date']?.trim() ?? '';
    return value.isEmpty || value.startsWith('?') ? headers['UTCDate'] ?? '' : value;
  }
  /// Beyazın oynadığı hamle sayısı; kural [countWhiteMoves] içinde.
  int get moveCount => countWhiteMoves(uciMoves.length, startFen);

  /// Listede gösterilecek ad: "Karpov - Kasparov".
  ///
  /// Çevrimiçi siteler Event alanına sıkça `?` yazar; onu oyun adı yapmıyoruz.
  String get title {
    if (white == '?' && black == '?') {
      final e = event.trim();
      if (e.isNotEmpty && e != '?' && e != '-') return e;
      return 'PGN';
    }
    return '$white - $black';
  }

  /// Ad altında gösterilen ayrıntı satırı.
  String get subtitle {
    final parts = <String>[];
    if (event.isNotEmpty && event != '?') parts.add(event);
    if (date.isNotEmpty && date != '?' && date != '????.??.??') parts.add(date);
    return parts.join(' · ');
  }
}
