import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart' as pdfx;

import 'book.dart';

/// Reader appearance. Applied as a colour filter over the rendered PDF.
enum ReaderMode { light, night, sepia }

/// Keeps the library on disk (books.json) and copies imported PDFs into
/// the app's private storage so they keep working if the original moves.
class LibraryStore extends ChangeNotifier {
  final List<Book> _books = [];
  ReaderMode _mode = ReaderMode.light;
  late Directory _root;
  late File _indexFile;
  bool loaded = false;

  List<Book> get books => List.unmodifiable(_books);
  ReaderMode get mode => _mode;

  Future<void> load() async {
    final docs = await getApplicationDocumentsDirectory();
    _root = Directory('${docs.path}/library');
    await _root.create(recursive: true);
    _indexFile = File('${_root.path}/books.json');
    if (await _indexFile.exists()) {
      try {
        final data = jsonDecode(await _indexFile.readAsString())
            as Map<String, dynamic>;
        final modeIdx = (data['readerMode'] as num?)?.toInt() ?? 0;
        _mode = ReaderMode.values[modeIdx.clamp(0, ReaderMode.values.length - 1)];
        for (final b in (data['books'] as List? ?? const [])) {
          final book = Book.fromJson(b as Map<String, dynamic>);
          if (await File(book.filePath).exists()) _books.add(book);
        }
      } catch (e) {
        debugPrint('Could not read library index: $e');
      }
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    final data = {
      'readerMode': _mode.index,
      'books': _books.map((b) => b.toJson()).toList(),
    };
    await _indexFile.writeAsString(jsonEncode(data));
  }

  Future<void> setMode(ReaderMode m) async {
    _mode = m;
    notifyListeners();
    await _save();
  }

  /// Lets the user pick one or more PDFs and adds them to the library.
  /// Returns the number of books added.
  Future<int> importPdfs() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      allowMultiple: true,
    );
    if (result == null) return 0;

    var added = 0;
    for (final f in result.files) {
      final srcPath = f.path;
      if (srcPath == null) continue;
      try {
        final id = DateTime.now().microsecondsSinceEpoch.toString();
        final dest = '${_root.path}/$id.pdf';
        await File(srcPath).copy(dest);

        final book = Book(
          id: id,
          title: _cleanTitle(f.name),
          filePath: dest,
        );
        await _buildCoverAndMeta(book);
        _books.add(book);
        added++;
      } catch (e) {
        debugPrint('Import failed for ${f.name}: $e');
      }
    }
    if (added > 0) {
      notifyListeners();
      await _save();
    }
    return added;
  }

  String _cleanTitle(String fileName) {
    final noExt = fileName.replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '');
    return noExt.replaceAll(RegExp(r'[_]+'), ' ').trim();
  }

  Future<void> _buildCoverAndMeta(Book book) async {
    pdfx.PdfDocument? doc;
    try {
      doc = await pdfx.PdfDocument.openFile(book.filePath);
      book.pageCount = doc.pagesCount;
      final page = await doc.getPage(1);
      try {
        final img = await page.render(
          width: page.width * 2,
          height: page.height * 2,
          format: pdfx.PdfPageImageFormat.jpeg,
          quality: 80,
          backgroundColor: '#FFFFFF',
        );
        if (img != null) {
          final coverFile = File('${_root.path}/${book.id}.jpg');
          await coverFile.writeAsBytes(img.bytes);
          book.coverPath = coverFile.path;
        }
      } finally {
        await page.close();
      }
    } catch (e) {
      debugPrint('Cover generation failed: $e');
    } finally {
      await doc?.close();
    }
  }

  /// Persist changes made to a book (last page, bookmarks, title...).
  Future<void> update(Book book) async {
    notifyListeners();
    await _save();
  }

  Future<void> remove(Book book) async {
    _books.removeWhere((b) => b.id == book.id);
    notifyListeners();
    for (final p in [book.filePath, book.coverPath]) {
      if (p == null) continue;
      try {
        final f = File(p);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    await _save();
  }
}
