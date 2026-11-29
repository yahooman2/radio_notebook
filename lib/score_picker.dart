import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class ScorePicker extends StatefulWidget {
  const ScorePicker({super.key, required this.initial});

  final int initial;

  @override
  State<ScorePicker> createState() => _ScorePickerState();
}

class _ScorePickerState extends State<ScorePicker> {
  late int hundreds = widget.initial ~/ 100;
  late int tens = widget.initial ~/ 10 % 10;
  late int ones = widget.initial % 10;
  late final hundredsWheel = FixedExtentScrollController(initialItem: hundreds);
  late final tensWheel = FixedExtentScrollController(initialItem: tens);
  late final onesWheel = FixedExtentScrollController(initialItem: ones);

  int get score => hundreds * 100 + tens * 10 + ones;

  void changeHundreds(int value) {
    if (hundreds == value) return;
    setState(() {
      hundreds = value;
      if (value == 1) {
        tens = 0;
        ones = 0;
        tensWheel.jumpToItem(0);
        onesWheel.jumpToItem(0);
      }
    });
  }

  @override
  void dispose() {
    hundredsWheel.dispose();
    tensWheel.dispose();
    onesWheel.dispose();
    super.dispose();
  }

  Widget digit(String label, int count, ValueChanged<int> onChanged,
          {FixedExtentScrollController? controller}) =>
      Expanded(
        child: Semantics(
          label: label,
          child: SizedBox(
            height: 126,
            child: count == 1
                ? const Center(child: Text('0', style: TextStyle(fontSize: 22)))
                : CupertinoPicker(
                    key: ValueKey(label),
                    scrollController: controller,
                    itemExtent: 38,
                    selectionOverlay: null,
                    onSelectedItemChanged: onChanged,
                    children: List.generate(
                        count, (digit) => Center(child: Text('$digit'))),
                  ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: const Text('点数'),
        content: SizedBox(
          width: 250,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$score点',
                style: Theme.of(context).textTheme.headlineSmall,
                semanticsLabel: '選択中の点数 $score点'),
            const SizedBox(height: 10),
            Stack(alignment: Alignment.center, children: [
              Positioned(
                left: 0,
                right: 0,
                child: Container(
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xffe2f2fa),
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              Row(children: [
                digit('百の位', 2, changeHundreds, controller: hundredsWheel),
                digit('十の位', hundreds == 1 ? 1 : 10,
                    (value) => setState(() => tens = value),
                    controller: tensWheel),
                digit('一の位', hundreds == 1 ? 1 : 10,
                    (value) => setState(() => ones = value),
                    controller: onesWheel),
              ]),
            ]),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('キャンセル')),
          FilledButton(
              onPressed: () => Navigator.pop(context, score),
              child: const Text('決定')),
        ],
      );
}
