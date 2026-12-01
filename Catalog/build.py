import argparse
import json
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo


def main():
    parser = argparse.ArgumentParser(description="Build a catalog update ZIP.")
    parser.add_argument("manifest", type=Path)
    parser.add_argument("source_zip", type=Path)
    parser.add_argument("output_zip", type=Path)
    args = parser.parse_args()

    manifest = args.manifest.read_bytes()
    item_ids = {item["id"] for item in json.loads(manifest)["items"]}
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

    with ZipFile(args.output_zip, "w") as output:
        output.writestr(ZipInfo("catalog.json"), manifest, ZIP_DEFLATED)
        for identifier, data in sorted(binaries.items()):
            output.writestr(ZipInfo(f"bins/{identifier}.bin"), data, ZIP_DEFLATED)
    print(f"Packaged {len(binaries)} BIN files. {len(item_ids - binaries.keys())} items have no BIN.")


if __name__ == "__main__":
    main()
