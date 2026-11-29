import 'package:flutter/material.dart';

class BroadcastCalendar extends StatefulWidget {
  const BroadcastCalendar({super.key, required this.initial});

  final DateTime initial;

  @override
  State<BroadcastCalendar> createState() => _BroadcastCalendarState();
}

class _BroadcastCalendarState extends State<BroadcastCalendar> {
  late DateTime month = DateTime(widget.initial.year, widget.initial.month);
  late DateTime selected = widget.initial;

  void moveMonth(int delta) {
    setState(() => month = DateTime(month.year, month.month + delta));
  }

  Future<void> chooseMonth() async {
    final next = await showDialog<DateTime>(
      context: context,
      builder: (context) => _MonthChooser(initial: month),
    );
    if (mounted && next != null) setState(() => month = next);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final offset = month.weekday % 7;
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    return AlertDialog(
      title: const Text('放送日を選ぶ'),
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      content: SizedBox(
        width: 310,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            IconButton(
              tooltip: '前の月',
              onPressed: month.year <= 1 && month.month == 1
                  ? null
                  : () => moveMonth(-1),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Flexible(
              child: TextButton(
                onPressed: chooseMonth,
                child: Text('${month.year}年 ${month.month}月 ▾',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ),
            IconButton(
              tooltip: '次の月',
              onPressed: month.year >= 9999 && month.month == 12
                  ? null
                  : () => moveMonth(1),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ]),
          Row(children: [
            for (final day in ['日', '月', '火', '水', '木', '金', '土'])
              Expanded(child: Center(child: Text(day))),
          ]),
          const SizedBox(height: 8),
          for (var week = 0; week < (offset + days + 6) ~/ 7; week++)
            Row(children: [
              for (var weekday = 0; weekday < 7; weekday++)
                Expanded(
                  child: dayCell(week * 7 + weekday + 1 - offset, days, colors),
                ),
            ]),
        ]),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('キャンセル'),
        ),
        FilledButton(
          onPressed:
              selected.year == month.year && selected.month == month.month
                  ? () => Navigator.pop(context, selected)
                  : null,
          child: const Text('決定'),
        ),
      ],
    );
  }

  Widget dayCell(int day, int maxDay, ColorScheme colors) {
    if (day < 1 || day > maxDay) return const SizedBox(height: 44);
    final date = DateTime(month.year, month.month, day);
    final active = DateUtils.isSameDay(selected, date);
    return Semantics(
      selected: active,
      child: TextButton(
        onPressed: () => setState(() => selected = date),
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 44),
          padding: EdgeInsets.zero,
          foregroundColor: active ? colors.onPrimary : colors.onSurface,
          backgroundColor: active ? colors.primary : null,
          shape: const CircleBorder(),
        ),
        child: Text('$day', semanticsLabel: '${month.month}月$day日'),
      ),
    );
  }
}

class _MonthChooser extends StatefulWidget {
  const _MonthChooser({required this.initial});

  final DateTime initial;

  @override
  State<_MonthChooser> createState() => _MonthChooserState();
}

class _MonthChooserState extends State<_MonthChooser> {
  late int year = widget.initial.year;
  late int month = widget.initial.month;
  late final years = FixedExtentScrollController(initialItem: year - 1);
  late final months = FixedExtentScrollController(initialItem: month - 1);

  @override
  void dispose() {
    years.dispose();
    months.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('年と月を選ぶ'),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        content: SizedBox(
          width: 290,
          height: 200,
          child: Row(children: [
            Expanded(
                child: wheel(years, 9999, '年', year,
                    (value) => setState(() => year = value))),
            Expanded(
                child: wheel(months, 12, '月', month,
                    (value) => setState(() => month = value))),
          ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('戻る'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, DateTime(year, month)),
            child: const Text('適用'),
          ),
        ],
      );

  Widget wheel(FixedExtentScrollController controller, int count, String unit,
      int selected, ValueChanged<int> onChanged) {
    final colors = Theme.of(context).colorScheme;
    return ListWheelScrollView.useDelegate(
      controller: controller,
      itemExtent: 40,
      physics: const FixedExtentScrollPhysics(),
      diameterRatio: 2.5,
      onSelectedItemChanged: (index) => onChanged(index + 1),
      childDelegate: ListWheelChildBuilderDelegate(
        childCount: count,
        builder: (context, index) => TextButton(
          onPressed: () => controller.jumpToItem(index),
          style: TextButton.styleFrom(
            backgroundColor:
                selected == index + 1 ? colors.primaryContainer : null,
            foregroundColor: colors.onPrimaryContainer,
          ),
          child:
              Text('${index + 1}$unit', style: const TextStyle(fontSize: 16)),
        ),
      ),
    );
  }
}
