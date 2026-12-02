import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radio_notebook/main.dart';
import 'package:radio_notebook/marker_picker.dart';
import 'package:radio_notebook/notebook_data.dart';

import 'notebook_test.dart'
    show MemoryStorage, fixture, idea, memo, program, segment, switchTab;

const legacy = Entry(
    id: 'legacy',
    body: '旧版のブックマーク',
    programId: 'p',
    segmentId: 's',
    tags: ['旧タグ', '放送'],
    insight: '旧版のメモ',
    marker: '番組開始から約15分',
    airDate: '2026-11-28',
    favorite: true,
    highlight: true,
    url: 'https://example.com/broadcast');
const legacyProgram = Program('p', '深夜ラジオ', favorite: true);
final legacyData =
    fixture.copyWith(programs: [legacyProgram], memos: [memo, legacy]);

Future<void> boot(WidgetTester tester, MemoryStorage storage) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(RadioNotebook(storage: storage));
  await tester.pumpAndSettle();
}

Future<void> openBookmark(WidgetTester tester, String title) async {
  await switchTab(tester, 'ブックマーク');
  await tester.tap(find.text(title));
  await tester.pumpAndSettle();
}

Future<void> verifyJapaneseComposition(
    WidgetTester tester, Finder field) async {
  await tester.showKeyboard(field);
  final editor = tester.state<EditableTextState>(
    find.descendant(of: field, matching: find.byType(EditableText)),
  );
  const composing = TextEditingValue(
    text: 'あいなななうえ',
    composing: TextRange(start: 2, end: 5),
    selection: TextSelection.collapsed(offset: 5),
  );
  tester.testTextInput.updateEditingValue(composing);
  await tester.pumpAndSettle();
  expect(editor.widget.controller.value, composing);
  expect(editor.renderEditable.selection, composing.selection);
  final caret =
      editor.renderEditable.getLocalRectForCaret(const TextPosition(offset: 5));
  expect(
      caret.left,
      greaterThan(editor.renderEditable
          .getLocalRectForCaret(const TextPosition(offset: 4))
          .left));
  expect(
      caret.left,
      lessThan(editor.renderEditable
          .getLocalRectForCaret(const TextPosition(offset: 6))
          .left));

  const committed = TextEditingValue(
      text: 'あい七うえ', selection: TextSelection.collapsed(offset: 3));
  tester.testTextInput.updateEditingValue(committed);
  await tester.pumpAndSettle();
  expect(editor.widget.controller.value, committed);
  expect(editor.renderEditable.selection, committed.selection);
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('home places register buttons side by side in landscape',
      (tester) async {
    await boot(tester, MemoryStorage(fixture.encode()));
    tester.view.physicalSize = const Size(844, 390);
    tester.view.padding = const FakeViewPadding(left: 47, right: 43, bottom: 21);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('ブックマークを登録')).dy,
        tester.getTopLeft(find.text('ネタを書く')).dy);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home and list headings share a size and empty rows align',
      (tester) async {
    await boot(tester, MemoryStorage());
    final homeTitle = find.text('番組');
    expect(tester.widget<Text>(homeTitle).style!.fontSize, 16);
    final homeHeading = find
        .ancestor(
            of: homeTitle,
            matching: find.byWidgetPredicate((widget) =>
                widget is Container &&
                (widget.decoration is BoxDecoration) &&
                (widget.decoration! as BoxDecoration).color == chromeBlue))
        .first;
    final headingSize = tester.getSize(homeHeading);
    final positions = <(Offset, Rect)>[];
    for (final (tab, message) in [
      ('ブックマーク', '該当するブックマークはありません'),
      ('ネタ帳', '該当するネタはありません'),
      ('神回', '該当する神回はありません'),
    ]) {
      await switchTab(tester, tab);
      final heading = find
          .ancestor(
              of: find.text(tab),
              matching: find.byWidgetPredicate((widget) =>
                  widget is Container &&
                  (widget.decoration is BoxDecoration) &&
                  (widget.decoration! as BoxDecoration).color == chromeBlue))
          .first;
      expect(tester.getSize(heading), headingSize);
      expect(
          tester
              .widget<Text>(
                  find.descendant(of: heading, matching: find.text(tab)))
              .style,
          headingStyle);
      final emptyFrame =
          find.ancestor(of: find.text(message), matching: find.byType(Surface));
      positions.add(
          (tester.getTopLeft(find.text('0件')), tester.getRect(emptyFrame)));
    }
    expect(positions, everyElement(positions.first));
  });

  testWidgets('program count and detail delete safely preserve idea text',
      (tester) async {
    final storage = MemoryStorage(legacyData.encode());
    await boot(tester, storage);
    expect(find.text('1件'), findsOneWidget);
    expect(find.text('あの夜の笑いと、自分のエピソードを一行から。'), findsOneWidget);
    expect(
        find.byWidgetPredicate((widget) =>
            widget is Image &&
            widget.semanticLabel == 'ラジオネタ帳' &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName == 'web/brand/wordmark.png'),
        findsOneWidget);
    await tapVisible(tester, find.text(program.name));
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(BackButton), findsOneWidget);
    expect(find.text('コピー'), findsNothing);
    await tapVisible(tester, find.byTooltip('削除'));
    expect(find.textContaining('ブックマーク2件'), findsOneWidget);
    await tapVisible(tester, find.text('キャンセル'));
    expect(find.text(program.name), findsOneWidget);
    await tapVisible(tester, find.byTooltip('削除'));
    await tapVisible(tester, find.text('削除する'));
    expect(find.text('0件'), findsOneWidget);
    final saved = NotebookData.decode(storage.value!);
    expect(saved.programs, isEmpty);
    expect(saved.segments, isEmpty);
    expect(saved.memos, isEmpty);
    expect(saved.ideas.single.body, idea.body);
    expect(saved.ideas.single.programId, isNull);
    expect(saved.ideas.single.sourceMemoId, isNull);
  });

  testWidgets('highlight score is edited with the slider and restored',
      (tester) async {
    final storage = MemoryStorage(legacyData.encode());
    await boot(tester, storage);
    await switchTab(tester, '神回');
    await tapVisible(tester, find.text(legacy.body));
    final finder = find.byType(Slider);
    expect(tester.widget<Slider>(finder).divisions, 20);
    expect(tester.widget<Slider>(finder).label, isNull);
    await tester.ensureVisible(finder);
    final track = tester.getRect(finder);
    await tester.tapAt(Offset(track.right - 5, track.center.dy));
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(finder).value, 100);
    await tapVisible(tester, find.text('保存'));
    final saved = NotebookData.decode(storage.value!);
    expect(saved.memo(legacy.id)!.score, 100);
    expect(find.text('100点'), findsOneWidget);
    await tapVisible(tester, find.text(legacy.body));
    await tester.ensureVisible(finder);
    final nextTrack = tester.getRect(finder);
    await tester.tapAt(Offset(nextTrack.left + 5, nextTrack.center.dy));
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(finder).value, 0);
    await tapVisible(tester, find.text('保存'));
    expect(NotebookData.decode(storage.value!).memo(legacy.id)!.score, 0);
    await tapVisible(tester, find.text(legacy.body));
    await tapVisible(tester, find.widgetWithText(TextButton, '0点'));
    expect(find.widgetWithText(AlertDialog, '点数'), findsOneWidget);
    expect(find.text('百の位'), findsNothing);
    expect(find.text('十の位'), findsNothing);
    expect(find.text('一の位'), findsNothing);
    final tens = find.byKey(const ValueKey('十の位'));
    final ones = find.byKey(const ValueKey('一の位'));
    tester.widget<CupertinoPicker>(tens).scrollController!.jumpToItem(7);
    await tester.pumpAndSettle();
    tester.widget<CupertinoPicker>(ones).scrollController!.jumpToItem(3);
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('決定'));
    expect(find.widgetWithText(TextButton, '73点'), findsOneWidget);
    await tapVisible(tester, find.text('保存'));
    expect(NotebookData.decode(storage.value!).memo(legacy.id)!.score, 73);
    await tapVisible(tester, find.text(legacy.body));
    await tapVisible(tester, find.widgetWithText(TextButton, '73点'));
    final hundreds = find.byKey(const ValueKey('百の位'));
    tester.widget<CupertinoPicker>(hundreds).scrollController!.jumpToItem(1);
    await tester.pumpAndSettle();
    expect(tens, findsNothing);
    expect(ones, findsNothing);
    await tapVisible(tester, find.text('決定'));
    expect(find.widgetWithText(TextButton, '100点'), findsOneWidget);
  });

  testWidgets('score slider follows the highlight toggle on the entry form',
      (tester) async {
    await boot(tester, MemoryStorage(legacyData.encode()));
    await switchTab(tester, 'ブックマーク');
    await tapVisible(tester, find.text('登録'));
    final toggle = find.widgetWithText(FilterChip, '神回に登録');
    final slider = find.byType(Slider);
    expect(slider, findsNothing);
    await tapVisible(tester, toggle);
    expect(slider, findsOneWidget);
    expect(tester.getTopLeft(slider).dy,
        greaterThan(tester.getBottomLeft(toggle).dy));
    await tapVisible(tester, toggle);
    expect(slider, findsNothing);
    await tapVisible(tester, find.text('キャンセル'));
    await switchTab(tester, '神回');
    await tapVisible(tester, find.text('登録'));
    expect(tester.widget<FilterChip>(toggle).selected, isTrue);
    expect(slider, findsOneWidget);
  });

  testWidgets('sort switches order without changing manual order or filters',
      (tester) async {
    final storage = MemoryStorage(legacyData.copyWith(memos: [
      const Entry(
          id: 'unknown', body: '未採点の記録', programId: 'p', highlight: true),
      Entry(
          id: 'low',
          body: '低い点の記録',
          programId: 'p',
          highlight: true,
          score: 0,
          airDate: '2026-11-27',
          createdAt: DateTime.utc(2026, 11, 28),
          favorite: true),
      Entry(
          id: 'high',
          body: '高い点の記録',
          programId: 'p',
          highlight: true,
          score: 100,
          airDate: '2026-11-26',
          createdAt: DateTime.utc(2026, 11, 29)),
    ], ideas: []).encode());
    await boot(tester, storage);
    await switchTab(tester, '神回');
    double top(String body) => tester.getTopLeft(find.text(body)).dy;
    final original = storage.value;
    Future<void> select(String label) async {
      await tapVisible(tester, find.byTooltip('並び替え'));
      expect(find.text('手動の並び順'), findsNothing);
      await tapVisible(tester, find.widgetWithText(ListTile, label));
      expect(find.widgetWithText(InputChip, label), findsOneWidget);
    }

    await select('点数が高い順');
    expect(top('高い点の記録'), lessThan(top('低い点の記録')));
    expect(top('低い点の記録'), lessThan(top('未採点の記録')));
    await select('点数が低い順');
    expect(top('低い点の記録'), lessThan(top('高い点の記録')));
    await select('登録日時が新しい順');
    expect(top('高い点の記録'), lessThan(top('低い点の記録')));
    await select('登録日時が古い順');
    expect(top('低い点の記録'), lessThan(top('高い点の記録')));
    await tapVisible(tester, find.byTooltip('並び替えを解除'));
    expect(find.byType(InputChip), findsNothing);
    expect(top('未採点の記録'), lessThan(top('低い点の記録')));
    expect(storage.value, original);
    await switchTab(tester, 'ブックマーク');
    expect(tester.getCenter(find.byTooltip('並び替え')).dx,
        lessThan(tester.getCenter(find.byTooltip('お気に入りのみ')).dx));
    await select('登録日時が新しい順');
    expect(top('高い点の記録'), lessThan(top('低い点の記録')));
    await select('放送日が新しい順');
    expect(top('低い点の記録'), lessThan(top('高い点の記録')));
    expect(top('高い点の記録'), lessThan(top('未採点の記録')));
    await select('放送日が古い順');
    expect(top('高い点の記録'), lessThan(top('低い点の記録')));
    expect(top('低い点の記録'), lessThan(top('未採点の記録')));
    await tapVisible(tester, find.byTooltip('お気に入りのみ'));
    expect(find.text('高い点の記録'), findsNothing);
    expect(find.text('低い点の記録'), findsOneWidget);
    await switchTab(tester, 'ネタ帳');
    await tapVisible(tester, find.byTooltip('並び替え'));
    expect(find.text('登録日時が新しい順'), findsOneWidget);
    expect(find.text('点数が高い順'), findsNothing);
    expect(find.text('放送日が新しい順'), findsNothing);
  });

  testWidgets('iOS composition caret stays beside the character at a soft wrap',
      (tester) async {
    final text = List.filled(40, 'あ').join();
    final controller = NotebookEditingController(text: text);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                    width: 160,
                    child: NotebookTextField(
                        controller: controller,
                        label: 'ネタ本文',
                        minLines: 5,
                        maxLines: 8))))));
    await tester.showKeyboard(find.byType(TextField));
    final render = tester
        .state<EditableTextState>(find.byType(EditableText))
        .renderEditable;
    Rect caretAt(int offset, TextAffinity affinity) => render
        .getLocalRectForCaret(TextPosition(offset: offset, affinity: affinity));
    final wrap = List.generate(text.length - 1, (index) => index + 1)
        .firstWhere((offset) =>
            caretAt(offset, TextAffinity.upstream).top <
            caretAt(offset, TextAffinity.downstream).top);
    final pending = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: wrap),
        composing: TextRange(start: wrap - 1, end: wrap));
    tester.testTextInput.updateEditingValue(pending);
    await tester.pumpAndSettle();
    expect(controller.value.composing, pending.composing);
    expect(controller.text, text);
    expect(render.selection!.extentOffset, wrap);
    expect(render.getLocalRectForCaret(render.selection!.extent),
        caretAt(wrap, TextAffinity.upstream));
    expect(render.getLocalRectForCaret(render.selection!.extent).top,
        lessThan(caretAt(wrap, TextAffinity.downstream).top));

    final committed = pending.copyWith(composing: TextRange.empty);
    tester.testTextInput.updateEditingValue(committed);
    await tester.pumpAndSettle();
    expect(controller.value.composing, TextRange.empty);
    expect(controller.text, committed.text);
    expect(render.selection!.extentOffset, wrap);
    expect(render.getLocalRectForCaret(render.selection!.extent),
        caretAt(wrap, TextAffinity.upstream));

    const withNewline = TextEditingValue(
        text: 'あ\nい',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 2));
    tester.testTextInput.updateEditingValue(withNewline);
    await tester.pumpAndSettle();
    expect(controller.value, withNewline);
    expect(render.getLocalRectForCaret(render.selection!.extent).top,
        greaterThan(caretAt(1, TextAffinity.downstream).top));
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

  for (final (tab, label) in [('ネタ帳', 'ネタ本文'), ('ブックマーク', 'どこが面白かったか')]) {
    testWidgets('$tab retains the form and IME cursor when rotated',
        (tester) async {
      await boot(tester, MemoryStorage(legacyData.encode()));
      await switchTab(tester, tab);
      await tapVisible(
          tester, find.text(tab == 'ネタ帳' ? idea.body : legacy.body));
      final field = find.byWidgetPredicate(
          (widget) => widget is NotebookTextField && widget.label == label);
      final input =
          find.descendant(of: field, matching: find.byType(TextField));
      await tapVisible(tester, input);
      const pending = TextEditingValue(
          text: 'あいななうえ',
          composing: TextRange(start: 2, end: 4),
          selection: TextSelection.collapsed(offset: 4));
      tester.testTextInput.updateEditingValue(pending);
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(844, 390);
      tester.view.padding =
          const FakeViewPadding(left: 47, right: 47, bottom: 21);
      tester.view.viewPadding = tester.view.padding;
      tester.view.viewInsets = const FakeViewPadding(bottom: 120);
      await tester.pumpAndSettle();
      final editor = tester.state<EditableTextState>(
          find.descendant(of: input, matching: find.byType(EditableText)));
      expect(editor.widget.controller.value, pending);
      expect(editor.widget.focusNode.hasFocus, isTrue);
      expect(editor.renderEditable.selection, pending.selection);
      await tester.ensureVisible(input);
      await tester.pumpAndSettle();
      expect(tester.getRect(input).left, greaterThanOrEqualTo(47));
      expect(tester.getRect(input).bottom, lessThanOrEqualTo(270));
      await verifyJapaneseComposition(tester, input);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.resetPadding();
      tester.view.resetViewPadding();
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(editor.widget.controller.text, 'あい七うえ');
      await tapVisible(tester, find.text('保存'));
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('menu exposes ChatGPT import and both backup actions', (tester) async {
    await boot(tester, MemoryStorage(legacyData.encode()));
    await tester.tap(find.byTooltip('取り込み・バックアップ'));
    await tester.pumpAndSettle();
    expect(find.byType(PopupMenuItem<String>), findsNWidgets(3));
    expect(find.text('ChatGPTから取り込む'), findsOneWidget);
    expect(find.text('バックアップを取得'), findsOneWidget);
    expect(find.text('バックアップから復元'), findsOneWidget);
    expect(find.text('番組・場面の管理'), findsNothing);
  });

  testWidgets('clock has no instructional text and opens the existing picker',
      (tester) async {
    await boot(tester, MemoryStorage(legacyData.encode()));
    await tester.tap(find.text('ブックマークを登録'));
    await tester.pumpAndSettle();
    expect(find.text('分と秒を選ぶ'), findsNothing);
    await tapVisible(tester, find.byIcon(Icons.schedule_rounded));
    expect(find.byType(MarkerPicker), findsOneWidget);
  });

  for (final (tab, opening, fieldLabel, content) in [
    ('ホーム', '番組を登録', '番組名', '深夜ラジオ・新版'),
    ('ホーム', 'ブックマークを登録', '一行の要約', 'ラジオの一行メモ'),
    ('ホーム', 'ブックマークを登録', 'どこが面白かったか', '一行目\n二行目の面白さ'),
    ('ホーム', 'ネタを書く', 'ネタ本文', 'ネタの一行目\n続きの日本語の文章'),
    ('ブックマーク', '', '本文を検索', 'ラジオ'),
    ('ネタ帳', '', '本文を検索', 'ネタ'),
    ('神回', '', '本文を検索', '面白い神回'),
  ]) {
    testWidgets(
        '$tab $fieldLabel accepts Japanese without field scrollbars or spellcheck decorations',
        (tester) async {
      await boot(tester, MemoryStorage(legacyData.encode()));
      await switchTab(tester, tab);
      if (opening.isNotEmpty) {
        await tapVisible(tester, find.text(opening));
      }
      final field = find.byWidgetPredicate((widget) =>
          widget is NotebookTextField && widget.label == fieldLabel);
      final textField =
          find.descendant(of: field, matching: find.byType(TextField));
      await tapVisible(tester, textField);
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pumpAndSettle();
      await tapVisible(tester, textField);
      await verifyJapaneseComposition(tester, textField);
      await tester.enterText(textField, content);
      await tester.pumpAndSettle();
      final input = tester.widget<TextField>(textField);
      expect(input.controller?.text, content);
      expect(input.autocorrect, isFalse);
      expect(input.enableSuggestions, isFalse);
      expect(input.spellCheckConfiguration?.spellCheckEnabled, isFalse);
      expect(find.descendant(of: field, matching: find.byType(Scrollbar)),
          findsNothing);
      expect(tester.getBottomLeft(textField).dy, lessThanOrEqualTo(524));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
      'scene name input accepts Japanese and retains the chosen program',
      (tester) async {
    final storage = MemoryStorage(legacyData.encode());
    await boot(tester, storage);
    await tapVisible(tester, find.text(program.name));
    await tapVisible(tester, find.text('場面を登録'));
    final field = find.byType(TextField);
    await verifyJapaneseComposition(tester, field);
    await tester.enterText(field, '日本語の新しい場面');
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).autocorrect, isFalse);
    await tapVisible(tester, find.text('保存'));
    expect(
        NotebookData.decode(storage.value!).segmentsFor(program.id).last.name,
        '日本語の新しい場面');
  });

  for (final (tab, title, labels) in [
    ('ネタ帳', idea.body, ['ネタ本文']),
    ('ブックマーク', legacy.body, ['一行の要約', 'どこが面白かったか']),
    ('神回', legacy.body, ['一行の要約', 'どこが面白かったか']),
  ]) {
    testWidgets(
        '$tab detail keeps the caret at the active Japanese conversion range',
        (tester) async {
      await boot(tester, MemoryStorage(legacyData.encode()));
      await switchTab(tester, tab);
      await tapVisible(tester, find.text(title));
      for (final label in labels) {
        final field = find.byWidgetPredicate(
            (widget) => widget is NotebookTextField && widget.label == label);
        final input =
            find.descendant(of: field, matching: find.byType(TextField));
        await tapVisible(tester, input);
        await verifyJapaneseComposition(tester, input);
      }
    });
  }

  for (final tab in ['ネタ帳', '神回']) {
    testWidgets('$tab reorders whole cards and saves their order',
        (tester) async {
      const first =
          Entry(id: 'first', body: '最初のカード', programId: 'p', highlight: true);
      const second =
          Entry(id: 'second', body: '次のカード', programId: 'p', highlight: true);
      final storage = MemoryStorage(legacyData.copyWith(
          ideas: [first, second], memos: [first, memo, second]).encode());
      await boot(tester, storage);
      await switchTab(tester, tab);
      if (tab == '神回') expect(find.text(program.name), findsNWidgets(2));
      final start = tester.getCenter(find.text(first.body));
      final end =
          tester.getCenter(find.text(second.body)) + const Offset(0, 36);
      final finger = await tester.startGesture(start);
      await tester.pump(const Duration(milliseconds: 650));
      await finger.moveTo(Offset.lerp(start, end, 0.5)!);
      await tester.pump(const Duration(milliseconds: 70));
      await finger.moveTo(end);
      await tester.pumpAndSettle();
      await finger.up();
      await tester.pumpAndSettle();
      final saved = NotebookData.decode(storage.value!);
      expect((tab == '神回' ? saved.memos : saved.ideas).map((item) => item.id),
          tab == '神回' ? [second.id, memo.id, first.id] : [second.id, first.id]);
    });
  }
  for (final (input, expected) in <(String, (int, int)?)>[
    ('00:00', (0, 0)),
    ('09:08', (9, 8)),
    ('99:59', (99, 59)),
    ('01:60', null),
    ('1:05', null),
    ('100:00', null),
    ('番組開始から約15分', null),
    ('０１:１０', null),
  ]) {
    test('marker picker validates stored value $input', () {
      expect(MarkerPicker.parse(input), expected);
      if (expected != null)
        expect(MarkerPicker.format(expected.$1, expected.$2), input);
    });
  }

  for (final (tab, title, fragment) in [
    ('ネタ帳', idea.body, '店舗'),
    ('ブックマーク', memo.body, '勘違い'),
  ]) {
    testWidgets('$tab matches a partial body and hides nonmatches',
        (tester) async {
      await boot(tester, MemoryStorage(legacyData.encode()));
      await switchTab(tester, tab);
      await tester.enterText(find.byType(TextField), fragment);
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      expect(find.text(legacy.body), findsNothing);
      await tester.enterText(find.byType(TextField), '無関係な検索語');
      await tester.pumpAndSettle();
      expect(find.text(title), findsNothing);
    });
    testWidgets('$tab matches a complete body with surrounding spaces',
        (tester) async {
      await boot(tester, MemoryStorage(legacyData.encode()));
      await switchTab(tester, tab);
      await tester.enterText(find.byType(TextField), ' $title ');
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      expect(find.text('1件'), findsOneWidget);
    });
  }

  testWidgets(
      'bookmark heart filter is inline with the count and hides other entries',
      (tester) async {
    await boot(tester, MemoryStorage(legacyData.encode()));
    await switchTab(tester, 'ブックマーク');
    final heart = find.byTooltip('お気に入りのみ');
    expect(find.text('お気に入りのみ'), findsNothing);
    expect(tester.getCenter(heart).dy,
        closeTo(tester.getCenter(find.text('2件')).dy, 1));
    expect(tester.getCenter(heart).dx,
        greaterThan(tester.getCenter(find.text('2件')).dx));
    await tester.tap(heart);
    await tester.pumpAndSettle();
    expect(find.text(legacy.body), findsOneWidget);
    expect(find.text(memo.body), findsNothing);
  });

  testWidgets(
      'idea heart filter can be toggled without changing saved favorites',
      (tester) async {
    final saved = legacyData.encode();
    final storage = MemoryStorage(saved);
    await boot(tester, storage);
    await switchTab(tester, 'ネタ帳');
    final heart = find.byTooltip('お気に入りのみ');
    await tester.tap(heart);
    await tester.pumpAndSettle();
    expect(find.text(idea.body), findsNothing);
    await tester.tap(heart);
    await tester.pumpAndSettle();
    expect(find.text(idea.body), findsOneWidget);
    expect(storage.value, saved);
  });

  testWidgets(
      'home shows saved programs without hearts and opens scene management',
      (tester) async {
    final saved = legacyData.encode();
    final storage = MemoryStorage(saved);
    await boot(tester, storage);
    expect(find.text(program.name), findsOneWidget);
    expect(find.text('番組を登録'), findsOneWidget);
    expect(find.byIcon(Icons.favorite_border_rounded), findsNothing);
    await tester.tap(find.text(program.name));
    await tester.pumpAndSettle();
    expect(find.text(segment.name), findsOneWidget);
    expect(storage.value, saved);
  });

  testWidgets('highlight tab and its detail expose no heart controls',
      (tester) async {
    await boot(tester, MemoryStorage(legacyData.encode()));
    await switchTab(tester, '神回');
    expect(find.byIcon(Icons.favorite_border_rounded), findsNothing);
    expect(find.byIcon(Icons.favorite_rounded), findsNothing);
    await tester.tap(find.text(legacy.body));
    await tester.pumpAndSettle();
    expect(find.byTooltip('お気に入りのみ'), findsNothing);
    expect(find.byIcon(Icons.favorite_rounded), findsNothing);
  });

  testWidgets('highlights show the empty message on first opening',
      (tester) async {
    await boot(tester, MemoryStorage());
    await switchTab(tester, '神回');
    expect(find.text('0件'), findsOneWidget);
    expect(find.text('該当する神回はありません'), findsOneWidget);
  });

  testWidgets(
      'highlight search shares its size with the other tabs and updates the matching count',
      (tester) async {
    await boot(tester, MemoryStorage(legacyData.encode()));
    final search = find.byType(TextField);
    await switchTab(tester, 'ブックマーク');
    final searchSize = tester.getSize(search);
    await switchTab(tester, 'ネタ帳');
    expect(tester.getSize(search), searchSize);
    expect(
        tester.getSize(find.byType(DropdownButtonFormField<IdeaStatus>)).width,
        142);
    await switchTab(tester, '神回');
    expect(tester.getSize(search), searchSize);
    expect(find.text('1件'), findsOneWidget);
    await tester.enterText(search, '旧版の');
    await tester.pumpAndSettle();
    expect(find.text(legacy.body), findsOneWidget);
    expect(find.text('1件'), findsOneWidget);
    await tester.enterText(search, '無関係な検索語');
    await tester.pumpAndSettle();
    expect(find.text(legacy.body), findsNothing);
    expect(find.text('0件'), findsOneWidget);
    expect(find.text('該当する神回はありません'), findsOneWidget);
    expect(find.byTooltip('お気に入りのみ'), findsNothing);
  });

  testWidgets(
      'program management shortcut opens the selected programs bookmarks',
      (tester) async {
    await boot(tester, MemoryStorage(legacyData.encode()));
    await tester.tap(find.text(program.name));
    await tester.pumpAndSettle();
    await tester.tap(find.text('この番組のブックマーク'));
    await tester.pumpAndSettle();
    expect(find.text(legacy.body), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1);
  });

  testWidgets(
      'existing stored metadata survives editing a bookmark and reloading',
      (tester) async {
    final saved = legacyData.encode();
    final storage = MemoryStorage(saved);
    await boot(tester, storage);
    await openBookmark(tester, legacy.body);
    expect(storage.value, saved);
    await tapVisible(tester, find.text(legacy.marker));
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('保存'));
    final restored = NotebookData.decode(storage.value!);
    expect(restored.memos.last.toJson(), legacy.toJson());
    expect(restored.programs.single.favorite, isTrue);
    expect(restored.ideas.single.toJson(), idea.toJson());
  });

  testWidgets('marker selection stores only the formatted numeric value',
      (tester) async {
    final storage = MemoryStorage(legacyData.encode());
    await boot(tester, storage);
    await openBookmark(tester, legacy.body);
    await tapVisible(tester, find.text(legacy.marker));
    expect(find.byType(ListWheelScrollView), findsNWidgets(2));
    expect(
        find.descendant(
            of: find.byType(MarkerPicker), matching: find.byType(TextField)),
        findsNothing);
    final minute = find.byType(ListWheelScrollView).first;
    await tester.tap(find.descendant(of: minute, matching: find.text('01')));
    await tester.pumpAndSettle();
    expect(find.text('01:00'), findsOneWidget);
    await tester.tap(find.text('決定'));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('保存'));
    expect(NotebookData.decode(storage.value!).memos.last.marker, '01:00');
  });

  testWidgets(
      'new bookmark scene options start with episode then unselected then custom',
      (tester) async {
    await boot(tester, MemoryStorage(legacyData.encode()));
    await tester.tap(find.text('ブックマークを登録'));
    await tester.pumpAndSettle();
    final scene = tester.widget<DropdownButton<String>>(
        find.byType(DropdownButton<String>).last);
    final defaultId = legacyData.withEpisodeSegments().episodeFor('p');
    expect(scene.value, defaultId);
    expect(
        scene.items!.map((item) => item.value), [defaultId, null, segment.id]);
  });

  testWidgets('existing unselected scene remains unset when saved',
      (tester) async {
    const unselected = Entry(id: 'none', body: '場面未選択', programId: 'p');
    final saved = legacyData.copyWith(memos: [memo, unselected]);
    final storage = MemoryStorage(saved.encode());
    await boot(tester, storage);
    await openBookmark(tester, unselected.body);
    await tapVisible(tester, find.text('保存'));
    expect(NotebookData.decode(storage.value!).memos.last.segmentId, isNull);
  });

  testWidgets(
      'bookmark copies its body and keeps its other details out of the clipboard',
      (tester) async {
    String? text;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData')
        text = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await boot(tester, MemoryStorage(legacyData.encode()));
    await openBookmark(tester, legacy.body);
    await tester.tap(find.text('コピー'));
    await tester.pumpAndSettle();
    expect(text, legacy.body);
  });

  testWidgets(
      'dismissed trash confirmation leaves the complete record untouched',
      (tester) async {
    final saved = legacyData.encode();
    final storage = MemoryStorage(saved);
    await boot(tester, storage);
    await openBookmark(tester, legacy.body);
    await tester.tap(find.byTooltip('削除'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, legacy.body), findsOneWidget);
    expect(storage.value, saved);
  });

  testWidgets(
      'keyboard inset leaves the lower bookmark input visible and editable',
      (tester) async {
    await boot(tester, MemoryStorage(legacyData.encode()));
    await openBookmark(tester, legacy.body);
    tester.view.viewInsets = const FakeViewPadding(bottom: 324);
    await tester.pumpAndSettle();
    final field = find.byType(TextField).last;
    await tapVisible(tester, field);
    await tester.enterText(field, 'キーボード表示後の日本語');
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(field).dy, lessThanOrEqualTo(520));
    expect(find.text('キーボード表示後の日本語'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('selected tab icons are filled and the star keeps its yellow',
      (tester) async {
    await boot(tester, MemoryStorage(legacyData.encode()));
    for (final (tab, icon, color) in [
      ('ホーム', Icons.home_rounded, blue),
      ('ブックマーク', Icons.bookmark_rounded, blue),
      ('ネタ帳', Icons.edit_rounded, blue),
      ('神回', Icons.star_rounded, starInk),
    ]) {
      await switchTab(tester, tab);
      final navbar = find.byType(NavigationBar);
      final selected = find.descendant(of: navbar, matching: find.byIcon(icon));
      expect(selected, findsOneWidget);
      expect(tester.widget<Icon>(selected).color, color);
    }
  });
}
