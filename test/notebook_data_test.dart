import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:radio_notebook/notebook_data.dart';
import 'notebook_test.dart'
    show fixture, memo, secondMemo, idea, program, segment;

void main() {
  test('opens old records and preserves their data in the new backup', () {
    final raw = jsonDecode(fixture.encode()) as Map<String, dynamic>;
    for (final key in ['programs', 'memos', 'ideas']) {
      for (final row in raw[key] as List) {
        (row as Map).remove('favorite');
        row.remove('highlight');
      }
    }
    final restored = NotebookData.decode(jsonEncode(raw));
    expect(restored.encode(), fixture.encode());
    final updated = restored.copyWith(memos: [
      restored.memos.first.toggleFavorite(),
      ...restored.memos.skip(1)
    ]);
    expect(NotebookData.decode(updated.encode()).memos.first.favorite, isTrue);
    expect(updated.ideas.single.sourceMemoId, memo.id);
  });

  test('groups highlights by program and date and keeps hidden items in place',
      () {
    const one = Entry(
        id: 'first',
        body: 'A',
        programId: 'p',
        airDate: '2026-11-28',
        highlight: true,
        favorite: true);
    const two = Entry(
        id: 'second',
        body: 'B',
        programId: 'p',
        airDate: '2026-11-28',
        highlight: true);
    const undated =
        Entry(id: 'third', body: 'C', programId: 'p', highlight: true);
    const other = Entry(id: 'fourth', body: 'D', programId: 'p');
    final data = fixture.copyWith(memos: [one, other, two, undated]);
    expect(data.highlightedEpisodes(), [
      [one, two],
      [undated]
    ]);
    expect(data.highlightedEpisodes(favoritesOnly: true), [
      [one]
    ]);
    final reordered = reorderVisible(data.memos, [one, two, undated], 0, 3);
    final saved = NotebookData.decode(const NotebookData(programs: [program])
        .copyWith(memos: reordered)
        .encode());
    expect(saved.memos.map((item) => item.id),
        ['second', 'fourth', 'third', 'first']);
    expect(saved.memos.last.highlight, isTrue);
    expect(saved.memos.last.favorite, isTrue);
  });

  test('combines the scene filter with body search and keeps stored tags', () {
    expect(
        fixture.filterMemos(
            program: program.id, segment: segment.id, keyword: '間違える'),
        [secondMemo]);
    expect(NotebookData.decode(fixture.encode()).memos.first.tags, memo.tags);
    expect(parseTags('勘違い、型,勘違い'), ['勘違い', '型']);
  });
  test('validates backup dates, links, and round-trip without losing data', () {
    final restored = NotebookData.decode(fixture.encode());
    expect(restored.encode(), fixture.encode());
    expect(restored.memo(restored.ideas.single.sourceMemoId)?.body, memo.body);
    expect(restored.removeMemo(memo.id).ideas.single.body, idea.body);
    expect(validDate('2026-02-30'), isFalse);
    expect(validUrl('javascript:alert(1)'), isFalse);
    expect(
        () => NotebookData.decode(fixture
            .encode()
            .replaceFirst('"programId": "p"', '"programId": "missing"')),
        throwsFormatException);
  });
}
