import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:damgobom/library.dart';
import 'package:damgobom/platform_bridge.dart';
import 'package:damgobom/ui/app.dart';

import 'library_test.dart' show MemoryStore;

class ExportBridge extends PlatformBridge {
  ExportBridge();
  String? name, text;
  @override
  Future<bool?> shareFile(String name, String text) async {
    this.name = name;
    this.text = text;
    return true;
  }
}

class TitleBridge extends PlatformBridge {
  const TitleBridge();
  @override
  Future<String?> pageTitle(String url) async => '찾은 페이지 제목';
  @override
  Future<String?> youtubeTitle(String url) async => '찾은 영상 제목';
}

void main() {
  Future<Library> launch(WidgetTester tester, {bool samples = false}) async {
    final library = Library(MemoryStore());
    await library.load();
    await library.continueAsGuest();
    if (samples) await library.addSamples();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(DamgobomApp(library: library));
    await tester.pumpAndSettle();
    return library;
  }

  testWidgets(
    'add a real link, search by memo, open details without summarizing',
    (tester) async {
      final library = await launch(tester);
      await tester.tap(find.byKey(const Key('add-link')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('url-field')),
        'https://example.com/article',
      );
      await tester.enterText(find.byKey(const Key('title-field')), '나중에 읽을 글');
      await tester.enterText(find.byKey(const Key('note-field')), '주말에 다시 보기');
      await tester.ensureVisible(find.byKey(const Key('save-link')));
      await tester.tap(find.byKey(const Key('save-link')));
      await tester.pumpAndSettle();
      expect(library.links.single.hasSummary, isFalse);
      await tester.tap(find.text('검색'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('search-field')), '주말');
      await tester.pumpAndSettle();
      expect(find.text('나중에 읽을 글'), findsOneWidget);
      await tester.tap(find.text('나중에 읽을 글'));
      await tester.pumpAndSettle();
      expect(library.links.single.hasSummary, isFalse);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'demo summary requires confirmation and preserves other samples',
    (tester) async {
      final library = await launch(tester, samples: true);
      final title = find.text(library.links.first.title);
      await tester.scrollUntilVisible(
        title,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(tester.element(title), alignment: 0.4);
      await tester.pumpAndSettle();
      await tester.tap(title);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('AI 요약 체험'));
      await tester.tap(find.text('AI 요약 체험'));
      await tester.pumpAndSettle();
      expect(library.links.every((e) => !e.hasSummary), isTrue);
      await tester.tap(find.text('데모 요약 실행'));
      await tester.pumpAndSettle();
      expect(library.links.where((e) => e.hasSummary), hasLength(1));
      final summarized = library.links.singleWhere((e) => e.hasSummary);
      expect(summarized.reviewed, isTrue);
      expect(find.text('요약을 확인해서 확인한 링크로 표시했어요.'), findsOneWidget);
      expect(find.text('데모 요약 · 실제 AI 결과 아님'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('launch splash covers the first frame, then fades away', (
    tester,
  ) async {
    final store = MemoryStore();
    final guest = Library(store);
    await guest.load();
    await guest.continueAsGuest();
    final library = Library(store);
    await tester.pumpWidget(DamgobomApp(library: library));
    expect(find.bySemanticsLabel('담고봄 불러오는 중'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('담고봄 불러오는 중'), findsNothing);
    expect(find.byKey(const Key('add-link')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('first run shows start choices; guest continues to library', (
    tester,
  ) async {
    final library = Library(MemoryStore());
    await tester.pumpWidget(DamgobomApp(library: library));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('start-apple')), findsOneWidget);
    expect(find.text('일단 담고봄.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('start-apple')));
    await tester.pumpAndSettle();
    expect(find.text('Apple 로그인은 준비 중이에요.'), findsOneWidget);
    expect(library.account, isNull);
    await tester.tap(find.byKey(const Key('start-guest')));
    await tester.pumpAndSettle();
    expect(find.textContaining('앱을 삭제하면'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(library.account, isNull);
    await tester.tap(find.byKey(const Key('start-guest')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('게스트로 시작'));
    await tester.pumpAndSettle();
    expect(library.account, 'guest');
    expect(find.byKey(const Key('start-guest')), findsNothing);
    expect(find.byKey(const Key('add-link')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('links saved without a title get the page or video title', (
    tester,
  ) async {
    final library = Library(MemoryStore());
    await library.load();
    await library.continueAsGuest();
    await library.add('https://example.com/post');
    await library.add('https://www.youtube.com/watch?v=dQw4w9WgXcQ');
    await library.add('https://example.com/mine', title: '내가 쓴 제목');
    await tester.pumpWidget(
      DamgobomApp(library: library, bridge: const TitleBridge()),
    );
    await tester.pumpAndSettle();
    String shown(String path) =>
        library.titleFor(library.links.firstWhere((e) => e.url.contains(path)));
    expect(shown('/post'), '찾은 페이지 제목');
    expect(shown('watch'), '찾은 영상 제목');
    expect(shown('/mine'), '내가 쓴 제목');
    await tester.scrollUntilVisible(
      find.text('찾은 영상 제목'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('찾은 영상 제목'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('add sheet fills the page title and hints the video title', (
    tester,
  ) async {
    final library = Library(MemoryStore());
    await library.load();
    await library.continueAsGuest();
    await tester.pumpWidget(
      DamgobomApp(library: library, bridge: const TitleBridge()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-link')));
    await tester.pumpAndSettle();
    final url = find.byKey(const Key('url-field'));
    TextField titleField() => tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('title-field')),
        matching: find.byType(TextField),
      ),
    );
    await tester.enterText(url, 'https://example.com/post');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(titleField().controller!.text, '찾은 페이지 제목');
    await tester.enterText(url, 'https://youtu.be/dQw4w9WgXcQ');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(titleField().controller!.text, isEmpty);
    expect(titleField().decoration!.hintText, '찾은 영상 제목');
    expect(tester.takeException(), isNull);
  });
  testWidgets('calendar shows what was saved on the selected day', (
    tester,
  ) async {
    final library = await launch(tester, samples: true);
    await tester.tap(find.text('캘린더'));
    await tester.pumpAndSettle();
    expect(find.text('담아 온 날들'), findsOneWidget);
    final now = DateTime.now();
    expect(find.text('${now.year}년 ${now.month}월'), findsOneWidget);
    expect(find.text('${library.links.length}개 담음'), findsOneWidget);
    final first = find.text(library.titleFor(library.links.first));
    await tester.scrollUntilVisible(
      first,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(first, findsOneWidget);
    await tester.scrollUntilVisible(
      find.byTooltip('이전 달'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byTooltip('이전 달'));
    await tester.pumpAndSettle();
    final previous = DateTime(now.year, now.month - 1);
    expect(find.text('${previous.year}년 ${previous.month}월'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('search finds similar tags; favorite tags become filters', (
    tester,
  ) async {
    final library = await launch(tester, samples: true);
    for (final link in library.links) {
      await library.summarizeDemo(link.id);
    }
    await tester.pumpAndSettle();
    final morning = library.links.firstWhere((e) => e.tags.contains('습관'));
    await tester.tap(find.text('검색'));
    await tester.pumpAndSettle();
    expect(find.text('내 태그'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('search-field')), '아침루틴');
    await tester.pumpAndSettle();
    expect(find.text('비슷한 태그'), findsOneWidget);
    expect(find.text('#아침 루틴'), findsOneWidget);
    expect(find.text(morning.title), findsOneWidget);
    await tester.enterText(find.byKey(const Key('search-field')), '');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('즐겨찾기 추가').first);
    await tester.pumpAndSettle();
    final favorite = library.favoriteTags.single;
    await tester.tap(find.text('보관함'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('#$favorite'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('#$favorite'));
    await tester.pumpAndSettle();
    final shown = library.links.where(
      (e) => e.tags.any((t) => tagMatches(t, favorite)),
    );
    final hidden = library.links.where((e) => !shown.contains(e));
    expect(shown, isNotEmpty);
    for (final link in hidden) {
      expect(find.text(link.title), findsNothing);
    }
    expect(tester.takeException(), isNull);
  });
  testWidgets('submitted searches are listed and can be deleted', (
    tester,
  ) async {
    final library = await launch(tester);
    await tester.tap(find.text('검색'));
    await tester.pumpAndSettle();
    expect(find.text('최근 검색'), findsNothing);
    final field = find.byKey(const Key('search-field'));
    await tester.enterText(field, '주말 독서');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(library.recentSearches, ['주말 독서']);
    await tester.enterText(field, '');
    await tester.pumpAndSettle();
    expect(find.text('최근 검색'), findsOneWidget);
    await tester.tap(find.text('주말 독서'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, '주말 독서');
    await tester.enterText(field, '');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('주말 독서 검색 기록 삭제'));
    await tester.pumpAndSettle();
    expect(library.recentSearches, isEmpty);
    expect(find.text('최근 검색'), findsNothing);
    for (final term in ['아침', '습관']) {
      await tester.enterText(field, term);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
    }
    await tester.enterText(field, '');
    await tester.pumpAndSettle();
    await tester.tap(find.text('전체 삭제'));
    await tester.pumpAndSettle();
    expect(library.recentSearches, isEmpty);
    expect(find.text('최근 검색'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('settings exports the library and shows licenses', (
    tester,
  ) async {
    final library = Library(MemoryStore());
    await library.load();
    await library.continueAsGuest();
    await library.add('https://example.com/a', title: '내보낼 글', note: '메모');
    await library.addRecentSearch('비밀 검색어');
    final bridge = ExportBridge();
    await tester.pumpWidget(DamgobomApp(library: library, bridge: bridge));
    await tester.pumpAndSettle();
    await tester.tap(find.text('설정'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('link-apple')), findsOneWidget);
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.byKey(const Key('export-library')),
      300,
      scrollable: scrollable,
    );
    await Scrollable.ensureVisible(
      tester.element(find.byKey(const Key('export-library'))),
      alignment: .5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('export-library')));
    await tester.pumpAndSettle();
    expect(bridge.name, endsWith('.json'));
    expect(bridge.text, contains('내보낼 글'));
    expect(bridge.text, isNot(contains('비밀 검색어')));
    expect(find.text('보관함을 내보냈어요.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('open-licenses')),
      300,
      scrollable: scrollable,
    );
    await Scrollable.ensureVisible(
      tester.element(find.byKey(const Key('open-licenses'))),
      alignment: .5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-licenses')));
    await tester.pumpAndSettle();
    expect(find.text('담고봄'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
  testWidgets('unread banner scrolls to the library and filters unread', (
    tester,
  ) async {
    final library = await launch(tester, samples: true);
    final reviewed = library.links.first;
    await library.update(reviewed.id, reviewed: true);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('show-unread')));
    await tester.pumpAndSettle();
    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, '미확인'),
    );
    expect(chip.selected, isTrue);
    expect(find.text(reviewed.title), findsNothing);
    expect(tester.getTopLeft(find.text('최근 저장순')).dy, lessThan(100));
    expect(tester.takeException(), isNull);
  });
  testWidgets('large text on small phone and settings do not overflow', (
    tester,
  ) async {
    await launch(tester);
    tester.view.physicalSize = const Size(320, 740);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('캘린더'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('설정'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final toggle = find.byType(Switch);
    await tester.scrollUntilVisible(
      toggle,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
    expect(toggle, findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('문의하기'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });
}
