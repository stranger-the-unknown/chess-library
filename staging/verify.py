from pathlib import Path, PurePosixPath
import tarfile, zipfile
dist = Path("dist")
version = "Chess Library 11.7.0"
expected = {version + " " + suffix for suffix in ("Linux.tar.gz", "Windows.zip", "Kurulum.exe", "Android.apk")}
expected.add("chess-library-11.7.0.zip")
assert {p.name for p in dist.iterdir()} == expected
for p in dist.iterdir():
    print(p.name, p.stat().st_size)
    assert p.is_file() and not p.is_symlink()
    if p.name.endswith(".exe"):
        assert p.stat().st_size > 70_000_000
        with p.open('rb') as f:
            assert f.read(2) == b'MZ'
        continue
    if p.name.endswith(".tar.gz"):
        with tarfile.open(p) as t:
            names = t.getnames()
            assert version + '/chess_library' in names
            assert version + '/stockfish' in names
    else:
        with zipfile.ZipFile(p) as z:
            assert not z.testzip()
            names = z.namelist()
            if "Windows" in p.name:
                assert version + "/ChessLibrary.exe" in names
                assert version + "/stockfish.exe" in names
            elif p.suffix == '.apk':
                for abi in ('arm64-v8a','armeabi-v7a','x86_64'):
                    assert f'lib/{abi}/libstockfish.so' in names
                    assert f'lib/{abi}/libapp.so' in names
            else:
                assert 'version: 11.7.0+64' in z.read('chess-library-11.7.0/pubspec.yaml').decode()
                for document in ('ROADMAP.md','lib/widgets/active_pieces.dart','lib/widgets/engine_robot.dart','lib/models/playlist_filters.dart','test/v113_test.dart','test/v114_test.dart','lib/models/analysis_lines.dart','test/v115_test.dart','test/v116_test.dart','test/v117_test.dart','lib/services/phone_book_store.dart','lib/services/study_draft.dart','lib/widgets/book_reference.dart','lib/widgets/engine_strength_sheet.dart','lib/widgets/piece_widget.dart','lib/models/pgn_parser.dart','lib/widgets/keyboard_recovery.dart','test/play_layout_test.dart','test/book_reading_test.dart','lib/screens/book_reader.dart','lib/models/study_book.dart','lib/services/book_store.dart','Kitap-Istegi-11.3.txt','examples/books/f7_tr.json','examples/books/f7_en.json'):
                    assert 'chess-library-11.7.0/' + document in names
    for name in names:
        path = PurePosixPath(name)
        assert not path.is_absolute() and '..' not in path.parts and chr(92) not in name, name
        assert path.name not in ('key.properties','.env','id_rsa','local.properties') and path.suffix not in ('.jks','.keystore'), name
    if not p.name.startswith('chess-library-'):
        assert not any('/books/' in n or n.endswith(('f7_tr.json','f7_en.json','Kitap-Istegi-11.3.txt')) for n in names)
        for asset in ['maia/maia3-5m.bin'] + ['armies/' + a + '.webp' for a in ('modern','citadel','fantasy','ivory')]:
            assert any(n.endswith('flutter_assets/assets/'+asset) for n in names), asset
    for wav in Path('assets/sounds/wav').glob('3d-*.wav'):
        for src in (wav, wav.parent.parent / (wav.stem + '.mp3')):
            match = [n for n in names if n.endswith('/' + src.as_posix())]
            assert len(match)==1, (p, src, match)
            if p.suffix == '.apk' and src.suffix == '.wav':
                with zipfile.ZipFile(p) as z:
                    assert z.getinfo(match[0]).compress_type == zipfile.ZIP_STORED

    if p.name.endswith('.tar.gz'):
        with tarfile.open(p) as t:
            for src in list(Path('assets/sounds/wav').glob('3d-*.wav')) + list(Path('assets/sounds').glob('3d-*.mp3')) + list(Path('assets/armies').glob('*.webp')):
                name, = [n for n in names if n.endswith('/' + src.as_posix())]
                assert t.extractfile(name).read() == src.read_bytes(), name
    else:
        with zipfile.ZipFile(p) as z:
            for src in list(Path('assets/sounds/wav').glob('3d-*.wav')) + list(Path('assets/sounds').glob('3d-*.mp3')) + list(Path('assets/armies').glob('*.webp')):
                name, = [n for n in names if n.endswith('/' + src.as_posix())]
                assert z.read(name) == src.read_bytes(), name

assert len(list(Path('assets/sounds/wav').glob('3d-*.wav')))==35

