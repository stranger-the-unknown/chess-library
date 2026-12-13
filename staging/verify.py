from pathlib import Path, PurePosixPath
import tarfile, zipfile
dist = Path("dist")
version = "Chess Library 10.15.1"
expected = {version + " " + suffix for suffix in ("Linux.tar.gz", "Windows.zip", "Kurulum.exe", "Android.apk")}
expected.add("chess-library-10.15.1.zip")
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
                assert 'version: 10.15.1+56' in z.read('chess-library-10.15.1/pubspec.yaml').decode()
    for name in names:
        path = PurePosixPath(name)
        assert not path.is_absolute() and '..' not in path.parts and chr(92) not in name, name
        assert path.name not in ('key.properties','.env','id_rsa','local.properties') and path.suffix not in ('.jks','.keystore'), name
    if not p.name.startswith('chess-library-'):
        for asset in ['maia/maia3-5m.bin'] + ['armies/' + a + '.webp' for a in ('modern','citadel','fantasy','ivory')]:
            assert any(n.endswith('flutter_assets/assets/'+asset) for n in names), asset
    for wav in Path('assets/sounds/wav').glob('3d-*.wav'):
        for src in (wav, wav.parent.parent / (wav.stem + '.mp3')):
            match = [n for n in names if n.endswith('/' + src.as_posix())]
            assert len(match)==1, (p, src, match)
            if p.suffix == '.apk' and src.suffix == '.wav':
                with zipfile.ZipFile(p) as z:
                    assert z.getinfo(match[0]).compress_type == zipfile.ZIP_STORED
assert len(list(Path('assets/sounds/wav').glob('3d-*.wav')))==32
