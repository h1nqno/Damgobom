import 'package:flutter/material.dart';

import '../library.dart';
import 'design.dart';

// Month calendar of when links were saved. Days with saves get a dot; the
// selected day's links are listed below using the library's link card.
class CalendarView extends StatefulWidget {
  const CalendarView({
    super.key,
    required this.links,
    required this.card,
    required this.wide,
  });
  final List<SavedLink> links;
  final Widget Function(SavedLink link) card;
  final bool wide;
  @override
  State<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends State<CalendarView> {
  static const weekdays = ['일', '월', '화', '수', '목', '금', '토'];
  late DateTime day = DateUtils.dateOnly(DateTime.now());
  late DateTime month = DateTime(day.year, day.month);

  static DateTime savedOn(SavedLink link) =>
      DateUtils.dateOnly(link.createdAt.toLocal());

  void shift(int months) =>
      setState(() => month = DateTime(month.year, month.month + months));

  @override
  Widget build(BuildContext context) {
    final byDay = <DateTime, List<SavedLink>>{};
    for (final link in widget.links) {
      byDay.putIfAbsent(savedOn(link), () => []).add(link);
    }
    final today = DateUtils.dateOnly(DateTime.now());
    final lead = DateTime(month.year, month.month).weekday % 7; // Sunday = 0.
    final count = DateUtils.getDaysInMonth(month.year, month.month);
    final cells = [
      for (var i = 0; i < lead; i++) null,
      for (var d = 1; d <= count; d++) DateTime(month.year, month.month, d),
      for (var i = 0; i < (7 - (lead + count) % 7) % 7; i++) null,
    ];
    final selected = byDay[day] ?? const <SavedLink>[];
    return CustomScrollView(
      key: const PageStorageKey('calendar'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (widget.wide)
                      const Text(
                        'MY LITTLE LIBRARY',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 2,
                          color: muted,
                        ),
                      )
                    else
                      const Brand(),
                    const Spacer(),
                    const Pill('체험판'),
                  ],
                ),
                const SizedBox(height: 30),
                const Text(
                  '담아 온 날들',
                  style: TextStyle(
                    fontSize: 29,
                    fontWeight: FontWeight.w800,
                    height: 1.4,
                    letterSpacing: -1.2,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  '언제 무엇을 담았는지 날짜별로 돌아봐요.',
                  style: TextStyle(color: muted, fontSize: 13, height: 1.7),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${month.year}년 ${month.month}월',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Pressable(
                      child: IconButton(
                        tooltip: '이전 달',
                        onPressed: () => shift(-1),
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                    ),
                    Pressable(
                      child: IconButton(
                        tooltip: '다음 달',
                        onPressed: () => shift(1),
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final name in weekdays)
                      Expanded(
                        child: Center(
                          child: Text(
                            name,
                            style: const TextStyle(color: muted, fontSize: 12),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                for (var row = 0; row < cells.length; row += 7)
                  Row(
                    children: [
                      for (final date in cells.sublist(row, row + 7))
                        Expanded(
                          child: date == null
                              ? const SizedBox(height: 48)
                              : dayCell(
                                  date,
                                  byDay[date]?.length ?? 0,
                                  date == today,
                                ),
                        ),
                    ],
                  ),
                const SizedBox(height: 22),
                Wrap(
                  spacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${day.month}월 ${day.day}일 ${weekdays[day.weekday % 7]}요일',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${selected.length}개 담음',
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
            ),
          ),
        ),
        if (selected.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(24, 6, 24, 40),
              child: Text(
                '이 날 담은 링크가 없어요.',
                style: TextStyle(color: muted, fontSize: 13),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
            sliver: SliverList.builder(
              itemCount: selected.length,
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: widget.card(selected[index]),
              ),
            ),
          ),
      ],
    );
  }

  Widget dayCell(DateTime date, int saved, bool isToday) {
    final isSelected = date == day;
    return Semantics(
      button: true,
      selected: isSelected,
      label: '${date.month}월 ${date.day}일, 담은 링크 $saved개',
      child: ExcludeSemantics(
        child: Pressable(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => day = date),
            child: SizedBox(
              height: 48,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected ? green : null,
                      border: isToday && !isSelected
                          ? Border.all(color: green, width: 1.2)
                          : null,
                    ),
                    child: Text(
                      '${date.day}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: isSelected || isToday
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isSelected ? Colors.white : ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: saved > 0 ? green : Colors.transparent,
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
}
