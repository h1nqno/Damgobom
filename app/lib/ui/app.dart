import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../library.dart';
import '../platform_bridge.dart';
import 'calendar.dart';
import 'design.dart';
import 'onboarding.dart';

class DamgobomApp extends StatelessWidget {
  const DamgobomApp({
    super.key,
    required this.library,
    this.bridge = const PlatformBridge(),
  });
  final Library library;
  final PlatformBridge bridge;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '담고봄',
    debugShowCheckedModeBanner: false,
    theme: appTheme(),
    locale: const Locale('ko'),
    supportedLocales: const [Locale('ko')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: LibraryShell(library: library, bridge: bridge),
  );
}

void notice(BuildContext context, String message) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

String failure(Object error) => error is FormatException
    ? error.message
    : '저장하지 못했어요. 기기의 저장 공간이나 브라우저 저장 설정을 확인하고 다시 시도해 주세요.';

class LibraryShell extends StatefulWidget {
  const LibraryShell({super.key, required this.library, required this.bridge});
  final Library library;
  final PlatformBridge bridge;
  @override
  State<LibraryShell> createState() => _LibraryShellState();
}

class _LibraryShellState extends State<LibraryShell>
    with WidgetsBindingObserver {
  int tab = 0;
  String filter = '전체', query = '', reminderStatus = 'unavailable';
  Object? loadError;
  bool syncing = false, reminderBusy = false;
  Future<void> reminderWork = Future.value();
  final libraryHeader = GlobalKey();
  final searchField = TextEditingController();
  // Launch splash: drawn on the first frame to match the iOS launch screen,
  // then faded out once the library is ready.
  bool revealed = false, splashGone = false;
  // First-run start screen, shown over the library until a choice is made.
  bool onboarding = false;
  Library get library => widget.library;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    library.addListener(changed);
    if (widget.bridge.supported) {
      PlatformBridge.channel.setMethodCallHandler((call) async {
        if (call.method == 'reminderTapped' && library.loaded) await sync();
      });
    }
    unawaited(load());
  }

  @override
  void dispose() {
    searchField.dispose();
    WidgetsBinding.instance.removeObserver(this);
    library.removeListener(changed);
    if (widget.bridge.supported) {
      PlatformBridge.channel.setMethodCallHandler(null);
    }
    super.dispose();
  }

  void changed() {
    if (mounted) setState(() {});
    if (library.loaded) unawaited(refreshReminder());
  }

  Future<void> load() async {
    try {
      await library.load();
      if (!mounted) return;
      setState(() {
        loadError = null;
        onboarding = library.account == null;
      });
      reveal();
      await sync();
      await refreshReminder();
      unawaited(lookUpTitles());
    } catch (e) {
      if (mounted) setState(() => loadError = e);
      reveal();
    }
  }

  Future<bool> chooseGuest() async {
    try {
      await library.continueAsGuest();
      return true;
    } catch (e) {
      if (mounted) notice(context, failure(e));
      return false;
    }
  }

  void reveal() {
    if (revealed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        revealed = true;
        // Onboarding starts from the same frame, so it replaces the splash.
        splashGone = onboarding || MediaQuery.disableAnimationsOf(context);
      });
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && library.loaded) unawaited(sync());
  }

  Future<void> sync() async {
    if (syncing) return;
    syncing = true;
    try {
      final count = await importShares(library, widget.bridge);
      final tapped = await widget.bridge.consumeReminderTap();
      if (!mounted) return;
      if (tapped) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        setState(() {
          tab = 0;
          filter = '미확인';
        });
      }
      if (count > 0) {
        notice(context, '공유한 링크 $count개를 보관함에 담았어요.');
        unawaited(lookUpTitles());
      }
      await refreshReminder();
    } catch (_) {
      if (mounted) notice(context, '공유한 링크를 가져오지 못했어요. 설정에서 다시 가져올 수 있어요.');
    } finally {
      syncing = false;
    }
  }

  Future<void> refreshReminder({bool request = false}) {
    final task = reminderWork.then((_) async {
      try {
        final status = await widget.bridge.configureReminder(
          library.reminder && library.links.any((e) => !e.reviewed),
          requestPermission: request,
        );
        if (mounted) setState(() => reminderStatus = status);
      } catch (_) {
        if (mounted) setState(() => reminderStatus = 'error');
      }
    });
    reminderWork = task;
    return task;
  }

  Future<void> run(Future<void> Function() action, [String? success]) async {
    try {
      await action();
      if (mounted && success != null) notice(context, success);
    } catch (e) {
      if (mounted) notice(context, failure(e));
    }
  }

  Future<void> favoriteTag(String tag) => run(
    () => library.toggleFavoriteTag(tag),
    library.isFavoriteTag(tag)
        ? '#$tag 즐겨찾기를 해제했어요.'
        : '#$tag 를 보관함 필터에 추가했어요.',
  );

  void showUnread() {
    setState(() => filter = '미확인');
    final target = libraryHeader.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> add() async {
    final result = await showModalBottomSheet<AddResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
      builder: (_) => EditSheet(library: library, bridge: widget.bridge),
    );
    if (!mounted || result == null) return;
    setState(() {
      tab = 0;
      filter = '전체';
    });
    notice(
      context,
      result.duplicate
          ? '이미 담아 둔 링크예요. 기존 내용을 유지했어요.'
          : '보관함에 담았어요. 요약은 원하는 순간에 시작하세요.',
    );
    if (!result.duplicate) unawaited(lookUpTitles());
  }

  // Fills in titles for links saved without one (D26): web pages get their
  // page title stored; YouTube titles are display-only (see Library).
  // Each link is tried once per app session; failures keep the host title.
  final titleTried = <String>{};
  Future<void> lookUpTitles() async {
    final pending = library.links
        .where((e) => e.sample == null && e.hasFallbackTitle)
        .where((e) => titleTried.add(e.id))
        .toList();
    for (final link in pending) {
      try {
        if (link.isVideo) {
          final title = await widget.bridge.youtubeTitle(link.url);
          if (title != null) library.showVideoTitle(link.id, title);
        } else {
          final title = await widget.bridge.pageTitle(link.url);
          if (title != null) await library.fillTitle(link.id, title);
        }
      } catch (_) {
        // Lookup is best-effort; the host stays as the title.
      }
    }
  }

  void open(SavedLink link) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        reverseTransitionDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        pageBuilder: (_, _, _) => DetailPage(id: link.id, library: library),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // A stable Stack keeps the library page mounted across the overlays.
    return Stack(
      fit: StackFit.expand,
      children: [
        content(),
        if (onboarding)
          Onboarding(
            onGuest: chooseGuest,
            onDone: () => setState(() => onboarding = false),
          ),
        if (!splashGone)
          IgnorePointer(
            ignoring: revealed,
            child: AnimatedOpacity(
              opacity: revealed ? 0 : 1,
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOutCubic,
              onEnd: () => setState(() => splashGone = true),
              child: ColoredBox(
                color: cream,
                child: Center(
                  child: AnimatedScale(
                    scale: revealed ? 1.08 : 1,
                    duration: const Duration(milliseconds: 450),
                    curve: Curves.easeOutCubic,
                    child: Semantics(
                      label: '담고봄 불러오는 중',
                      child: const BrandMark(size: 96),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget content() {
    if (loadError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.folder_off_outlined, size: 44, color: muted),
                const SizedBox(height: 16),
                const Text(
                  '보관함을 불러오지 못했어요',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                const Text(
                  '기존 저장 내용은 그대로 두었어요. 저장 공간과 브라우저 설정을 확인한 뒤 다시 시도해 주세요.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                Pressable(
                  child: FilledButton(
                    onPressed: load,
                    child: const Text('다시 불러오기'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (!library.loaded) return const Scaffold(); // Covered by the splash.
    final wide = MediaQuery.sizeOf(context).width >= 920;
    final body = switch (tab) {
      0 => collection(search: false),
      1 => CalendarView(
        links: library.links,
        wide: wide,
        card: (link) => _LinkCard(
          link: link,
          title: library.titleFor(link),
          onTap: () => open(link),
        ),
      ),
      2 => collection(search: true),
      _ => settings(),
    };
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (wide)
                  SizedBox(
                    width: 230,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 34, 24, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Brand(),
                          const SizedBox(height: 52),
                          for (var i = 0; i < 4; i++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                selected: tab == i,
                                selectedTileColor: const Color(0xFFE7EDDF),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                leading: Icon(
                                  [
                                    Icons.bookmarks_outlined,
                                    Icons.calendar_month_outlined,
                                    Icons.search_rounded,
                                    Icons.tune_rounded,
                                  ][i],
                                ),
                                title: Text(['보관함', '캘린더', '검색', '설정'][i]),
                                onTap: () => setState(() => tab = i),
                              ),
                            ),
                          const Spacer(),
                          const Pill('로컬 체험판'),
                          const SizedBox(height: 12),
                          const Text(
                            '좋은 발견을 담아 두고,\n나만의 속도로 꺼내 보세요.',
                            style: TextStyle(
                              color: muted,
                              height: 1.8,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Expanded(child: body),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              backgroundColor: paper,
              surfaceTintColor: Colors.transparent,
              indicatorColor: const Color(0xFFE4ECD9),
              selectedIndex: tab,
              onDestinationSelected: (value) => setState(() => tab = value),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.bookmarks_outlined),
                  selectedIcon: Icon(Icons.bookmarks_rounded),
                  label: '보관함',
                ),
                NavigationDestination(
                  icon: Icon(Icons.calendar_month_outlined),
                  selectedIcon: Icon(Icons.calendar_month_rounded),
                  label: '캘린더',
                ),
                NavigationDestination(
                  icon: Icon(Icons.search_rounded),
                  label: '검색',
                ),
                NavigationDestination(
                  icon: Icon(Icons.tune_rounded),
                  label: '설정',
                ),
              ],
            ),
    );
  }

  Widget collection({required bool search}) {
    // Favorite tags appear as '#tag' filters; a removed favorite falls back.
    final active =
        filter.startsWith('#') && !library.isFavoriteTag(filter.substring(1))
        ? '전체'
        : filter;
    final entries = library.links.where((e) {
      final matches = switch (active) {
        final tag when tag.startsWith('#') => e.tags.any(
          (t) => tagMatches(t, tag),
        ),
        '미확인' => !e.reviewed,
        '영상' => e.isVideo,
        '아티클' => !e.isVideo,
        '요약 있음' => e.hasSummary,
        _ => true,
      };
      final haystack = [
        library.titleFor(e),
        e.url,
        e.note,
        ...e.tags,
        ...e.summary,
      ].join(' ').toLowerCase();
      final found =
          haystack.contains(query.toLowerCase().trim()) ||
          e.tags.any((t) => tagMatches(t, query));
      return (search || matches) && (!search || found);
    }).toList();
    final tags = search
        ? [
            for (final tag in library.allTags)
              if (query.trim().isEmpty || tagMatches(tag, query)) tag,
          ]
        : const <String>[];
    return CustomScrollView(
      key: PageStorageKey(search ? 'search' : 'library'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (MediaQuery.sizeOf(context).width < 920)
                      const Brand()
                    else
                      const Text(
                        'MY LITTLE LIBRARY',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 2,
                          color: muted,
                        ),
                      ),
                    const Spacer(),
                    const Pill('체험판'),
                  ],
                ),
                const SizedBox(height: 30),
                Text(
                  search ? '어떤 발견을 찾으세요?' : '나중에 볼 동영상,\n일단 담고봄.',
                  style: const TextStyle(
                    fontSize: 29,
                    fontWeight: FontWeight.w800,
                    height: 1.4,
                    letterSpacing: -1.2,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  search
                      ? '제목, 메모, 링크, 요약과 태그를 검색해요.'
                      : '마음에 든 링크를 담고, 원할 때 꺼내 보세요.',
                  style: const TextStyle(
                    color: muted,
                    fontSize: 13,
                    height: 1.7,
                  ),
                ),
                const SizedBox(height: 24),
                if (search) ...[
                  TextField(
                    key: const Key('search-field'),
                    controller: searchField,
                    textInputAction: TextInputAction.search,
                    onChanged: (value) => setState(() => query = value),
                    onSubmitted: (value) =>
                        run(() => library.addRecentSearch(value)),
                    decoration: const InputDecoration(
                      hintText: '보관함에서 검색',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                  ),
                  if (query.trim().isEmpty &&
                      library.recentSearches.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            '최근 검색',
                            style: TextStyle(
                              color: muted,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Pressable(
                          child: TextButton(
                            onPressed: () =>
                                run(() => library.clearRecentSearches()),
                            style: TextButton.styleFrom(
                              foregroundColor: muted,
                              textStyle: const TextStyle(fontSize: 12),
                            ),
                            child: const Text('전체 삭제'),
                          ),
                        ),
                      ],
                    ),
                    for (final recent in library.recentSearches)
                      _RecentSearch(
                        text: recent,
                        onTap: () {
                          searchField.text = recent;
                          setState(() => query = recent);
                        },
                        onRemove: () =>
                            run(() => library.removeRecentSearch(recent)),
                      ),
                  ],
                  if (tags.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(
                      query.trim().isEmpty ? '내 태그' : '비슷한 태그',
                      style: const TextStyle(
                        color: muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final tag in tags)
                          _TagChip(
                            tag: tag,
                            favorite: library.isFavoriteTag(tag),
                            onTap: () {
                              searchField.text = tag;
                              setState(() => query = tag);
                            },
                            onStar: () => favoriteTag(tag),
                          ),
                      ],
                    ),
                  ],
                ] else ...[
                  _IntroCard(
                    count: library.links.where((e) => !e.reviewed).length,
                    onAdd: add,
                    onShowUnread: showUnread,
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    key: libraryHeader,
                    spacing: 18,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '내 보관함  ${library.links.length}',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Text(
                        '최근 저장순',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final label in [
                          '전체',
                          for (final tag in library.favoriteTags) '#$tag',
                          '미확인',
                          '영상',
                          '아티클',
                          '요약 있음',
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 7),
                            child: Pressable(
                              child: ChoiceChip(
                                label: Text(label),
                                selected: active == label,
                                showCheckmark: false,
                                selectedColor: ink,
                                labelStyle: TextStyle(
                                  color: active == label ? Colors.white : muted,
                                  fontSize: 12,
                                ),
                                side: BorderSide(
                                  color: active == label ? ink : line,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                onSelected: (_) =>
                                    setState(() => filter = label),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
        if (entries.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 20, 28, 38),
              child: Column(
                children: [
                  const Icon(
                    Icons.auto_stories_outlined,
                    size: 46,
                    color: muted,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    library.links.isEmpty
                        ? '첫 번째 발견을 담아 볼까요?'
                        : '아직 여기는 비어 있어요',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    search ? '다른 검색어로 찾아보세요.' : '링크를 직접 추가하거나 샘플로 먼저 둘러보세요.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: muted, height: 1.7),
                  ),
                  if (!search) ...[
                    const SizedBox(height: 20),
                    Pressable(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            run(library.addSamples, '직접 작성한 샘플 3개를 준비했어요.'),
                        icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                        label: const Text('샘플 3개로 체험하기'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      '샘플의 요약은 실제 AI 호출 없이 작동해요.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ],
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            sliver: SliverList.builder(
              itemCount: entries.length,
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _LinkCard(
                  link: entries[index],
                  title: library.titleFor(entries[index]),
                  onTap: () {
                    // Opening a search result also records the search term.
                    if (search) unawaited(library.addRecentSearch(query));
                    open(entries[index]);
                  },
                ),
              ),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );
  }

  Future<void> exportLibrary() async {
    final now = DateTime.now();
    final day =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    try {
      final done = await widget.bridge.shareFile(
        'damgobom-$day.json',
        library.exportJson(),
      );
      if (!mounted) return;
      if (done == null) {
        notice(context, '내보내기는 iPhone 앱에서 할 수 있어요.');
      } else if (done) {
        notice(context, '보관함을 내보냈어요.');
      }
    } catch (_) {
      if (mounted) notice(context, '보관함을 내보내지 못했어요. 다시 시도해 주세요.');
    }
  }

  Future<void> openPage(String url) async {
    try {
      if (!await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      )) {
        throw StateError('open');
      }
    } catch (_) {
      if (mounted) notice(context, '페이지를 열지 못했어요.');
    }
  }

  Widget settings() => ListView(
    padding: const EdgeInsets.fromLTRB(24, 30, 24, 30),
    children: [
      const Text(
        '설정',
        style: TextStyle(fontSize: 29, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 8),
      const Text('나만의 속도로 모으고 꺼내 보기', style: TextStyle(color: muted)),
      const SizedBox(height: 24),
      // Account. Only guests exist until Apple sign-in is built (D25).
      // Planned: guests see only this card; signed-in users instead see their
      // account plus the 로그아웃·계정 삭제 rows below (hidden for guests).
      _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.person_outline_rounded, size: 20, color: green),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '게스트로 이용 중',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: green,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Apple 계정으로 연동하기',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              '지금은 보관함이 이 기기에만 저장돼요. 연동하면 기기를 바꾸거나 앱을 지워도 보관함을 이어서 쓸 수 있어요.',
              style: TextStyle(color: muted, fontSize: 13, height: 1.7),
            ),
            const SizedBox(height: 16),
            Pressable(
              child: FilledButton.icon(
                key: const Key('link-apple'),
                onPressed: () => notice(context, 'Apple 계정 연동은 준비 중이에요.'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.black,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.apple, size: 22),
                label: const Text('Apple로 연동하기'),
              ),
            ),
          ],
        ),
      ),
      const _SettingSection(
        title: '계정',
        rows: [
          _SettingRow(
            icon: Icons.logout_rounded,
            title: '로그아웃',
            subtitle: '계정을 연동한 뒤 사용할 수 있어요.',
          ),
          _SettingRow(
            icon: Icons.person_remove_outlined,
            title: '계정 삭제',
            subtitle: '계정을 연동한 뒤 사용할 수 있어요.',
          ),
        ],
      ),
      const _SettingSection(
        title: 'AI 요약',
        rows: [
          _SettingRow(
            icon: Icons.verified_user_outlined,
            title: 'AI 전송 동의',
            subtitle: 'AI 요약을 연결한 뒤 설정할 수 있어요.',
          ),
          _SettingRow(
            icon: Icons.confirmation_number_outlined,
            title: '요약 이용권',
            subtitle: '요금제가 정해지면 열려요.',
          ),
          _SettingRow(
            icon: Icons.restore_rounded,
            title: '구매 복원',
            subtitle: '요금제가 정해지면 열려요.',
          ),
        ],
      ),
      const SizedBox(height: 28),
      const _SectionTitle('알림'),
      _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('주간 알림'),
              subtitle: const Text('일요일 오후 8시 · 미확인 링크가 있을 때'),
              value: library.reminder,
              onChanged: (value) => run(() => library.setReminder(value)),
            ),
            const Divider(height: 26),
            Text(switch (reminderStatus) {
              'unavailable' =>
                '브라우저에서는 알림 설정만 저장돼요. 실제 알림은 iPhone에서 권한을 허용해야 받을 수 있어요.',
              'authorized' =>
                library.reminder
                    ? '알림 권한이 허용되어 있어요. 미확인 링크가 있을 때 예약해요.'
                    : '주간 알림이 꺼져 있어요.',
              'denied' =>
                'iPhone에서 알림 권한이 꺼져 있어요. iPhone 설정 → 알림 → 담고봄에서 변경할 수 있어요.',
              'error' => '알림 설정을 적용하지 못했어요. 다시 시도해 주세요.',
              _ => '주간 알림은 기본으로 켜져 있어요. 알림 권한을 허용하면 미확인 링크를 주 1회 알려 드려요.',
            }, style: const TextStyle(color: muted, fontSize: 13, height: 1.8)),
            if (widget.bridge.supported && library.reminder) ...[
              const SizedBox(height: 12),
              Pressable(
                child: OutlinedButton(
                  onPressed: reminderBusy
                      ? null
                      : () async {
                          setState(() => reminderBusy = true);
                          await refreshReminder(request: true);
                          if (mounted) setState(() => reminderBusy = false);
                        },
                  child: const Text('알림 권한 확인하기'),
                ),
              ),
            ],
          ],
        ),
      ),
      _SettingSection(
        title: '보관함 데이터',
        rows: [
          _SettingRow(
            key: const Key('export-library'),
            icon: Icons.ios_share_rounded,
            title: '보관함 내보내기',
            subtitle: '링크·메모·요약·태그를 JSON 파일로 저장해요.',
            onTap: exportLibrary,
          ),
          if (widget.bridge.supported)
            _SettingRow(
              icon: Icons.move_to_inbox_outlined,
              title: '공유한 링크 다시 가져오기',
              onTap: sync,
            ),
          _SettingRow(
            icon: Icons.auto_awesome_outlined,
            title: '샘플 자료 추가하기',
            subtitle: '요약과 태그가 보이는 흐름을 체험해 보세요.',
            onTap: () => run(library.addSamples, '없는 샘플을 보관함에 추가했어요.'),
          ),
        ],
      ),
      _SettingSection(
        title: '정보·지원',
        rows: [
          const _SettingRow(
            icon: Icons.description_outlined,
            title: '이용약관',
            subtitle: '준비 중이에요.',
          ),
          const _SettingRow(
            icon: Icons.privacy_tip_outlined,
            title: '개인정보 처리방침',
            subtitle: '준비 중이에요.',
          ),
          _SettingRow(
            icon: Icons.smart_display_outlined,
            title: 'YouTube 서비스 약관',
            onTap: () => openPage('https://www.youtube.com/t/terms'),
            external: true,
          ),
          _SettingRow(
            icon: Icons.policy_outlined,
            title: 'Google 개인정보처리방침',
            onTap: () => openPage('https://policies.google.com/privacy'),
            external: true,
          ),
          _SettingRow(
            key: const Key('open-licenses'),
            icon: Icons.code_rounded,
            title: '오픈소스 라이선스',
            onTap: () => showLicensePage(
              context: context,
              applicationName: '담고봄',
              applicationVersion: '0.1.0',
            ),
          ),
          const _SettingRow(
            icon: Icons.mail_outline_rounded,
            title: '문의하기',
            subtitle: '문의 메일 주소를 정하면 연결돼요.',
          ),
        ],
      ),
      const SizedBox(height: 28),
      const Center(
        child: Text(
          '담고봄  ·  0.1.0 초안',
          style: TextStyle(fontSize: 12, color: muted),
        ),
      ),
    ],
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 10),
    child: Text(
      text,
      style: const TextStyle(
        color: muted,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

// A titled white card of setting rows separated by thin lines.
class _SettingSection extends StatelessWidget {
  const _SettingSection({required this.title, required this.rows});
  final String title;
  final List<Widget> rows;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(title),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            side: const BorderSide(color: line),
            borderRadius: BorderRadius.circular(22),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) const Divider(height: 1, indent: 52),
                rows[i],
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

// One setting. Without [onTap] the row is shown greyed out: the feature
// arrives later (account, AI, pricing, documents) and the subtitle says when.
class _SettingRow extends StatelessWidget {
  const _SettingRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.external = false,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool external;
  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final row = Padding(
      padding: const EdgeInsets.fromLTRB(18, 15, 14, 15),
      child: Row(
        children: [
          Icon(icon, size: 21, color: enabled ? ink : muted),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: enabled ? ink : muted,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: const TextStyle(fontSize: 12, color: muted),
                  ),
                ],
              ],
            ),
          ),
          if (enabled)
            Icon(
              external
                  ? Icons.open_in_new_rounded
                  : Icons.chevron_right_rounded,
              size: external ? 17 : 20,
              color: muted,
            ),
        ],
      ),
    );
    return Semantics(
      button: enabled,
      enabled: enabled,
      child: enabled
          ? Pressable(
              scale: .98,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: row,
              ),
            )
          : Opacity(opacity: .6, child: row),
    );
  }
}

class _IntroCard extends StatelessWidget {
  const _IntroCard({
    required this.count,
    required this.onAdd,
    required this.onShowUnread,
  });
  final int count;
  final VoidCallback onAdd, onShowUnread;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: const Color(0xFFE8EEDA),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (count == 0)
          const Row(
            children: [
              Icon(Icons.bookmark_added_outlined, size: 20, color: green),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  '가볍게 담아 두세요',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: green,
                  ),
                ),
              ),
            ],
          )
        else
          // Only a chevron marks the line as tappable so it does not
          // compete with the primary "링크 추가" button. No press highlight.
          Pressable(
            child: Semantics(
              button: true,
              child: GestureDetector(
                key: const Key('show-unread'),
                behavior: HitTestBehavior.opaque,
                onTap: onShowUnread,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.bookmark_added_outlined,
                        size: 20,
                        color: green,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '아직 펼쳐 보지 않은 발견 $count개',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -.4,
                            color: green,
                          ),
                        ),
                      ),
                      // The glyph has built-in side bearing; pull it closer.
                      Transform.translate(
                        offset: const Offset(-3, 0),
                        child: const Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: green,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 12),
        const Text(
          '저장은 간편하게.\n요약은 내가 고른 것만.',
          style: TextStyle(
            fontSize: 21,
            height: 1.55,
            fontWeight: FontWeight.w700,
            letterSpacing: -.6,
          ),
        ),
        const SizedBox(height: 18),
        Pressable(
          child: FilledButton.icon(
            key: const Key('add-link'),
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded, size: 21),
            label: const Text('링크 추가'),
          ),
        ),
      ],
    ),
  );
}

class _LinkCard extends StatelessWidget {
  const _LinkCard({
    required this.link,
    required this.title,
    required this.onTap,
  });
  final SavedLink link;
  final String title;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Pressable(
    scale: .98,
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (link.sample != null) ...[
                LinkArt(link: link, height: 125),
                const SizedBox(height: 16),
              ],
              Wrap(
                spacing: 7,
                runSpacing: 7,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Icon(
                    link.isVideo
                        ? Icons.play_circle_outline_rounded
                        : Icons.article_outlined,
                    size: 15,
                    color: muted,
                  ),
                  Text(
                    link.source,
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                  if (link.sample != null) const Pill('샘플'),
                  if (link.reviewed) const Pill('확인 완료'),
                ],
              ),
              const SizedBox(height: 11),
              Text(
                title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  height: 1.65,
                ),
              ),
              if (link.note.isNotEmpty) ...[
                const SizedBox(height: 7),
                Text(
                  link.note,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: muted, fontSize: 13),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(
                    link.hasSummary
                        ? Icons.auto_awesome_outlined
                        : Icons.bookmark_border_rounded,
                    size: 15,
                    color: green,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      link.hasSummary ? '데모 요약 보관 중' : '저장됨 · 요약 안 함',
                      style: const TextStyle(fontSize: 12, color: green),
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 19,
                    color: muted,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

// One recent search row: tap to search again, X on the right to delete.
class _RecentSearch extends StatelessWidget {
  const _RecentSearch({
    required this.text,
    required this.onTap,
    required this.onRemove,
  });
  final String text;
  final VoidCallback onTap, onRemove;
  @override
  Widget build(BuildContext context) => Pressable(
    scale: .98,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Row(
        children: [
          const Icon(Icons.history_rounded, size: 18, color: muted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14),
            ),
          ),
          Semantics(
            button: true,
            label: '$text 검색 기록 삭제',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onRemove,
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Icon(Icons.close_rounded, size: 18, color: muted),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

// Tag with a favorite star. [onTap] acts on the tag (search, or toggle on the
// detail screen); [onStar] toggles the favorite when it differs from onTap.
class _TagChip extends StatelessWidget {
  const _TagChip({
    required this.tag,
    required this.favorite,
    required this.onTap,
    this.onStar,
  });
  final String tag;
  final bool favorite;
  final VoidCallback onTap;
  final VoidCallback? onStar;
  @override
  Widget build(BuildContext context) {
    final star = Icon(
      favorite ? Icons.star_rounded : Icons.star_border_rounded,
      size: 17,
      color: favorite ? green : muted,
    );
    return Pressable(
      child: Semantics(
        button: true,
        label: '#$tag, ${favorite ? '즐겨찾기한 태그' : '태그'}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
            decoration: BoxDecoration(
              color: favorite ? const Color(0xFFE8EFE3) : Colors.white,
              border: Border.all(
                color: favorite ? const Color(0xFFCADBC0) : line,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '#$tag',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: favorite ? green : ink,
                  ),
                ),
                const SizedBox(width: 2),
                if (onStar == null)
                  Padding(padding: const EdgeInsets.all(4), child: star)
                else
                  Semantics(
                    button: true,
                    label: favorite ? '즐겨찾기 해제' : '즐겨찾기 추가',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onStar,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: star,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: line),
      borderRadius: BorderRadius.circular(22),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: const EdgeInsets.all(22), child: child),
  );
}

class EditSheet extends StatefulWidget {
  const EditSheet({
    super.key,
    required this.library,
    this.link,
    this.bridge = const PlatformBridge(),
  });
  final Library library;
  final SavedLink? link;
  final PlatformBridge bridge;
  @override
  State<EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<EditSheet> {
  final form = GlobalKey<FormState>();
  late final url = TextEditingController(text: widget.link?.url ?? '');
  late final title = TextEditingController(text: widget.link?.title ?? '');
  late final note = TextEditingController(text: widget.link?.note ?? '');
  bool saving = false;
  String? error;

  // Live title lookup while adding (D26). A web page title fills the field;
  // a YouTube title is only shown as a hint because it must not be stored.
  Timer? debounce;
  String? looked, autoTitle, videoHint;
  bool finding = false;

  @override
  void initState() {
    super.initState();
    if (widget.link == null) {
      url.addListener(() {
        debounce?.cancel();
        debounce = Timer(const Duration(milliseconds: 500), findTitle);
      });
    }
  }

  Future<void> findTitle() async {
    final value = url.text.trim();
    final Uri uri;
    try {
      uri = validateUrl(value);
    } on FormatException {
      return;
    }
    if (value == looked) return;
    looked = value;
    final video = youtubeId(uri) != null;
    setState(() {
      finding = true;
      videoHint = null;
    });
    String? found;
    try {
      found = video
          ? await widget.bridge.youtubeTitle(value)
          : await widget.bridge.pageTitle(value);
    } catch (_) {
      // Best effort; the user can still type a title.
    }
    if (!mounted) return;
    setState(() {
      finding = false;
      final text = found?.trim() ?? '';
      if (url.text.trim() != value || text.isEmpty) return;
      final untouched = title.text.trim().isEmpty || title.text == autoTitle;
      if (video) {
        videoHint = text;
        if (title.text == autoTitle) title.clear();
      } else if (untouched) {
        autoTitle = text.length > 200 ? text.substring(0, 200) : text;
        title.text = autoTitle!;
      }
    });
  }

  @override
  void dispose() {
    debounce?.cancel();
    url.dispose();
    title.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (saving || !form.currentState!.validate()) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      if (widget.link != null) {
        await widget.library.update(
          widget.link!.id,
          title: title.text.trim().isEmpty
              ? Uri.parse(widget.link!.url).host
              : title.text.trim(),
          note: note.text.trim(),
        );
        if (mounted) Navigator.pop(context);
      } else {
        final result = await widget.library.add(
          url.text,
          title: title.text,
          note: note.text,
        );
        if (mounted) Navigator.pop(context, result);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = failure(e);
          saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.link == null ? '새로운 발견 담기' : '제목과 메모 수정',
                        style: const TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Pressable(
                      child: IconButton(
                        tooltip: '닫기',
                        onPressed: saving ? null : () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  '지금은 저장만 해요. AI 요약은 나중에 직접 선택해요.',
                  style: TextStyle(color: muted, fontSize: 13, height: 1.7),
                ),
                const SizedBox(height: 22),
                if (widget.link == null) ...[
                  TextFormField(
                    key: const Key('url-field'),
                    controller: url,
                    readOnly: saving,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    enableSuggestions: false,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    validator: (value) {
                      try {
                        validateUrl(value ?? '');
                        return null;
                      } on FormatException catch (e) {
                        return e.message;
                      }
                    },
                    decoration: const InputDecoration(
                      labelText: '링크',
                      hintText: 'https://',
                      errorMaxLines: 3,
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Pressable(
                      child: TextButton.icon(
                        onPressed: saving
                            ? null
                            : () async {
                                try {
                                  // hasStrings checks presence without reading,
                                  // so iOS shows no paste prompt for it. Text
                                  // present but unreadable means paste denied.
                                  final present = await Clipboard.hasStrings();
                                  final data = present
                                      ? await Clipboard.getData(
                                          Clipboard.kTextPlain,
                                        )
                                      : null;
                                  if (!mounted) return;
                                  if (data?.text?.isNotEmpty ?? false) {
                                    url.text = data!.text!.trim();
                                  } else {
                                    setState(
                                      () => error = present
                                          ? '붙여넣기가 허용되지 않았어요. 링크 칸을 길게 눌러 붙여넣어 주세요.'
                                          : '복사한 링크가 없어요. 직접 입력해 주세요.',
                                    );
                                  }
                                } catch (_) {
                                  if (mounted) {
                                    setState(
                                      () =>
                                          error = '붙여넣기 권한을 확인하거나 직접 입력해 주세요.',
                                    );
                                  }
                                }
                              },
                        icon: const Icon(Icons.content_paste_rounded, size: 16),
                        label: const Text('복사한 링크 붙여넣기'),
                      ),
                    ),
                  ),
                ],
                TextFormField(
                  key: const Key('title-field'),
                  controller: title,
                  readOnly: saving,
                  maxLength: 200,
                  decoration: InputDecoration(
                    labelText: '제목 (선택)',
                    hintText: videoHint ?? '다시 찾기 쉬운 이름',
                    floatingLabelBehavior: videoHint != null
                        ? FloatingLabelBehavior.always
                        : null,
                    helperText: widget.link != null
                        ? null
                        : finding
                        ? '제목을 찾고 있어요…'
                        : videoHint != null
                        ? 'YouTube 영상 제목은 보관함에 자동으로 표시돼요.'
                        : '링크를 넣으면 제목을 자동으로 찾아 드려요.',
                    helperMaxLines: 2,
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  key: const Key('note-field'),
                  controller: note,
                  readOnly: saving,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 1000,
                  decoration: const InputDecoration(
                    labelText: '메모 (선택)',
                    hintText: '어떤 점이 마음에 들었나요?',
                  ),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: Pressable(
                    child: FilledButton(
                      key: const Key('save-link'),
                      onPressed: saving ? null : save,
                      child: Text(
                        saving
                            ? '저장 중…'
                            : widget.link == null
                            ? '보관함에 담기'
                            : '변경 저장',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class DetailPage extends StatelessWidget {
  const DetailPage({super.key, required this.id, required this.library});
  final String id;
  final Library library;
  Future<void> summarize(BuildContext context, SavedLink link) async {
    if (link.sample == null) {
      await confirm(
        context,
        title: '실제 AI 요약은 준비 중이에요',
        message:
            '외부 링크의 내용을 읽는 AI는 아직 연결하지 않았어요.\n'
            '보관함의 샘플 자료에서 요약 흐름을 먼저 체험해 보세요.',
        confirmLabel: '확인',
        cancelLabel: null,
      );
      return;
    }
    final confirmed = await confirm(
      context,
      title: '이 샘플을 요약해 볼까요?',
      message:
          '체험용 원문에 맞춰 미리 작성한 요약과 태그를 보여 드려요.\n'
          '실제 AI 호출이나 비용은 발생하지 않아요.',
      confirmLabel: '데모 요약 실행',
      cancelLabel: '다음에',
    );
    if (!confirmed || !context.mounted) return;
    try {
      await library.summarizeDemo(id);
      if (context.mounted) notice(context, '데모 요약을 저장했어요.');
    } catch (e) {
      if (context.mounted) notice(context, failure(e));
    }
  }

  Future<void> original(BuildContext context, SavedLink link) async {
    if (link.sample != null) {
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('샘플 원문')),
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(26),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 650),
                  child: SelectionArea(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Pill('체험용으로 직접 작성한 자료'),
                        const SizedBox(height: 20),
                        Text(
                          link.title,
                          style: const TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w800,
                            height: 1.6,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          link.sample!.source,
                          style: const TextStyle(fontSize: 16, height: 2),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    } else {
      try {
        if (!await launchUrl(
          Uri.parse(link.url),
          mode: LaunchMode.externalApplication,
        )) {
          throw StateError('open');
        }
      } catch (_) {
        if (context.mounted) {
          notice(context, '원문을 열지 못했어요. 링크를 복사해 브라우저에서 열어 주세요.');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library,
    builder: (context, _) {
      final link = library.find(id);
      if (link != null && link.hasSummary && !link.summarySeen) {
        // The summary is on screen now; count the link as reviewed (D27).
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          try {
            if (await library.markSummarySeen(id) && context.mounted) {
              notice(context, '요약을 확인해서 확인한 링크로 표시했어요.');
            }
          } catch (_) {
            // Saving failed; the link simply stays unreviewed.
          }
        });
      }
      return Scaffold(
        appBar: AppBar(
          title: const Text('담아 둔 발견', style: TextStyle(fontSize: 16)),
          actions: link == null
              ? []
              : [
                  Pressable(
                    child: IconButton(
                      tooltip: '제목과 메모 수정',
                      onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        useSafeArea: true,
                        sheetAnimationStyle:
                            MediaQuery.disableAnimationsOf(context)
                            ? AnimationStyle.noAnimation
                            : null,
                        builder: (_) => EditSheet(library: library, link: link),
                      ),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  ),
                  Pressable(
                    child: IconButton(
                      tooltip: '삭제',
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () async {
                        final confirmed = await confirm(
                          context,
                          title: '보관함에서 삭제할까요?',
                          message: '저장된 메모와 요약도 함께 삭제돼요.',
                          confirmLabel: '삭제하기',
                          cancelLabel: '유지하기',
                          destructive: true,
                        );
                        if (confirmed) {
                          try {
                            await library.delete(id);
                            if (context.mounted) Navigator.pop(context);
                          } catch (e) {
                            if (context.mounted) notice(context, failure(e));
                          }
                        }
                      },
                    ),
                  ),
                ],
        ),
        body: link == null
            ? const Center(child: Text('삭제된 링크예요.'))
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LinkArt(link: link, height: 190),
                        const SizedBox(height: 24),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            Pill(link.source),
                            if (link.reviewed) const Pill('확인 완료'),
                          ],
                        ),
                        const SizedBox(height: 14),
                        SelectableText(
                          library.titleFor(link),
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            height: 1.6,
                            letterSpacing: -.6,
                          ),
                        ),
                        const SizedBox(height: 9),
                        Text(
                          '${link.createdAt.year}.${link.createdAt.month.toString().padLeft(2, '0')}.${link.createdAt.day.toString().padLeft(2, '0')}에 담았어요',
                          style: const TextStyle(fontSize: 12, color: muted),
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            Pressable(
                              child: OutlinedButton.icon(
                                onPressed: () => original(context, link),
                                icon: const Icon(
                                  Icons.open_in_new_rounded,
                                  size: 17,
                                ),
                                label: Text(
                                  link.sample != null ? '샘플 원문 보기' : '원문 열기',
                                ),
                              ),
                            ),
                            if (link.sample == null)
                              Pressable(
                                child: TextButton.icon(
                                  onPressed: () async {
                                    try {
                                      await Clipboard.setData(
                                        ClipboardData(text: link.url),
                                      );
                                      if (context.mounted) {
                                        notice(context, '링크를 복사했어요.');
                                      }
                                    } catch (_) {
                                      if (context.mounted) {
                                        notice(context, '링크를 복사하지 못했어요.');
                                      }
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.copy_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('링크 복사'),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        _Panel(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.auto_awesome_outlined,
                                    color: green,
                                    size: 22,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      link.hasSummary
                                          ? '핵심만 꺼내 보기'
                                          : '원하는 순간, 핵심만',
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              if (link.hasSummary) ...[
                                const Pill('데모 요약 · 실제 AI 결과 아님'),
                                const SizedBox(height: 18),
                                for (var i = 0; i < link.summary.length; i++)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 17),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '0${i + 1}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: green,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            link.summary[i],
                                            style: const TextStyle(
                                              fontSize: 14,
                                              height: 1.8,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                Wrap(
                                  spacing: 7,
                                  runSpacing: 7,
                                  children: [
                                    for (final tag in link.tags)
                                      _TagChip(
                                        tag: tag,
                                        favorite: library.isFavoriteTag(tag),
                                        onTap: () async {
                                          final added = !library.isFavoriteTag(
                                            tag,
                                          );
                                          try {
                                            await library.toggleFavoriteTag(
                                              tag,
                                            );
                                            if (context.mounted) {
                                              notice(
                                                context,
                                                added
                                                    ? '#$tag 를 보관함 필터에 추가했어요.'
                                                    : '#$tag 즐겨찾기를 해제했어요.',
                                              );
                                            }
                                          } catch (e) {
                                            if (context.mounted) {
                                              notice(context, failure(e));
                                            }
                                          }
                                        },
                                      ),
                                  ],
                                ),
                              ] else ...[
                                Text(
                                  link.sample != null
                                      ? '이 샘플의 핵심과 태그를 살펴보세요.\n요약 체험은 버튼을 눌러야 시작돼요.'
                                      : '링크는 안전하게 담아 두었어요.\n외부 링크의 실제 AI 요약은 아직 준비 중이에요.',
                                  style: const TextStyle(
                                    color: muted,
                                    height: 1.9,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 18),
                                SizedBox(
                                  width: double.infinity,
                                  child: Pressable(
                                    child: FilledButton.icon(
                                      onPressed: () => summarize(context, link),
                                      icon: const Icon(
                                        Icons.auto_awesome_outlined,
                                        size: 17,
                                      ),
                                      label: Text(
                                        link.sample != null
                                            ? 'AI 요약 체험'
                                            : 'AI 요약 안내',
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        if (link.note.isNotEmpty) ...[
                          const Text(
                            '나의 메모',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          SelectableText(
                            link.note,
                            style: const TextStyle(color: muted, height: 1.8),
                          ),
                          const SizedBox(height: 20),
                        ],
                        SizedBox(
                          width: double.infinity,
                          child: Pressable(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                try {
                                  await library.update(
                                    id,
                                    reviewed: !link.reviewed,
                                  );
                                } catch (e) {
                                  if (context.mounted) {
                                    notice(context, failure(e));
                                  }
                                }
                              },
                              icon: Icon(
                                link.reviewed
                                    ? Icons.check_circle_rounded
                                    : Icons.check_circle_outline_rounded,
                                size: 19,
                              ),
                              label: Text(
                                link.reviewed
                                    ? '확인 완료 · 미확인으로 바꾸기'
                                    : '확인한 링크로 표시',
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      );
    },
  );
}
