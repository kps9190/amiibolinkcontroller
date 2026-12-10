# Catalog updates

The update ZIP contains `catalog.json` and `bins/<item-id>.bin`. Each BIN filename uses the lowercase hexadecimal ID stored inside the BIN. `catalog.json` carries the schema version, catalog version, localized titles and descriptions, and the associations between items and games. Keep existing IDs and increment `catalogVersion` with each release.

Build a distributable archive from the manifest and a ZIP containing the original BIN files.

```sh
python3 Catalog/build.py Catalog/catalog.json /path/to/source.zip /path/to/catalog.zip
```

The app accepts the archive from Files or over HTTPS. Enter a direct ZIP URL or host it as `catalog.zip` under the supplied server address. The built-in copy is at `amiibolinkcontroller/Data/Catalog/catalog.zip`.

Photos are optional. Place JPEG, PNG, or WebP images under `games/<game-id>.<ext>` and `items/<item-id>.<ext>` inside an image directory. Use the manifest's `id` for the filename. Each image must be a single frame, at most 1024 × 1024 pixels, and no larger than 256 KiB. The archive and its catalog contents each have a 16 MiB limit.

```sh
python3 Catalog/build.py Catalog/catalog.json /path/to/source.zip /path/to/catalog.zip --images /path/to/images
```

The builder adds the photos under `images/games/` and `images/items/`. Increment `catalogVersion` for a separately distributed photo update so it can be installed over the bundled catalog.
