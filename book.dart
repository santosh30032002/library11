class Book {
  Book({
    required this.id,
    required this.title,
    required this.filePath,
    this.coverPath,
    this.pageCount = 0,
    this.lastPage = 1,
    this.bookmarks = const [],
    int? addedAt,
    int? lastOpenedAt,
  })  : addedAt = addedAt ?? DateTime.now().millisecondsSinceEpoch,
        lastOpenedAt = lastOpenedAt ?? 0;

  final String id;
  String title;
  final String filePath;
  String? coverPath;
  int pageCount;
  int lastPage;
  List<int> bookmarks;
  final int addedAt;
  int lastOpenedAt;

  double get progress =>
      pageCount <= 0 ? 0 : (lastPage / pageCount).clamp(0.0, 1.0);

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'filePath': filePath,
        'coverPath': coverPath,
        'pageCount': pageCount,
        'lastPage': lastPage,
        'bookmarks': bookmarks,
        'addedAt': addedAt,
        'lastOpenedAt': lastOpenedAt,
      };

  factory Book.fromJson(Map<String, dynamic> j) => Book(
        id: j['id'] as String,
        title: j['title'] as String,
        filePath: j['filePath'] as String,
        coverPath: j['coverPath'] as String?,
        pageCount: (j['pageCount'] as num?)?.toInt() ?? 0,
        lastPage: (j['lastPage'] as num?)?.toInt() ?? 1,
        bookmarks: ((j['bookmarks'] as List?) ?? const [])
            .map((e) => (e as num).toInt())
            .toList(),
        addedAt: (j['addedAt'] as num?)?.toInt(),
        lastOpenedAt: (j['lastOpenedAt'] as num?)?.toInt(),
      );
}
