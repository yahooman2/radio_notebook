import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radio_notebook/chatgpt_import.dart';
import 'package:radio_notebook/main.dart';
import 'package:radio_notebook/notebook_data.dart';

import 'notebook_test.dart' show MemoryStorage, fixture;

const batch = r'''
{"radioNotebookImport":1,"entries":[
  {"type":"idea","body":"新しい下書き\n二行目","status":"draft"},
  {"type":"bookmark","body":"新しいブックマーク","program":"深夜ラジオ","segment":"夜の便り","airDate":"2026-11-28","marker":"12分","insight":"話の展開","url":"https://example.com","tags":["展開","展開"]},
  {"type":"highlight","body":"新しい神回","program":"週末ラジオ","segment":"エピソード","score":92,"favorite":true}
]}
''';

void main() {
  test('mixed batches reuse existing names and round trip through backup', () {
    final preview = ChatGptImport.preview(
      '取り込み用です。\r\n```json\r\n$batch\r\n```\r\n',
      fixture,
    );
    expect(preview.rows.map((row) => row.type), ImportType.values);
    expect(preview.newPrograms, ['週末ラジオ']);
    final saved =
        NotebookData.decode(preview.next.withEpisodeSegments().encode());
    expect(saved.ideas.first.body, '新しい下書き\n二行目');
    expect(saved.ideas.first.status, IdeaStatus.draft);
    expect(saved.ideas.first.programId, isNull);
    expect(saved.ideas.last.sourceMemoId, fixture.ideas.single.sourceMemoId);
    expect(saved.memos.first.programId, 'p');
    expect(saved.memos.first.segmentId, 's');
    expect(saved.memos.first.airDate, '2026-11-28');
    expect(saved.memos.first.marker, '12分');
    expect(saved.memos.first.insight, '話の展開');
    expect(saved.memos.first.tags, ['展開']);
    expect(saved.memos[1].highlight, isTrue);
    expect(saved.memos[1].score, 92);
    expect(saved.memos[1].favorite, isTrue);
    expect(saved.segmentsFor(saved.programs.last.id), hasLength(1));
    final repeated = ChatGptImport.preview(batch, saved);
    expect(repeated.rows, isEmpty);
    expect(repeated.skipped, 3);
    expect(repeated.next.encode(), saved.encode());
  });

  test('invalid rows prevent the whole batch from being imported', () {
    for (final malformed in [
      batch.replaceFirst('週末ラジオ', ''),
      batch.replaceFirst('92', '101'),
      batch.replaceFirst('2026-11-28', '2026-02-30'),
      batch.replaceFirst('https://example.com', 'javascript:alert(1)'),
      batch.replaceFirst('"draft"', '"unknown"'),
      fixture.encode(),
    ]) {
      expect(() => ChatGptImport.preview(malformed, fixture),
          throwsFormatException);
    }
    expect(
      () => ChatGptImport.preview(batch.replaceFirst('92', '101'), fixture),
      throwsA(isA<FormatException>()
          .having((e) => e.message, 'row', startsWith('3件目'))),
    );
  });

  testWidgets('preview and save retry preserve the existing records',
      (tester) async {
    final storage = MemoryStorage(fixture.encode());
    final original = storage.value;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RadioNotebook(storage: storage));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('取り込み・バックアップ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ChatGPTから取り込む'));
    await tester.pumpAndSettle();

    Future<void> tapLabel(String text) async {
      final finder = find.text(text);
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    final field = find.byType(TextFormField);
    await tester.enterText(field, '壊れたJSON');
    await tapLabel('内容を確認');
    expect(find.textContaining('取り込み用のJSONを貼り付け'), findsOneWidget);
    expect(storage.value, original);
    await tester.enterText(field, batch);

    tester.view.physicalSize = const Size(568, 320);
    tester.view.padding =
        const FakeViewPadding(left: 47, right: 47, bottom: 21);
    await tester.pumpAndSettle();
    expect(tester.widget<TextFormField>(field).controller!.text, batch);
    await tapLabel('内容を確認');
    expect(find.text('追加する記録 3件'), findsOneWidget);
    expect(storage.value, original);

    storage.rejectWrite = true;
    await tapLabel('追加する');
    expect(find.text(saveError), findsOneWidget);
    expect(storage.value, original);

    storage.rejectWrite = false;
    await tapLabel('追加する');
    expect(find.text('3件を追加しました'), findsOneWidget);
    final saved = NotebookData.decode(storage.value!);
    expect(saved.ideas.length, fixture.ideas.length + 1);
    expect(saved.memos.length, fixture.memos.length + 2);
    expect(tester.takeException(), isNull);
  });
}
