# Paribarik Brikkho (পারিবারিক বৃক্ষ)

A Flutter app for families in Bangladesh to keep their family tree together, on phones, on Windows and in a browser. The interface is in Bangla, and it works out what each relative is called: চাচা, মামি, ভাগ্নে, বেয়াই.

One person starts the tree. The others sign in with their own mobile number and join it with a code.

**Backend:** [polashmahmud/core-api](https://github.com/polashmahmud/core-api) (Laravel). The app needs it for sign-in, sync, sharing and photos.

## Features

- A tree around one person at a time: parents, spouses, children, brothers and sisters. Tap anyone to move there
- Kinship words from your own place in the tree, or through anyone else's eyes
- Half brothers and sisters, more than one marriage, brothers and sisters by bond (ধর্ম ভাই-বোন), and parents whose names are not known yet
- Photo, dates, phone numbers, emails, social accounts, address, job, blood group and notes for each person
- Dates as you know them: the full date, only the day and month, only the year, or nothing
- On a phone, fills in a relative's details from your contacts
- A list to search by name, kinship word or number
- Upcoming birthdays and death anniversaries, with notifications on the day
- Wish and remembrance cards in four shapes, to share or save as a picture
- One tree for the whole family: the owner decides who may edit and who may only look
- Save the whole tree, photos included, to a file, and bring such a file in from another account or from the family app
- Undo after adding, changing or deleting someone
- Works offline and syncs when back online
- Sign-in with a mobile number and a 6-digit PIN

## Sharing a tree

The owner makes a code under **সেটিং → কারা আছেন** and sends it. Whoever signs in and enters it sees the whole tree, and can only look until the owner lets them edit.

An account works in one tree at a time. Someone who joins another tree gets their own back when they leave. Removing a member also changes the code.

## On Windows

| Input | Action |
|---|---|
| `Ctrl+1` to `Ctrl+4` | Tree, list, days, settings |
| `Ctrl+N` | New relative of the person in the middle |
| `Ctrl+F` | Search the list |
| `F5` | Sync now |
| `Enter` | Press the main button of a form |
| `Esc` | Close a form or go back |

In a browser only `Ctrl+F`, `Enter` and `Esc` work; the others belong to the browser. A browser also has no notifications, and the app is open in one tab at a time.

## Getting started

You need Flutter with Dart 3.13.5 or newer. To build for Windows you also need Visual Studio with the **Desktop development with C++** workload, including **C++ ATL**.

1. Start the backend by following the [core-api README](https://github.com/polashmahmud/core-api#getting-started).

2. Add the font. The app uses Li Ador Noirrit by [Lipighor](https://lipighor.com), whose licence does not allow redistribution, so it is not in this repository. **The build fails without it.** Download it and save the regular and bold Unicode files as:

   ```
   assets/fonts/LiAdorNoirrit-Regular.ttf
   assets/fonts/LiAdorNoirrit-Bold.ttf
   ```

   To use another Bangla font, save its files under the same names.

3. Run the app:

   ```bash
   flutter pub get
   flutter run              # a phone or emulator
   flutter run -d windows   # Windows
   flutter run -d chrome    # a browser
   ```

Debug builds use `http://10.0.2.2:8000` on the Android emulator and `http://127.0.0.1:8000` on Windows and in a browser. On a real phone, pass your computer's address:

```bash
flutter run --dart-define=API_URL=http://192.168.0.10:8000
```

Run the tests with `flutter test`.

## Release builds

`API_URL` is required and must use HTTPS, because the PIN and the family's details are sent to it.

```bash
flutter build appbundle --dart-define=API_URL=https://api.example.com
flutter build windows --dart-define=API_URL=https://api.example.com
flutter build web --no-web-resources-cdn --dart-define=API_URL=https://api.example.com
```

**Android:** to sign with your own key, put `upload.jks` and `key.properties` in `android/` (both are ignored by git). Without them the build is signed with the debug key, which Google Play does not accept.

```properties
storeFile=upload.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

**Windows:** copy or zip the whole `build/windows/x64/runner/Release` folder, not just the `.exe`. The build is not signed, so SmartScreen may warn when it is first opened.

**Web:** upload everything in `build/web` to any static host that serves HTTPS. After upgrading `sqflite_common_ffi_web`, make `web/sqlite3.wasm` and `web/sqflite_sw.js` again with `dart run sqflite_common_ffi_web:setup --force`.

## Project layout

| Path | Contents |
|---|---|
| `lib/util/kinship.dart` | Works out every kinship word from parents and marriages |
| `lib/util/tree_edit.dart` | Changes to the tree: linking, unlinking and deleting people |
| `lib/util/tree_file.dart` | The format a tree is saved to a file in, and how a file is merged into a tree |
| `lib/util/occasion_wish.dart` | The words on the cards |
| `lib/data` | API client, local database, session, photos and the synced `Store` |
| `lib/nav.dart` | Who is in the middle of the tree, and whose eyes it is seen through |
| `lib/screens`, `lib/sheets` | Pages and forms, shared by phones and Windows |
| `lib/platform.dart` | `isDesktop`, which the pages use to choose their layout |
| `test/support` | A small core-api in memory, and a driver that uses the app in tests |

## Privacy

Everyone in a tree can see all of it, including phone numbers and photos. A member's own mobile number is shown only to the tree's owner. Data goes to the backend you configure and to no other service. It is not encrypted there, so whoever runs it can read it. The copies on Windows and in a browser are not encrypted either; logging out deletes them.

A tree saved to a file is not encrypted: whoever gets the file can read everything in it, phone numbers and photos included.

Contacts are read only when you ask for it, and stay on the phone until you save the person.

## License

[MIT](LICENSE). Li Ador Noirrit is not covered and has its own licence from Lipighor.
