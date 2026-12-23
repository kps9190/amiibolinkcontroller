import argparse
import json
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo


def main():
    parser = argparse.ArgumentParser(description="Build a catalogue update ZIP.")
    parser.add_argument("manifest", type=Path)
    parser.add_argument("source_zip", type=Path)
    parser.add_argument("output_zip", type=Path)
    parser.add_argument("--images", type=Path, help="Folder containing optional games/ and items/ images.")
    args = parser.parse_args()

    manifest = args.manifest.read_bytes()
    catalog = json.loads(manifest)
    item_ids = {item["id"] for item in catalog["items"]}
    game_ids = {game["id"] for game in catalog["games"]}
    binaries = {}
    with ZipFile(args.source_zip) as source:
        for entry in source.infolist():
            if entry.filename.startswith("__MACOSX/") or not entry.filename.lower().endswith(".bin"):
                continue
            if entry.file_size not in (532, 540, 572):
                raise ValueError(f"Unsupported BIN size: {entry.filename}")
            data = source.read(entry)
            identifier = data[0x54:0x5c].hex()
            if identifier not in item_ids:
                raise ValueError(f"Item {identifier} is missing from the manifest: {entry.filename}")
            if identifier in binaries and binaries[identifier] != data:
                raise ValueError(f"Conflicting BIN files for item {identifier}")
            binaries[identifier] = data
    if not binaries:
        raise ValueError("The source ZIP contains no BIN files.")

    images = {}
    if args.images:
        if not args.images.is_dir():
            raise ValueError("The image folder does not exist.")
        for kind, ids in (("games", game_ids), ("items", item_ids)):
            seen = set()
            for path in sorted((args.images / kind).glob("*")):
                if path.name.startswith("."):
                    continue
                suffix = path.suffix.lower()
                if suffix not in (".jpg", ".jpeg", ".png", ".webp") or not path.is_file():
                    raise ValueError(f"Unsupported image: {path}")
                if path.stem not in ids or path.stem in seen:
                    raise ValueError(f"Unknown or duplicate image ID: {path}")
                data = path.read_bytes()
                if not 0 < len(data) <= 256 * 1024:
                    raise ValueError(f"Unsupported image size: {path}")
                images[f"images/{kind}/{path.stem}{suffix}"] = data
                seen.add(path.stem)

    total_size = len(manifest) + sum(map(len, binaries.values())) + sum(map(len, images.values()))
    if total_size > 16 * 1024 * 1024:
        raise ValueError("Catalog contents exceed the app's 16 MiB limit.")

    with ZipFile(args.output_zip, "w") as output:
        output.writestr(ZipInfo("catalog.json"), manifest, ZIP_DEFLATED)
        for identifier, data in sorted(binaries.items()):
            output.writestr(ZipInfo(f"bins/{identifier}.bin"), data, ZIP_DEFLATED)
        for path, data in sorted(images.items()):
            output.writestr(ZipInfo(path), data, ZIP_DEFLATED)
    print(f"Packaged {len(binaries)} BIN files and {len(images)} images."
          f" {len(item_ids - binaries.keys())} items have no BIN.")


if __name__ == "__main__":
    main()
