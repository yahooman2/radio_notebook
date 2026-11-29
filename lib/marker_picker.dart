import 'package:flutter/material.dart';

class MarkerPicker extends StatefulWidget {
  const MarkerPicker({super.key, required this.initial});

  final String initial;

  static (int, int)? parse(String value) {
    final match = RegExp(r'^([0-9]{2}):([0-5][0-9])$').firstMatch(value);
    return match == null ? null : (int.parse(match[1]!), int.parse(match[2]!));
  }

  static String format(int minutes, int seconds) =>
      '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';

  @override
  State<MarkerPicker> createState() => _MarkerPickerState();
}

class _MarkerPickerState extends State<MarkerPicker> {
  late final initial = MarkerPicker.parse(widget.initial) ?? (0, 0);
  late int minutes = initial.$1;
  late int seconds = initial.$2;
  late final minuteWheel = FixedExtentScrollController(initialItem: minutes);
  late final secondWheel = FixedExtentScrollController(initialItem: seconds);

  @override
  void dispose() {
    minuteWheel.dispose();
    secondWheel.dispose();
    super.dispose();
  }

  Widget wheel(String label, int count, FixedExtentScrollController controller,
          ValueChanged<int> change) =>
      Expanded(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(label),
          SizedBox(
            height: 154,
            child: ListWheelScrollView.useDelegate(
              controller: controller,
              physics: const FixedExtentScrollPhysics(),
              itemExtent: 34,
              onSelectedItemChanged: change,
              childDelegate: ListWheelChildBuilderDelegate(
                childCount: count,
                builder: (context, index) => TextButton(
                  onPressed: () => controller.animateToItem(index,
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOut),
                  child: Text(index.toString().padLeft(2, '0')),
                ),
              ),
            ),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: const Text('時刻の目印を選ぶ'),
        content: SizedBox(
          width: 250,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(MarkerPicker.format(minutes, seconds),
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Row(children: [
              wheel('分', 100, minuteWheel,
                  (value) => setState(() => minutes = value)),
              wheel('秒', 60, secondWheel,
                  (value) => setState(() => seconds = value)),
            ]),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('キャンセル')),
          TextButton(
              onPressed: () => Navigator.pop(context, ''),
              child: const Text('クリア')),
          FilledButton(
              onPressed: () =>
                  Navigator.pop(context, MarkerPicker.format(minutes, seconds)),
              child: const Text('決定')),
        ],
      );
}
