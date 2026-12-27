"""배포 ZIP, Git에 공개할 자료, 선택한 Release .app의 범위를 검사한다."""

import argparse
import json
from pathlib import Path
import subprocess
import zipfile


ROOT = Path(__file__).resolve().parents[1]
CATALOGUE = ROOT / 'TagCabin_Data.zip'
PRIVATE = ('Distribution/Review/Video/', 'Distribution/Packages/', 'Reference/')
VIDEO = {'.mov', '.mp4', '.m4v'}
SOURCE_ONLY = VIDEO | {'.zip', '.bin', '.blend', '.glb', '.fig', '.psd', '.pxd', '.heic', '.patch'}


def require(ok, reason):
    if not ok:
        raise SystemExit(reason)


def verify_catalogue():
    with zipfile.ZipFile(CATALOGUE) as archive:
        names = set(archive.namelist())
        require(len(names) == len(archive.infolist()), 'ZIP 안에 중복 경로가 있습니다.')
        require(archive.testzip() is None, 'ZIP의 체크섬이 일치하지 않습니다.')
        raw = archive.read('catalog.json')
        require(raw == (ROOT / 'Catalog/catalog.json').read_bytes(), '배포본과 원본 JSON이 다릅니다.')
        doc = json.loads(raw)
        items = {item['id'] for item in doc['items']}
        folders = {game['id'] for game in doc['games']}
        bins = {name for name in names if name.endswith('.bin')}
        require(bins == {f'bins/{item}.bin' for item in items}, 'BIN 구성이 명세와 다릅니다.')
        for entry in doc['entries']:
            require(entry['itemId'] in items and entry['gameId'] in folders, entry['id'])
        for name in bins:
            data = archive.read(name)
            require(len(data) in (532, 540, 572) and data[84:92].hex() == Path(name).stem, name)
        photos = sum(name.startswith('images/') and not name.endswith('/') for name in names)
        print(f"버전 {doc['catalogVersion']} · 폴더 {len(folders)} · BIN {len(bins)} · 사진 {photos}")
    readme = (ROOT / 'README.md').read_text()
    require('/main/' + CATALOGUE.name in readme, 'README의 다운로드 주소를 확인하세요.')
    require(not (ROOT / 'TagCabin Data.zip').exists(), '이전 이름의 ZIP이 남았습니다.')


def verify_tracking():
    # Git이 이미 추적하는 파일은 .gitignore만으로 보호되지 않으므로 인덱스도 확인한다.
    paths = subprocess.check_output(['git', 'ls-files', '-z'], cwd=ROOT).decode().split('\0')
    for name in paths:
        if not name:
            continue
        file = Path(name)
        require(not name.startswith(PRIVATE) and file.suffix.lower() not in VIDEO, name)
        require(file.name != 'TagCabin App Review.zip', name)
        if file.suffix.lower() == '.zip':
            with zipfile.ZipFile(ROOT / file) as archive:
                require(all(Path(n).suffix.lower() not in VIDEO for n in archive.namelist()), name)
    for sample in ('Distribution/Review/Video/sample.MOV', 'Distribution/Review/TagCabin App Review.zip'):
        subprocess.run(['git', 'check-ignore', '-q', sample], cwd=ROOT, check=True)
    # 프레임, 촬영 원본과 미리보기를 제외하고 같은 기기·언어의 제출본과 편집본을 대조한다.
    store = ROOT / 'Distribution/AppStore'
    images = {p.parent.parent / p.stem for p in store.glob('*/*/제출용 PNG/*.png')}
    sources = {p.parent.parent / p.stem for p in store.glob('*/*/Pixelmator Pro/*.pxd')}
    require(images or sources, 'App Store 제출 자료를 찾을 수 없습니다.')
    require(images == sources, f'제출본 또는 편집본 누락 {sorted(images ^ sources)}')
    print(f'비공개 자료 제외 확인 · 제출용 PNG {len(images)} · Pixelmator Pro 원본 {len(sources)}')


def verify_bundle(app):
    require(app.is_dir() and app.suffix == '.app' and (app / 'Info.plist').is_file(), '앱 경로를 확인하세요.')
    # Xcode가 리소스 폴더를 평탄화할 수 있으므로 이름 외에 동일한 원본 바이트도 대조한다.
    sources = {}
    for folder in ('Design', 'Distribution', 'Catalog'):
        for path in (ROOT / folder).rglob('*'):
            if path.is_file() and path.suffix.lower() not in VIDEO and path.name != '.DS_Store':
                sources.setdefault(path.stat().st_size, []).append(path)
    frames = 0
    for file in app.rglob('*'):
        if not file.is_file():
            continue
        ext = file.suffix.lower()
        require(ext not in SOURCE_ONLY and file.name.lower() not in {'catalog.json', 'photo-sources.json'}, file)
        require(not set(file.relative_to(app).parts) & {'Distribution', 'Design', 'Docs', 'Reference'}, file)
        for source in sources.get(file.stat().st_size, []):
            require(file.read_bytes() != source.read_bytes(), f'앱에 원본 자료가 포함됨 {source}')
        frames += ext == '.webp'
    expected = len(list((ROOT / 'amiibolinkcontroller/Resources/Turntable').rglob('*.webp')))
    require(frames == expected and frames > 0, f'회전 이미지 수를 확인하세요. {frames} / {expected}')
    print(f'앱 번들 검사 통과 · 회전 이미지 {frames}장')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--app', type=Path, help='검사할 Release .app 경로')
    args = parser.parse_args()
    verify_catalogue()
    verify_tracking()
    if args.app:
        verify_bundle(args.app)
