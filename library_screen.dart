import 'dart:io';

import 'package:flutter/material.dart';

import 'book.dart';
import 'library_store.dart';
import 'reader_screen.dart';

enum _Sort { recent, title, added }

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.store});
  final LibraryStore store;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  _Sort _sort = _Sort.recent;
  String _query = '';
  bool _searching = false;
  bool _importing = false;

  Future<void> _import() async {
    setState(() => _importing = true);
    try {
      final n = await widget.store.importPdfs();
      if (!mounted) return;
      if (n > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(n == 1 ? 'Book added' : '$n books added')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not import: $e')));
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  List<Book> _visible() {
    var list = widget.store.books
        .where((b) => b.title.toLowerCase().contains(_query.toLowerCase()))
        .toList();
    switch (_sort) {
      case _Sort.recent:
        list.sort((a, b) {
          final c = b.lastOpenedAt.compareTo(a.lastOpenedAt);
          return c != 0 ? c : b.addedAt.compareTo(a.addedAt);
        });
      case _Sort.title:
        list.sort(
            (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
      case _Sort.added:
        list.sort((a, b) => b.addedAt.compareTo(a.addedAt));
    }
    return list;
  }

  Future<void> _open(Book book) async {
    book.lastOpenedAt = DateTime.now().millisecondsSinceEpoch;
    await widget.store.update(book);
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ReaderScreen(book: book, store: widget.store),
    ));
  }

  Future<void> _rename(Book book) async {
    final controller = TextEditingController(text: book.title);
    final newTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('Save')),
        ],
      ),
    );
    if (newTitle != null && newTitle.isNotEmpty) {
      book.title = newTitle;
      await widget.store.update(book);
    }
  }

  Future<void> _delete(Book book) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove book?'),
        content: Text(
            '"${book.title}" and its highlights will be deleted from this app. Your original file is not touched.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Remove')),
        ],
      ),
    );
    if (ok == true) await widget.store.remove(book);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final books = _visible();
        return Scaffold(
          appBar: AppBar(
            title: _searching
                ? TextField(
                    autofocus: true,
                    decoration: const InputDecoration(
                        hintText: 'Search your books', border: InputBorder.none),
                    onChanged: (v) => setState(() => _query = v),
                  )
                : const Text('Bookshelf'),
            actions: [
              IconButton(
                icon: Icon(_searching ? Icons.close : Icons.search),
                onPressed: () => setState(() {
                  _searching = !_searching;
                  if (!_searching) _query = '';
                }),
              ),
              PopupMenuButton<_Sort>(
                icon: const Icon(Icons.sort),
                tooltip: 'Sort',
                onSelected: (s) => setState(() => _sort = s),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: _Sort.recent, child: Text('Recently read')),
                  PopupMenuItem(value: _Sort.title, child: Text('Title A-Z')),
                  PopupMenuItem(value: _Sort.added, child: Text('Recently added')),
                ],
              ),
            ],
          ),
          body: !widget.store.loaded
              ? const Center(child: CircularProgressIndicator())
              : books.isEmpty
                  ? _EmptyState(hasAny: widget.store.books.isNotEmpty)
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 180,
                        childAspectRatio: 0.52,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                      ),
                      itemCount: books.length,
                      itemBuilder: (context, i) => _BookCard(
                        book: books[i],
                        onTap: () => _open(books[i]),
                        onRename: () => _rename(books[i]),
                        onDelete: () => _delete(books[i]),
                      ),
                    ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _importing ? null : _import,
            icon: _importing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.add),
            label: Text(_importing ? 'Importing...' : 'Add PDF'),
          ),
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.hasAny});
  final bool hasAny;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(hasAny ? Icons.search_off : Icons.menu_book_outlined,
                size: 72, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 16),
            Text(
              hasAny ? 'No books match your search' : 'Your shelf is empty',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (!hasAny) ...[
              const SizedBox(height: 8),
              const Text('Tap "Add PDF" to import a book from your phone.',
                  textAlign: TextAlign.center),
            ],
          ],
        ),
      ),
    );
  }
}

class _BookCard extends StatelessWidget {
  const _BookCard({
    required this.book,
    required this.onTap,
    required this.onRename,
    required this.onDelete,
  });

  final Book book;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: cs.surfaceContainerHighest),
                    child: book.coverPath != null &&
                            File(book.coverPath!).existsSync()
                        ? Image.file(File(book.coverPath!), fit: BoxFit.cover)
                        : Center(
                            child: Icon(Icons.picture_as_pdf,
                                size: 48, color: cs.outline)),
                  ),
                ),
                Positioned(
                  top: 0,
                  right: 0,
                  child: PopupMenuButton<String>(
                    iconColor: Colors.white,
                    icon: const CircleAvatar(
                      radius: 14,
                      backgroundColor: Colors.black54,
                      child: Icon(Icons.more_vert, size: 16, color: Colors.white),
                    ),
                    onSelected: (v) => v == 'rename' ? onRename() : onDelete(),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'rename', child: Text('Rename')),
                      PopupMenuItem(value: 'delete', child: Text('Remove')),
                    ],
                  ),
                ),
                if (book.bookmarks.isNotEmpty)
                  const Positioned(
                    top: 0,
                    left: 8,
                    child: Icon(Icons.bookmark, color: Colors.redAccent),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(book.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 4),
          LinearProgressIndicator(value: book.progress, minHeight: 3),
          const SizedBox(height: 2),
          Text(
            book.pageCount > 0
                ? 'Page ${book.lastPage} of ${book.pageCount}'
                : 'Not opened yet',
            style: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(color: cs.outline),
          ),
        ],
      ),
    );
  }
}
