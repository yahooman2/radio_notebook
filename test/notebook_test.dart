import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radio_notebook/broadcast_calendar.dart';
import 'package:radio_notebook/main.dart';
import 'package:radio_notebook/notebook_data.dart';
import 'package:radio_notebook/notebook_storage.dart';

class MemoryStorage implements NotebookStorage {
  MemoryStorage([this.value]);
  String? value;
  String? imported;
  String? downloaded;
  bool rejectWrite = false;
  @override
  Future<String?> read() async => value;
  @override
  String? readPreview() => null;
  @override
  Future<void> write(String data, {required String? previous}) async {
    if (rejectWrite || previous != value) throw StateError('Save rejected');
    value = data;
  }

  @override
  Future<String?> pickBackup() async => imported;
  @override
  void download(String data) => downloaded = data;
}

const program = Program('p', '深夜ラジオ');
const segment = Segment('s', 'p', '夜の便り');
const memo = Entry(
    id: 'm1',
    body: '最後で勘違いが分かる',
    programId: 'p',
    segmentId: 's',
    tags: ['勘違い']);
const secondMemo = Entry(
    id: 'm2', body: '駅と店を間違える', programId: 'p', segmentId: 's', tags: ['勘違い']);
const thirdMemo = Entry(
    id: 'm3', body: 'お便りが長い', programId: 'p', segmentId: 's', tags: ['長文']);
const idea = Entry(
    id: 'i',
    body: '受付で別店舗の予約を見せた',
    programId: 'p',
    segmentId: 's',
    sourceMemoId: 'm1',
    status: IdeaStatus.draft);
const fixture = NotebookData(
    programs: [program],
    segments: [segment],
    memos: [memo, secondMemo, thirdMemo],
    ideas: [idea]);

void main() {
  testWidgets('chooses a broadcast month and day and saves it', (tester) async {
    final storage = MemoryStorage(fixture.encode());
    await tester.pumpWidget(RadioNotebook(storage: storage));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ブックマークを登録'));
    await tester.pumpAndSettle();
    expect(find.text('出典URL'), findsNothing);
    final field = find.text('カレンダーから選ぶ');
    await tester.ensureVisible(field);
    await tester.tap(field);
    await tester.pumpAndSettle();
    final calendar = find.byType(BroadcastCalendar);
    final month =
        find.descendant(of: calendar, matching: find.textContaining('月 ▾'));
    await tester.tap(month);
    await tester.pumpAndSettle();
    expect(find.byType(ListWheelScrollView), findsNWidgets(2));
    await tester.tap(find.text('適用'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: calendar, matching: find.text('1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('決定'));
    await tester.pumpAndSettle();
    final body = find.byType(TextFormField).first;
    await tester.ensureVisible(body);
    await tester.enterText(body, '日付のあるメモ');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    final now = DateTime.now();
    expect(
      NotebookData.decode(storage.value!).memos.first.airDate,
      DateTime(now.year, now.month).toIso8601String().split('T').first,
    );
  });

  testWidgets('long press on a whole program card lifts and saves the order',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    tester.view.padding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.reset);
    const other = Program('p2', '週末の便り');
    final storage =
        MemoryStorage(const NotebookData(programs: [program, other]).encode());
    await tester.pumpWidget(RadioNotebook(storage: storage));
    await tester.pumpAndSettle();

    expect(tester.getRect(find.byType(NavigationBar)).bottom,
        lessThanOrEqualTo(766));
    expect(find.byIcon(Icons.drag_handle_rounded), findsNothing);
    expect(find.byType(ReorderableDelayedDragStartListener), findsNWidgets(2));

    final first = find.text(program.name);
    final second = find.text(other.name);
    final start = tester.getCenter(first);
    final destination = tester.getCenter(second) + const Offset(0, 48);
    final finger = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 550));
    await tester.pump(const Duration(milliseconds: 180));
    expect(
        find.byWidgetPredicate((widget) =>
            widget is Transform && widget.transform.storage[0] > 1.001),
        findsWidgets);
    await finger.moveTo(Offset.lerp(start, destination, 0.5)!);
    await tester.pump(const Duration(milliseconds: 40));
    await finger.moveTo(destination);
    await tester.pumpAndSettle();
    await finger.up();
    await tester.pumpAndSettle();
    expect(
      NotebookData.decode(storage.value!).programs.map((item) => item.id),
      [other.id, program.id],
    );
  });

  testWidgets('shows each posting status once in the editor', (tester) async {
    await tester.pumpWidget(RadioNotebook(storage: MemoryStorage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ネタを書く'));
    await tester.pumpAndSettle();
    expect(find.text('詳細項目を閉じる'), findsNothing);
    final menu = find.byType(DropdownButton<IdeaStatus>);
    await tester.ensureVisible(menu);
    final dropdown = tester.widget<DropdownButton<IdeaStatus>>(menu);
    expect(dropdown.items!.map((option) => option.value), IdeaStatus.values);
  });

  testWidgets('applies a selection from the posting status menu',
      (tester) async {
    await tester
        .pumpWidget(RadioNotebook(storage: MemoryStorage(fixture.encode())));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(NavigationDestination, 'ネタ帳'));
    await tester.pumpAndSettle();
    expect(find.text(idea.body), findsOneWidget);

    await tester.tap(find.byType(DropdownButton<IdeaStatus>));
    await tester.pumpAndSettle();
    expect(find.text('送信済み'), findsOneWidget);
    await tester.tap(find.text('送信済み'));
    await tester.pumpAndSettle();
    expect(find.text(idea.body), findsNothing);
    expect(find.text('該当するネタはありません'), findsOneWidget);
  });

  testWidgets('registers a highlight from the memo editor and favorites it',
      (tester) async {
    final storage =
        MemoryStorage(const NotebookData(programs: [program]).encode());
    await tester.pumpWidget(RadioNotebook(storage: storage));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ブックマークを登録'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '忘れたくない回');
    await tester.tap(find.text('神回に登録'));
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(NavigationDestination, '神回'));
    await tester.pumpAndSettle();
    expect(find.text('忘れたくない回'), findsOneWidget);
    expect(find.byTooltip('お気に入りに登録'), findsNothing);
    expect(find.byTooltip('お気に入りのみ'), findsNothing);
    await switchTab(tester, 'ブックマーク');
    await tester.tap(find.byTooltip('お気に入りに登録'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('お気に入りから外す'), findsOneWidget);
    final saved = NotebookData.decode(storage.value!).memos.single;
    expect(saved.highlight, isTrue);
    expect(saved.favorite, isTrue);
  });

  testWidgets(
      'registers a program and segment, saves a one-line memo, and reloads it',
      (tester) async {
    final storage = MemoryStorage();
    await tester.pumpWidget(RadioNotebook(storage: storage));
    await tester.pumpAndSettle();
    await tester.tap(find.text('番組を登録'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '深夜ラジオ');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    final programCard = find.text('深夜ラジオ');
    await tester.ensureVisible(programCard);
    await tester.pumpAndSettle();
    await tester.tap(programCard);
    await tester.pumpAndSettle();
    await tester.tap(find.text('場面を登録'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '夜の便り');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ブックマークを登録'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('入力してください'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '一行のテストメモ');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('一行のテストメモ'), findsOneWidget);
    expect(
      NotebookData.decode(storage.value!).segments.map((item) => item.name),
      ['エピソード', '夜の便り'],
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(RadioNotebook(storage: storage));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ブックマーク'));
    await tester.pumpAndSettle();
    expect(find.text('一行のテストメモ'), findsOneWidget);
  });

  testWidgets('searches bookmarks and hides the former tag interface',
      (tester) async {
    await tester
        .pumpWidget(RadioNotebook(storage: MemoryStorage(fixture.encode())));
    await tester.pumpAndSettle();
    await switchTab(tester, 'ブックマーク');
    expect(find.textContaining('タグ'), findsNothing);
    await tester.enterText(find.byType(TextField), '勘違い');
    await tester.pumpAndSettle();
    expect(find.text(memo.body), findsOneWidget);
    expect(find.text(secondMemo.body), findsNothing);
  });

  testWidgets(
      'opens a saved source and detaches the idea only when the bookmark is deleted',
      (tester) async {
    final storage = MemoryStorage(fixture.encode());
    await tester.pumpWidget(RadioNotebook(storage: storage));
    await tester.pumpAndSettle();
    await switchTab(tester, 'ネタ帳');
    await tester.tap(find.text(idea.body));
    await tester.pumpAndSettle();
    await tester.tap(find.text('参照元を見る'));
    await tester.pumpAndSettle();
    expect(find.text(memo.body), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await switchTab(tester, 'ブックマーク');
    await tester.tap(find.text(memo.body));
    await tester.pumpAndSettle();
    expect(find.text('この型でネタを書く'), findsNothing);
    await tester.tap(find.byTooltip('削除'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('削除する'));
    await tester.pumpAndSettle();
    expect(NotebookData.decode(storage.value!).ideas.single.body, idea.body);
    expect(
        NotebookData.decode(storage.value!).ideas.single.sourceMemoId, isNull);
  });

  testWidgets(
      'keeps a destination-free idea, copies only its body, and persists sent status',
      (tester) async {
    final storage = MemoryStorage();
    String? copied;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData')
        copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    try {
      await tester.pumpWidget(RadioNotebook(storage: storage));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ネタを書く'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, idea.body);
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.textContaining('番組未定'), findsOneWidget);
      await tester.tap(find.text(idea.body));
      await tester.pumpAndSettle();
      await tester.tap(find.text('コピー'));
      await tester.pumpAndSettle();
      expect(copied, idea.body);
      await tester.tap(find.byType(DropdownButton<IdeaStatus>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('送信済み'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(NotebookData.decode(storage.value!).ideas.single.status,
          IdeaStatus.sent);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '見つからない検索語');
      await tester.pumpAndSettle();
      expect(find.text(idea.body), findsNothing);
    } finally {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    }
  });

  testWidgets(
      'exports and restores a validated backup without replacing it on invalid input',
      (tester) async {
    final storage = MemoryStorage()..imported = fixture.encode();
    await tester.pumpWidget(RadioNotebook(storage: storage));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('取り込み・バックアップ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('バックアップから復元').last);
    await tester.pumpAndSettle();
    expect(find.text('復元する'), findsOneWidget);
    expect(storage.value, isNull);
    await tester.tap(find.text('復元する'));
    await tester.pumpAndSettle();
    final before = storage.value;
    expect(before, fixture.withEpisodeSegments().encode());
    await tester.tap(find.byTooltip('取り込み・バックアップ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('バックアップを取得'));
    await tester.pumpAndSettle();
    expect(storage.downloaded, fixture.withEpisodeSegments().encode());
    storage.imported =
        '{"schemaVersion":1,"programs":[],"segments":[],"memos":[]}';
    await tester.tap(find.byTooltip('取り込み・バックアップ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('バックアップから復元').last);
    await tester.pumpAndSettle();
    expect(storage.value, before);
    expect(find.text('復元する'), findsNothing);
  });

  testWidgets('preserves the editor text when storing fails', (tester) async {
    final storage = MemoryStorage(fixture.encode())..rejectWrite = true;
    await tester.pumpWidget(RadioNotebook(storage: storage));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ブックマークを登録'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '保存に失敗しても残したい本文');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('保存に失敗しても残したい本文'), findsOneWidget);
    expect(find.text(saveError), findsOneWidget);
    expect(storage.value, fixture.encode());
  });

  for (final (tab, body) in [
    ('ブックマーク', '放送で採用された話'),
    ('ネタ帳', idea.body),
    ('神回', '放送で採用された話'),
  ]) {
    testWidgets('$tab opens a full-page editor with the summary as title',
        (tester) async {
      const highlighted = Entry(
          id: 'h',
          body: '放送で採用された話',
          programId: 'p',
          highlight: true,
          insight: '意外な結末',
          airDate: '2026-11-29');
      final storage =
          MemoryStorage(fixture.copyWith(memos: [highlighted, memo]).encode());
      await tester.pumpWidget(RadioNotebook(storage: storage));
      await tester.pumpAndSettle();
      await switchTab(tester, tab);
      expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
      expect(find.text('コピー'), findsNothing);
      await tester.tap(find.text(body));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, body), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(TextFormField), findsWidgets);
      expect(find.text('編集'), findsNothing);
      expect(find.byTooltip('削除'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text(body), findsOneWidget);
    });
  }

  testWidgets('keeps the summary label above Japanese text and saves one line',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final storage = MemoryStorage(fixture.encode());
    await tester.pumpWidget(RadioNotebook(storage: storage));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ブックマークを登録'));
    await tester.pumpAndSettle();
    final label = find.text('一行の要約');
    final field = find.byType(TextField).first;
    final labelTop = tester.getTopLeft(label).dy;
    expect(tester.widget<TextField>(field).maxLines, 1);
    const japanese = '次の放送でもう一度聞きたい話';
    await tester.enterText(field, japanese);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(label).dy, labelTop);
    expect(
        tester.getBottomLeft(label).dy, lessThan(tester.getTopLeft(field).dy));
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(NotebookData.decode(storage.value!).memos.first.body, japanese);
  });

  testWidgets('reopening a previous release does not replace any saved record',
      (tester) async {
    final oldData = fixture.encode();
    final storage = MemoryStorage(oldData);
    await tester.pumpWidget(RadioNotebook(storage: storage));
    await tester.pumpAndSettle();
    expect(storage.value, oldData);
    await tester.tap(find.widgetWithText(NavigationDestination, 'ブックマーク'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('お気に入りに登録').first);
    await tester.pumpAndSettle();
    final saved = NotebookData.decode(storage.value!);
    expect(saved.memos.map((entry) => entry.id),
        fixture.memos.map((entry) => entry.id));
    expect(saved.ideas.single.toJson(), idea.toJson());
    expect(saved.memos.first.favorite, isTrue);
    expect(
        saved.segmentsFor('p').map((entry) => entry.name), ['エピソード', '夜の便り']);
  });
}

Future<void> switchTab(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(NavigationDestination, label));
  await tester.pumpAndSettle();
}
