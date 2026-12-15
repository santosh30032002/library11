import 'dart:io';

import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import 'book.dart';
import 'library_store.dart';

// Colour matrices applied over the rendered page.
const ColorFilter _identity = ColorFilter.matrix(<double>[
  1, 0, 0, 0, 0, //
  0, 1, 0, 0, 0, //
  0, 0, 1, 0, 0, //
  0, 0, 0, 1, 0, //
]);

// Inverts colours: white page -> black, black text -> white.
const ColorFilter _night = ColorFilter.matrix(<double>[
  -0.9, 0, 0, 0, 235, //
  0, -0.9, 0, 0, 235, //
  0, 0, -0.9, 0, 235, //
  0, 0, 0, 1, 0, //
]);

// Warm, low-contrast paper tone.
const ColorFilter _sepia = ColorFilter.matrix(<double>[
  0.393, 0.769, 0.189, 0, 0, //
  0.349, 0.686, 0.168, 0, 0, //
  0.272, 0.534, 0.131, 0, 0, //
  0, 0, 0, 1, 0, //
]);

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({super.key, required this.book, required this.store});
  final Book book;
  final LibraryStore store;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  final PdfViewerController _controller = PdfViewerController();
  final GlobalKey<SfPdfViewerState> _viewerKey = GlobalKey();
  final TextEditingController _searchField = TextEditingController();

  PdfTextSearchResult _searchResult = PdfTextSearchResult();
  bool _searching = false;
  bool _hasSelection = false;
  bool _loaded = false;
  Object? _loadError;
  int _currentPage = 1;
  Color _highlightColor = const Color(0xFFFFEB3B);

  Book get book => widget.book;

  @override
  void initState() {
    super.initState();
    _currentPage = book.lastPage < 1 ? 1 : book.lastPage;
    widget.store.addListener(_onStore);
  }

  void _onStore() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.store.removeListener(_onStore);
    _searchResult.removeListener(_onSearch);
    _searchField.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onSearch() {
    if (mounted) setState(() {});
  }

  ColorFilter get _filter => switch (widget.store.mode) {
        ReaderMode.light => _identity,
        ReaderMode.night => _night,
        ReaderMode.sepia => _sepia,
      };

  Color get _surround => switch (widget.store.mode) {
        ReaderMode.light => const Color(0xFFE0E0E0),
        ReaderMode.night => const Color(0xFF121212),
        ReaderMode.sepia => const Color(0xFFD7C9A8),
      };

  // ---- actions ---------------------------------------------------------

  void _runSearch(String text) {
    final q = text.trim();
    _searchResult.removeListener(_onSearch);
    if (q.isEmpty) {
      _searchResult.clear();
      setState(() {});
      return;
    }
    _searchResult = _controller.searchText(q);
    _searchResult.addListener(_onSearch);
    setState(() {});
  }

  void _closeSearch() {
    _searchResult.clear();
    _searchField.clear();
    setState(() => _searching = false);
  }

  Future<void> _highlightSelection() async {
    final lines = _viewerKey.currentState?.getSelectedTextLines();
    if (lines == null || lines.isEmpty) return;
    try {
      _controller.annotationSettings.highlight.color = _highlightColor;
      _controller.addAnnotation(HighlightAnnotation(
        textBoundsCollection: lines,
      ));
      _controller.clearSelection();
      setState(() => _hasSelection = false);
      // Write the annotation into the app's own copy of the PDF so it
      // survives closing the app.
      final bytes = await _controller.saveDocument();
      await File(book.filePath).writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Highlight saved')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not save highlight: $e')));
    }
  }

  Future<void> _toggleBookmark() async {
    if (book.bookmarks.contains(_currentPage)) {
      book.bookmarks = [...book.bookmarks]..remove(_currentPage);
    } else {
      book.bookmarks = [...book.bookmarks, _currentPage]..sort();
    }
    await widget.store.update(book);
  }

  void _showBookmarks() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final marks = book.bookmarks;
          if (marks.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(32),
              child: Text('No bookmarks yet. Tap the bookmark icon on any page.',
                  textAlign: TextAlign.center),
            );
          }
          return ListView(
            shrinkWrap: true,
            children: [
              for (final p in marks)
                ListTile(
                  leading: const Icon(Icons.bookmark),
                  title: Text('Page $p'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _controller.jumpToPage(p);
                  },
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      book.bookmarks = [...book.bookmarks]..remove(p);
                      await widget.store.update(book);
                      setSheet(() {});
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _goToPage() async {
    final c = TextEditingController();
    final total = _controller.pageCount;
    final target = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Go to page'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(hintText: '1 - $total'),
          onSubmitted: (v) => Navigator.pop(ctx, int.tryParse(v)),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)),
              child: const Text('Go')),
        ],
      ),
    );
    if (target != null && target >= 1 && target <= total) {
      _controller.jumpToPage(target);
    }
  }

  void _pickHighlightColor() {
    const colors = <Color>[
      Color(0xFFFFEB3B), // yellow
      Color(0xFF69F0AE), // green
      Color(0xFF40C4FF), // blue
      Color(0xFFFF80AB), // pink
    ];
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final c in colors)
                GestureDetector(
                  onTap: () {
                    setState(() => _highlightColor = c);
                    Navigator.pop(ctx);
                  },
                  child: CircleAvatar(
                    backgroundColor: c,
                    radius: 22,
                    child: c == _highlightColor
                        ? const Icon(Icons.check, color: Colors.black87)
                        : null,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ---- build -----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final bookmarked = book.bookmarks.contains(_currentPage);
    final total = _loaded ? _controller.pageCount : book.pageCount;

    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                controller: _searchField,
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                    hintText: 'Search in book', border: InputBorder.none),
                onSubmitted: _runSearch,
              )
            : Text(book.title, overflow: TextOverflow.ellipsis),
        actions: _searching
            ? [
                if (_searchResult.hasResult) ...[
                  Center(
                    child: Text(
                        '${_searchResult.currentInstanceIndex}/${_searchResult.totalInstanceCount}'),
                  ),
                  IconButton(
                    icon: const Icon(Icons.keyboard_arrow_up),
                    onPressed: _searchResult.previousInstance,
                  ),
                  IconButton(
                    icon: const Icon(Icons.keyboard_arrow_down),
                    onPressed: _searchResult.nextInstance,
                  ),
                ],
                IconButton(icon: const Icon(Icons.close), onPressed: _closeSearch),
              ]
            : [
                if (_hasSelection)
                  IconButton(
                    tooltip: 'Highlight selection',
                    icon: Icon(Icons.border_color, color: _highlightColor),
                    onPressed: _highlightSelection,
                  ),
                IconButton(
                  tooltip: bookmarked ? 'Remove bookmark' : 'Bookmark this page',
                  icon: Icon(bookmarked ? Icons.bookmark : Icons.bookmark_border),
                  onPressed: _loaded ? _toggleBookmark : null,
                ),
                IconButton(
                  tooltip: 'Search',
                  icon: const Icon(Icons.search),
                  onPressed: _loaded ? () => setState(() => _searching = true) : null,
                ),
                PopupMenuButton<String>(
                  onSelected: (v) {
                    switch (v) {
                      case 'bookmarks':
                        _showBookmarks();
                      case 'contents':
                        _viewerKey.currentState?.openBookmarkView();
                      case 'goto':
                        _goToPage();
                      case 'color':
                        _pickHighlightColor();
                      case 'light':
                        widget.store.setMode(ReaderMode.light);
                      case 'night':
                        widget.store.setMode(ReaderMode.night);
                      case 'sepia':
                        widget.store.setMode(ReaderMode.sepia);
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                        value: 'bookmarks', child: Text('My bookmarks')),
                    const PopupMenuItem(
                        value: 'contents', child: Text('Table of contents')),
                    const PopupMenuItem(value: 'goto', child: Text('Go to page')),
                    const PopupMenuItem(
                        value: 'color', child: Text('Highlight colour')),
                    const PopupMenuDivider(),
                    CheckedPopupMenuItem(
                        value: 'light',
                        checked: widget.store.mode == ReaderMode.light,
                        child: const Text('Day')),
                    CheckedPopupMenuItem(
                        value: 'night',
                        checked: widget.store.mode == ReaderMode.night,
                        child: const Text('Night')),
                    CheckedPopupMenuItem(
                        value: 'sepia',
                        checked: widget.store.mode == ReaderMode.sepia,
                        child: const Text('Sepia')),
                  ],
                ),
              ],
      ),
      body: Container(
        color: _surround,
        child: _loadError != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Could not open this PDF.\n$_loadError',
                      textAlign: TextAlign.center),
                ),
              )
            : ColorFiltered(
                colorFilter: _filter,
                child: SfPdfViewer.file(
                  File(book.filePath),
                  key: _viewerKey,
                  controller: _controller,
                  canShowScrollHead: true,
                  canShowPaginationDialog: false,
                  enableDoubleTapZooming: true,
                  enableTextSelection: true,
                  pageSpacing: 4,
                  onDocumentLoaded: (details) {
                    final pages = details.document.pages.count;
                    setState(() => _loaded = true);
                    if (book.pageCount != pages) {
                      book.pageCount = pages;
                      widget.store.update(book);
                    }
                    if (book.lastPage > 1 && book.lastPage <= pages) {
                      _controller.jumpToPage(book.lastPage);
                    }
                  },
                  onDocumentLoadFailed: (details) {
                    setState(() => _loadError = details.description);
                  },
                  onPageChanged: (details) {
                    _currentPage = details.newPageNumber;
                    book.lastPage = details.newPageNumber;
                    widget.store.update(book);
                    setState(() {});
                  },
                  onTextSelectionChanged: (details) {
                    final has =
                        details.selectedText != null && details.selectedText!.isNotEmpty;
                    if (has != _hasSelection) setState(() => _hasSelection = has);
                  },
                ),
              ),
      ),
      bottomNavigationBar: _loaded && !_searching
          ? Container(
              height: 32,
              alignment: Alignment.center,
              color: Theme.of(context).colorScheme.surfaceContainer,
              child: Text('Page $_currentPage of $total',
                  style: Theme.of(context).textTheme.labelMedium),
            )
          : null,
    );
  }
}
