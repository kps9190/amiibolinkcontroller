# TagCabin user guide

[한국어](UserGuide.md) · [Project overview](../README.md)

Your library is empty when you first install TagCabin. You can organise, search, import and export your files without connecting a device. Wireless transfer requires a compatible Bluetooth device such as AmiLoop or AmiiboLink.

## Create your first item

1. Tap **Continue Without Connecting**. You can also choose **Connect** if you want to write to a device straight away.
2. In **List**, tap **+**, enter a folder name and create the folder. A description and a photo are optional.
3. Open the folder and tap **+**. Enter a name, tap **Choose BIN File** and select a non-empty `.bin` file you own. You can add a description and a photo.
4. Tap **Add** and check that the item appears in the folder. To bring in several items together, use a ZIP as described below.

Open **Settings → Start-up Screen** to choose the first tab after the connection screen. The default is **List**. The **How to Use** guide is available from both the connection screen and Settings.

## Find and organise items

| Action | How it works |
| --- | --- |
| Search the library | Tap the magnifying glass in List to search folders and items by name. Search excludes descriptions and extra folder details. |
| Search favourites | In Favourites, tap the magnifying glass to search only the names of starred items. |
| Add or remove a star | Swipe right on an item and tap the star. Only individual items can be starred. |
| Group favourites | Tap the view button at the top to switch between a single list and folders. |
| Edit or move an item | Swipe left and tap the pencil. Choose a folder, change the name, description or photo, or tap **Change BIN File**. Tap **Save**. |
| Remove a favourite | Swipe left in Favourites and tap the bin. This removes the star and keeps the item. |
| Delete an item | Open its folder in List, swipe left, tap the bin and confirm. |

Several folders can share a BIN file. Deleting one entry keeps the file if another folder still uses it. Export a backup before replacing a shared BIN.

On a split screen, select a folder in one pane to see its contents in the other. If a tab icon appears beside the search field, press and hold it, slide to the icon you want and release. Selecting Settings closes search.

## Write to a device

1. Enable Bluetooth and allow TagCabin to use it. Keep the device nearby.
2. Tap **Connect** at launch or **Settings → Connect Device**. If several devices appear, check the identifier before choosing one.
3. Find the item in List or Favourites and tap **Write**. If you have not connected yet, select a device when prompted. Writing continues once the connection is ready.
4. Wait for **Write Complete** and check the item name. Avoid pressing the device button or disconnecting during transfer. You can check the result with a separate reader.

**Current Mode** and **Current Data** reflect the last successful setting and transfer recorded by this app for that device. Changes made with the device button or another app may not appear. A dash can indicate that firmware information or a previous record is unavailable.

**Reset Device** changes the connected device. For AmiLoop, TagCabin writes a blank tag before sending the reset command. Keep the original BIN if you need to write it again. Your folders and backups remain available.

## Import, update and back up

- **Catalogue** — save [TagCabin_Data.zip](../TagCabin_Data.zip) to Files. Open **Settings → Update Data → Choose ZIP File** and select the ZIP without extracting it. Only a newer catalogue replaces an installed version. Your own items and edits are retained.
- **Server** — in **Settings → Update Data**, paste a trusted direct HTTPS download link into **Server Address** and tap **Download from Server**. The [project overview](../README.md) includes the direct link.
- **Backup** — open **Settings → Export Data** and choose a location in Files. `TagCabin Export.zip` includes the current library, imported items, empty folders, favourites, descriptions, photos and BIN files. It excludes deleted entries and connection history. Check the contents before sharing a backup.
- **Restore** — choose your exported ZIP under **Update Data → Choose ZIP File**. The backup merges with your library. Existing local entries and edits take priority. When moving to another phone, check folders, favourites and a sample item before deleting the original backup.

### Reset the catalogue

1. To keep a copy, use **Settings → Export Data** and check that the ZIP is in Files.
2. Choose **Settings → Reset Catalogue**. **Reset Device** is a separate action that affects the connected device.
3. Choose **Cancel** to leave everything as it is. **Delete All** permanently clears imported and personal folders, entries, BIN files, photos, favourites, edits, deletion records and the installed catalogue version.
4. Create a new folder or open **Update Data** to import a ZIP. You can install the same catalogue version or an earlier one again.

Your connected device, its contents, app preferences and backups in Files are unaffected. Routine updates do not require a reset.

## Troubleshooting

| Problem | Check |
| --- | --- |
| Add is unavailable | Enter a name and select a non-empty BIN up to 64 KiB. |
| The catalogue is already up to date | Version 1 cannot replace a higher test version such as 8. Keep your backup and test version 1 in an empty test library. |
| The ZIP cannot be read | Check that the download finished. Choose the original archive. Old development backups containing only `data.json` are unsupported. |
| The connection times out | Check power and Bluetooth permissions. Disconnect other apps and search again. If the alert suggests resetting a device with a centre button, hold it for at least five seconds before retrying. |
| A reader shows the previous item | Check the name in the completion message. Remove the device from the reader and scan again. Compare the contents of the selected BIN with what the reader reports. A serial number alone may be inconclusive. |
