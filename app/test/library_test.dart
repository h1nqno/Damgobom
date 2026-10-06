import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:damgobom/library.dart';
import 'package:damgobom/platform_bridge.dart';
import 'package:damgobom/storage/store.dart';

class MemoryStore implements LocalStore {
  String? value;
  bool fail = false;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String value) async {
    if (fail) throw StateError('disk full');
    this.value = value;
  }
}

class Inbox extends PlatformBridge {
  final records = <Map<String, dynamic>>[];
  final acknowledged = <String>[];
  bool failAck = false;
  @override
  Future<List<Map<String, dynamic>>> pending() async => List.of(records);
  @override
  Future<void> acknowledge(String id) async {
    if (failAck) throw StateError('bridge interrupted');
    acknowledged.add(id);
    records.removeWhere((e) => e['id'] == id);
  }
}

void main() {
  late MemoryStore storage;
  late Library library;
  setUp(() async {
    storage = MemoryStore();
    library = Library(storage);
    await library.load();
  });
  test('new library is empty, no automatic summary; reminders default on', () {
    expect(library.links, isEmpty);
    expect(library.reminder, isTrue);
  });
  test(
    'URL validation rejects unsafe schemes, credentials and missing hosts',
    () {
      for (final url in [
        'javascript:alert(1)',
        'file:///tmp/a',
        'https://',
        'https://user:pass@example.com',
        'https://exam ple.com',
      ]) {
        expect(() => validateUrl(url), throwsFormatException);
      }
      expect(
        validateUrl(' https://example.com/a?q=hello ').host,
        'example.com',
      );
    },
  );
  test('YouTube variants deduplicate, unrelated hosts do not', () {
    final variants = [
      'https://youtu.be/abcdefghijk?t=10',
      'https://www.youtube.com/watch?v=abcdefghijk',
      'https://m.youtube.com/shorts/abcdefghijk',
      'https://youtube.com/live/abcdefghijk',
    ];
    expect(variants.map(canonicalUrl).toSet(), hasLength(1));
    expect(
      canonicalUrl('https://youtube.com.evil.test/watch?v=abcdefghijk'),
      isNot(canonicalUrl(variants[0])),
    );
  });
  test('web query and fragment content identities are preserved', () {
    expect(
      canonicalUrl('https://EXAMPLE.com'),
      canonicalUrl('https://example.com/'),
    );
    expect(
      canonicalUrl('https://example.com/?id=1'),
      isNot(canonicalUrl('https://example.com/?id=2')),
    );
    expect(
      canonicalUrl('https://example.com/#one'),
      isNot(canonicalUrl('https://example.com/#two')),
    );
  });
  test('save, edit and reviewed status survive reload without AI', () async {
    final link = (await library.add(
      'https://example.com/guide',
      title: '읽을 글',
      note: '메모',
    )).link!;
    await library.update(link.id, title: '새 제목', reviewed: true);
    final reloaded = Library(storage);
    await reloaded.load();
    expect(reloaded.links.single.title, '새 제목');
    expect(reloaded.links.single.note, '메모');
    expect(reloaded.links.single.reviewed, isTrue);
    expect(reloaded.links.single.hasSummary, isFalse);
  });
  test('duplicate keeps original title, note, URL and summary state', () async {
    await library.add(
      'https://youtu.be/abcdefghijk?t=10',
      title: '처음',
      note: '그대로',
    );
    final duplicate = await library.add(
      'https://www.youtube.com/watch?v=abcdefghijk',
      title: '변경',
    );
    expect(duplicate.duplicate, isTrue);
    expect(library.links, hasLength(1));
    expect(library.links.single.title, '처음');
    expect(library.links.single.url, contains('t=10'));
  });
  test('parallel saves are serialized, including a double tap', () async {
    await Future.wait([
      library.add('https://example.com/1'),
      library.add('https://example.com/2'),
      library.add('https://example.com/1'),
    ]);
    final reloaded = Library(storage);
    await reloaded.load();
    expect(reloaded.links, hasLength(2));
  });
  test(
    'failed write never publishes success; next write still works',
    () async {
      storage.fail = true;
      await expectLater(library.add('https://example.com/1'), throwsStateError);
      expect(library.links, isEmpty);
      storage.fail = false;
      await library.add('https://example.com/2');
      expect(library.links.single.url, endsWith('/2'));
    },
  );
  test('corrupt storage is not overwritten', () async {
    storage.value = '{"broken":';
    final reloaded = Library(storage);
    await expectLater(reloaded.load(), throwsFormatException);
    expect(reloaded.loaded, isFalse);
    expect(storage.value, '{"broken":');
    await expectLater(reloaded.add('https://example.com'), throwsStateError);
  });
  test(
    'sample insertion is explicit and idempotent, summary affects one item',
    () async {
      await library.addSamples();
      await library.addSamples();
      expect(library.links, hasLength(3));
      expect(library.links.every((e) => !e.hasSummary), isTrue);
      final id = library.links.first.id;
      await library.summarizeDemo(id);
      expect(library.links.where((e) => e.hasSummary), hasLength(1));
      final raw = storage.value;
      await library.summarizeDemo(id);
      expect(storage.value, raw);
      final reload = Library(storage);
      await reload.load();
      expect(reload.find(id)!.summary, hasLength(3));
      expect(reload.find(id)!.reviewed, isFalse);
    },
  );
  test('external links cannot receive fabricated demo summaries', () async {
    final link = (await library.add('https://youtube.com/watch?v=abcdefghijk'))
        .link!;
    await expectLater(library.summarizeDemo(link.id), throwsStateError);
    expect(library.links.single.hasSummary, isFalse);
  });
  test('reminder opt-out and empty deletion survive relaunch', () async {
    await library.addSamples();
    await library.setReminder(false);
    for (final link in library.links) {
      await library.delete(link.id);
    }
    final reloaded = Library(storage);
    await reloaded.load();
    expect(reloaded.reminder, isFalse);
    expect(reloaded.links, isEmpty);
  });
  test(
    'first-run choice starts empty and guest choice survives relaunch',
    () async {
      expect(library.account, isNull);
      await library.addSamples();
      await library.continueAsGuest();
      final reloaded = Library(storage);
      await reloaded.load();
      expect(reloaded.account, 'guest');
      expect(reloaded.links, hasLength(library.links.length));
    },
  );
  test(
    'auto titles replace only the host fallback, never a user title',
    () async {
      final web = (await library.add('https://example.com/a')).link!;
      final mine = (await library.add(
        'https://example.com/b',
        title: '내 제목',
      )).link!;
      await library.fillTitle(web.id, '페이지 제목');
      await library.fillTitle(mine.id, '페이지 제목');
      await library.fillTitle(web.id, '다른 제목');
      expect(library.find(web.id)!.title, '페이지 제목');
      expect(library.find(mine.id)!.title, '내 제목');
    },
  );
  test('YouTube titles are shown but never stored', () async {
    final video = (await library.add('https://youtu.be/dQw4w9WgXcQ')).link!;
    library.showVideoTitle(video.id, '영상 제목');
    expect(library.titleFor(library.find(video.id)!), '영상 제목');
    expect(storage.value, isNot(contains('영상 제목')));
    final reloaded = Library(storage);
    await reloaded.load();
    expect(reloaded.titleFor(reloaded.find(video.id)!), 'youtu.be');
  });
  test('tags match by letters, ignoring case and spacing', () {
    expect(tagMatches('아침 루틴', '아침'), isTrue);
    expect(tagMatches('아침 루틴', '아침루틴'), isTrue);
    expect(tagMatches('AI', 'ai'), isTrue);
    expect(tagMatches('습관', '#습관'), isTrue);
    expect(tagMatches('습관', '운동'), isFalse);
    expect(tagMatches('습관', '  '), isFalse);
  });
  test('favorite tags toggle and survive relaunch', () async {
    await library.addSamples();
    for (final link in library.links) {
      await library.summarizeDemo(link.id);
    }
    expect(library.allTags, contains('습관'));
    await library.toggleFavoriteTag('습관');
    await library.toggleFavoriteTag('집중');
    await library.toggleFavoriteTag('집중');
    final reloaded = Library(storage);
    await reloaded.load();
    expect(reloaded.favoriteTags, ['습관']);
    expect(reloaded.isFavoriteTag('습 관'), isTrue);
  });
  test('first look at a summary marks the link reviewed only once', () async {
    await library.addSamples();
    final id = library.links.first.id;
    expect(await library.markSummarySeen(id), isFalse); // No summary yet.
    await library.summarizeDemo(id);
    expect(await library.markSummarySeen(id), isTrue);
    expect(library.find(id)!.reviewed, isTrue);
    await library.update(id, reviewed: false);
    expect(await library.markSummarySeen(id), isFalse);
    final reloaded = Library(storage);
    await reloaded.load();
    expect(reloaded.find(id)!.reviewed, isFalse);
    expect(reloaded.find(id)!.summarySeen, isTrue);
  });
  test('recent searches: newest first, no duplicates, at most ten', () async {
    for (var i = 0; i < 12; i++) {
      await library.addRecentSearch('검색$i');
    }
    await library.addRecentSearch('  ');
    await library.addRecentSearch('검색5');
    expect(library.recentSearches, hasLength(10));
    expect(library.recentSearches.first, '검색5');
    expect(library.recentSearches.where((e) => e == '검색5'), hasLength(1));
    expect(library.recentSearches, isNot(contains('검색0')));
    await library.removeRecentSearch('검색5');
    final reloaded = Library(storage);
    await reloaded.load();
    expect(reloaded.recentSearches, hasLength(9));
    expect(reloaded.recentSearches, isNot(contains('검색5')));
  });
  test('share is acknowledged only after durable persistence', () async {
    final inbox = Inbox()
      ..records.add({'id': 'request-1', 'url': 'https://example.com/1'});
    storage.fail = true;
    await expectLater(importShares(library, inbox), throwsStateError);
    expect(inbox.acknowledged, isEmpty);
    expect(inbox.records, hasLength(1));
    storage.fail = false;
    expect(await importShares(library, inbox), 1);
    expect(inbox.acknowledged, ['request-1']);
    expect(jsonDecode(storage.value!)['imported'], ['request-1']);
  });
  test(
    'replayed share does not resurrect an item deleted after a failed ack',
    () async {
      final inbox = Inbox()
        ..records.add({'id': 'request-1', 'url': 'https://example.com/1'})
        ..failAck = true;
      await expectLater(importShares(library, inbox), throwsStateError);
      await library.delete(library.links.single.id);
      final reloaded = Library(storage);
      await reloaded.load();
      inbox.failAck = false;
      expect(await importShares(reloaded, inbox), 0);
      expect(reloaded.links, isEmpty);
      expect(inbox.records, isEmpty);
    },
  );
}
