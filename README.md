# Bookshelf - personal PDF reader (Flutter, Android)

Import PDFs from your phone, read them in the app.

## Features
- Library shelf with first-page covers, reading progress bar, search, sort, rename, remove
- Imports one or many PDFs; each is copied into the app's private storage
- Resumes at the last page you read in each book
- Bookmarks (per page) with a list to jump back
- Highlights (4 colours) - written into the app's own copy of the PDF, so they persist
- In-book text search with next/previous
- Table of contents (if the PDF has one), go-to-page
- Day / Night / Sepia reading modes (remembered)

## Build
All Dart files sit directly in `lib/` (no subfolders). Keep them there when uploading. Android files are generated.

Local:
    flutter create . --platforms=android --org com.santosh --project-name pdf_reader
    flutter pub get
    flutter analyze
    flutter run            # or: flutter build apk --release

Codemagic: push to a repo, add it, and use the included `codemagic.yaml`
(it runs `flutter create` on first build and produces a debug APK).

## Notes
- NOT compiled or run where it was written (no Flutter SDK available). Run `flutter analyze`
  first and expect to fix a few small API/version issues.
- `syncfusion_flutter_pdfviewer` is under Syncfusion's Community License (free for
  individuals / small companies under their stated limits) or a commercial licence.
  Confirm you qualify before distributing. If you need a fully open-source stack, the
  alternative is `pdfrx` (MIT), but its text-selection/highlight API differs.
- Highlights modify the stored copy of the PDF, not your original file.
- Scanned (image-only) PDFs have no selectable text, so they can't be highlighted or searched.
- Newer Flutter versions may need `compileSdk`/`minSdk` bumps if a plugin complains; pdfx needs minSdk 21+.
