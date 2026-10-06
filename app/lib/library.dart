import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'samples.dart';
import 'storage/store.dart';

Uri validateUrl(String value) {
  final uri = Uri.tryParse(value.trim());
  if (uri == null ||
      !['https', 'http'].contains(uri.scheme) ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      RegExp(r'\s').hasMatch(value.trim())) {
    throw const FormatException('http:// 또는 https://로 시작하는 링크를 입력해 주세요.');
  }
  return uri;
}

String? youtubeId(Uri uri) {
  final host = uri.host.toLowerCase();
  String? id;
  if (host == 'youtu.be') {
    id = uri.pathSegments.firstOrNull;
  } else if ([
    'youtube.com',
    'www.youtube.com',
    'm.youtube.com',
  ].contains(host)) {
    if (uri.path == '/watch') id = uri.queryParameters['v'];
    if (uri.pathSegments.length == 2 &&
        ['shorts', 'embed', 'live'].contains(uri.pathSegments.first)) {
      id = uri.pathSegments[1];
    }
  }
  return id != null && RegExp(r'^[\w-]{11}$').hasMatch(id) ? id : null;
}

// Tags match by letters only: case and spacing are ignored and either side
// may contain the other ('아침' ~ '아침 루틴', '아침루틴' ~ '아침 루틴').
String tagKey(String tag) => tag.toLowerCase().replaceAll(RegExp(r'\s+'), '');
bool tagMatches(String tag, String query) {
  final t = tagKey(tag), q = tagKey(query.replaceFirst('#', ''));
  return t.isNotEmpty && q.isNotEmpty && (t.contains(q) || q.contains(t));
}

String canonicalUrl(String value) {
  final uri = validateUrl(value);
  final videoId = youtubeId(uri);
  if (videoId != null) return 'youtube:$videoId';
  // Query parameters and fragments may identify different content.
  return uri
      .replace(
        host: uri.host.toLowerCase(),
        path: uri.path.isEmpty ? '/' : uri.path,
      )
      .toString();
}

class SavedLink {
  const SavedLink({
    required this.id,
    required this.url,
    required this.title,
    required this.createdAt,
    this.note = '',
    this.reviewed = false,
    this.sampleKey,
    this.summary = const [],
    this.tags = const [],
    this.summarySeen = false,
  });
  final String id, url, title, note;
  final DateTime createdAt;
  final bool reviewed;
  // Whether the user has opened this link's finished summary (D27).
  final bool summarySeen;
  final String? sampleKey;
  final List<String> summary, tags;
  Sample? get sample => sampleFor(sampleKey);
  bool get isVideo => sample?.video ?? youtubeId(Uri.parse(url)) != null;
  bool get hasSummary => summary.isNotEmpty;
  // add() stores the host when no title is given; only that fallback may be
  // replaced by an automatically found title, never a user's title.
  bool get hasFallbackTitle => title == Uri.parse(url).host;
  String get source => sample != null
      ? (isVideo ? '샘플 영상' : '샘플 아티클')
      : Uri.parse(url).host.replaceFirst('www.', '');
  SavedLink copyWith({
    String? title,
    String? note,
    bool? reviewed,
    List<String>? summary,
    List<String>? tags,
    bool? summarySeen,
  }) => SavedLink(
    id: id,
    url: url,
    title: title ?? this.title,
    createdAt: createdAt,
    note: note ?? this.note,
    reviewed: reviewed ?? this.reviewed,
    sampleKey: sampleKey,
    summary: summary ?? this.summary,
    tags: tags ?? this.tags,
    summarySeen: summarySeen ?? this.summarySeen,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'url': url,
    'title': title,
    'createdAt': createdAt.toIso8601String(),
    'note': note,
    'reviewed': reviewed,
    'sampleKey': sampleKey,
    'summary': summary,
    'tags': tags,
    'summarySeen': summarySeen,
  };
  factory SavedLink.fromJson(Map<String, dynamic> json) {
    validateUrl(json['url'] as String);
    return SavedLink(
      id: json['id'] as String,
      url: json['url'] as String,
      title: json['title'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      note: json['note'] as String,
      reviewed: json['reviewed'] as bool,
      sampleKey: json['sampleKey'] as String?,
      summary: List<String>.unmodifiable(json['summary'] as List),
      tags: List<String>.unmodifiable(json['tags'] as List),
      summarySeen: json['summarySeen'] as bool? ?? false,
    );
  }
}

class AddResult {
  const AddResult(this.link, this.duplicate);
  final SavedLink? link;
  final bool duplicate;
}

class Library extends ChangeNotifier {
  Library(this.storage);
  final LocalStore storage;
  List<SavedLink> _links = [];
  List<SavedLink> get links => List.unmodifiable(_links);
  Set<String> _imported = {};
  bool _reminder = true;
  bool get reminder => _reminder;
  // How the user chose to start ('guest'); null until the first-run choice.
  String? _account;
  String? get account => _account;
  // Recent search terms, newest first. Stored only on this device.
  List<String> _recentSearches = [];
  List<String> get recentSearches => List.unmodifiable(_recentSearches);
  List<String> _favoriteTags = [];
  List<String> get favoriteTags => List.unmodifiable(_favoriteTags);
  bool isFavoriteTag(String tag) =>
      _favoriteTags.any((e) => tagKey(e) == tagKey(tag));

  // Distinct tags across links, most used first.
  List<String> get allTags {
    final counts = <String, int>{}, names = <String, String>{};
    for (final tag in _links.expand((e) => e.tags)) {
      final key = tagKey(tag);
      counts[key] = (counts[key] ?? 0) + 1;
      names.putIfAbsent(key, () => tag);
    }
    final keys = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return [for (final key in keys) names[key]!];
  }

  bool loaded = false;
  Future<void> _pending = Future.value();

  Future<T> _serialize<T>(Future<T> Function() operation) {
    final next = _pending.then((_) {
      if (!loaded) throw StateError('보관함을 먼저 불러와 주세요.');
      return operation();
    });
    _pending = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }

  Future<void> load() async {
    if (loaded) return;
    final raw = await storage.read();
    if (raw == null) {
      await _commit([], true, {});
    } else {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      if (json['version'] != 1) {
        throw const FormatException('지원하지 않는 저장 형식입니다.');
      }
      final parsed = (json['links'] as List)
          .map((e) => SavedLink.fromJson(e as Map<String, dynamic>))
          .toList();
      final reminder = json['reminder'] as bool;
      final imported = Set<String>.from(json['imported'] as List);
      _links = parsed;
      _reminder = reminder;
      _imported = imported;
      _account = json['account'] as String?;
      _favoriteTags = List<String>.from(
        json['favoriteTags'] as List? ?? const [],
      );
      _recentSearches = List<String>.from(
        json['recentSearches'] as List? ?? const [],
      );
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> _commit(
    List<SavedLink> links,
    bool reminder,
    Set<String> imported, {
    String? account,
    List<String>? favoriteTags,
    List<String>? recentSearches,
  }) async {
    account ??= _account;
    favoriteTags ??= _favoriteTags;
    recentSearches ??= _recentSearches;
    final ordered = List<SavedLink>.of(links)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    await storage.write(
      jsonEncode({
        'version': 1,
        'reminder': reminder,
        'imported': imported.toList(),
        'account': ?account,
        'favoriteTags': favoriteTags,
        'recentSearches': recentSearches,
        'links': ordered.map((e) => e.toJson()).toList(),
      }),
    );
    _links = ordered;
    _reminder = reminder;
    _imported = imported;
    _account = account;
    _favoriteTags = favoriteTags;
    _recentSearches = recentSearches;
    notifyListeners();
  }

  SavedLink? find(String id) {
    for (final link in _links) {
      if (link.id == id) return link;
    }
    return null;
  }

  Future<AddResult> add(
    String url, {
    String title = '',
    String note = '',
    String? requestId,
    DateTime? createdAt,
  }) => _serialize(() async {
    final key = canonicalUrl(url);
    if (requestId != null && _imported.contains(requestId)) {
      return const AddResult(null, true);
    }
    final imported = {..._imported, ?requestId};
    for (final link in _links) {
      if (canonicalUrl(link.url) == key) {
        if (requestId != null) await _commit(_links, _reminder, imported);
        return AddResult(link, true);
      }
    }
    final link = SavedLink(
      id: '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(0x7fffffff)}',
      url: url.trim(),
      title: title.trim().isEmpty ? validateUrl(url).host : title.trim(),
      note: note.trim(),
      createdAt: createdAt ?? DateTime.now(),
    );
    await _commit([link, ..._links], _reminder, imported);
    return AddResult(link, false);
  });
  Future<void> addSamples() => _serialize(() async {
    final existing = _links.map((e) => e.sampleKey).toSet();
    await _commit(
      [
        ..._links,
        for (final sample in samples)
          if (!existing.contains(sample.key))
            SavedLink(
              id: 'sample-${sample.key}',
              url: 'https://example.com/damgobom-demo/${sample.key}',
              title: sample.title,
              sampleKey: sample.key,
              createdAt: DateTime.now(),
            ),
      ],
      _reminder,
      _imported,
    );
  });
  Future<void> update(
    String id, {
    String? title,
    String? note,
    bool? reviewed,
  }) => _serialize(() async {
    await _commit(
      [
        for (final link in _links)
          if (link.id == id)
            link.copyWith(title: title, note: note, reviewed: reviewed)
          else
            link,
      ],
      _reminder,
      _imported,
    );
  });
  Future<void> summarizeDemo(String id) => _serialize(() async {
    final link = find(id);
    if (link == null) throw StateError('삭제된 링크입니다.');
    if (link.hasSummary) return;
    final sample = link.sample;
    if (sample == null) throw StateError('외부 링크의 실제 AI 요약은 아직 연결되지 않았습니다.');
    await _commit(
      [
        for (final entry in _links)
          if (entry.id == id)
            entry.copyWith(summary: sample.points, tags: sample.tags)
          else
            entry,
      ],
      _reminder,
      _imported,
    );
  });
  // D27: the first time a finished summary is shown, the link counts as
  // reviewed. Recorded once, so marking it unreviewed again is respected.
  // Returns true when this call changed the reviewed state.
  Future<bool> markSummarySeen(String id) => _serialize(() async {
    final link = find(id);
    if (link == null || !link.hasSummary || link.summarySeen) return false;
    await _commit(
      [
        for (final e in _links)
          e.id == id ? e.copyWith(summarySeen: true, reviewed: true) : e,
      ],
      _reminder,
      _imported,
    );
    return !link.reviewed;
  });
  Future<void> delete(String id) => _serialize(
    () =>
        _commit(_links.where((e) => e.id != id).toList(), _reminder, _imported),
  );
  Future<void> setReminder(bool value) =>
      _serialize(() => _commit(_links, value, _imported));
  // Web page title found on the device; replaces only the host fallback.
  Future<void> fillTitle(String id, String title) => _serialize(() async {
    final value = title.trim();
    final link = find(id);
    if (value.isEmpty || link == null || !link.hasFallbackTitle) return;
    await _commit(
      [
        for (final e in _links)
          e.id == id
              ? e.copyWith(
                  title: value.length > 200 ? value.substring(0, 200) : value,
                )
              : e,
      ],
      _reminder,
      _imported,
    );
  });

  // YouTube titles come from YouTube's oEmbed API, whose policy forbids
  // keeping API data beyond 30 days. They are display-only: held in memory,
  // never written to storage, fetched again on the next launch.
  final Map<String, String> _videoTitles = {};
  void showVideoTitle(String id, String title) {
    if (title.trim().isEmpty) return;
    _videoTitles[id] = title.trim();
    notifyListeners();
  }

  String titleFor(SavedLink link) =>
      link.hasFallbackTitle ? _videoTitles[link.id] ?? link.title : link.title;

  Future<void> continueAsGuest() =>
      _serialize(() => _commit(_links, _reminder, _imported, account: 'guest'));
  Future<void> addRecentSearch(String query) => _serialize(() async {
    final value = query.trim();
    if (value.isEmpty) return;
    final rest = _recentSearches.where(
      (e) => e.toLowerCase() != value.toLowerCase(),
    );
    await _commit(
      _links,
      _reminder,
      _imported,
      recentSearches: [value, ...rest].take(10).toList(),
    );
  });
  Future<void> removeRecentSearch(String query) => _serialize(
    () => _commit(
      _links,
      _reminder,
      _imported,
      recentSearches: _recentSearches.where((e) => e != query).toList(),
    ),
  );
  // F11 export: the user's own links only. Internal records (share receipts,
  // search history) and display-only YouTube titles are not included.
  String exportJson() => const JsonEncoder.withIndent('  ').convert({
    'app': '담고봄',
    'exportedAt': DateTime.now().toIso8601String(),
    'links': [
      for (final link in _links)
        {
          'title': link.title,
          'url': link.url,
          'note': link.note,
          'savedAt': link.createdAt.toIso8601String(),
          'reviewed': link.reviewed,
          'summary': link.summary,
          'tags': link.tags,
        },
    ],
  });
  Future<void> clearRecentSearches() => _serialize(
    () => _commit(_links, _reminder, _imported, recentSearches: []),
  );
  Future<void> toggleFavoriteTag(String tag) => _serialize(
    () => _commit(
      _links,
      _reminder,
      _imported,
      favoriteTags: isFavoriteTag(tag)
          ? _favoriteTags.where((e) => tagKey(e) != tagKey(tag)).toList()
          : [..._favoriteTags, tag],
    ),
  );
}
