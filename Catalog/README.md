# Catalog updates

The update ZIP contains `catalog.json` and `bins/<item-id>.bin`. Each BIN filename uses the lowercase hexadecimal ID stored inside the BIN. `catalog.json` carries the schema version, catalog version, localized titles and descriptions, and the associations between items and games. Keep existing IDs and increment `catalogVersion` with each release.

Build a distributable archive from the manifest and a ZIP containing the original BIN files.

```sh
python3 Catalog/build.py Catalog/catalog.json /path/to/source.zip /path/to/catalog.zip
```

The app accepts the archive from Files or over HTTPS. Enter a direct ZIP URL or host it as `catalog.zip` under the supplied server address. The built-in copy is at `amiibolinkcontroller/Data/Catalog/catalog.zip`.
