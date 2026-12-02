import 'dart:convert';

import 'notebook_data.dart';

const chatGptPrompt = '''
これから口頭で伝える内容を、ラジオネタ帳に取り込めるJSONにしてください。
話し終えるまで待ち、必要な情報が足りなければ質問してください。
最後は次の形式のJSONを1つのコードブロックで返してください。

{"radioNotebookImport":1,"entries":[{"type":"idea","body":"ここに本文","status":"draft"}]}

typeはネタ・下書きならidea、ブックマークならbookmark、神回ならhighlightです。
bodyは必須です。ネタ本文の言い回しと改行を残してください。私が清書を頼んだ場合は清書した本文を入れてください。ブックマークと神回は一行に要約してください。
programは番組名、segmentはコーナー名です。bookmarkとhighlightにはprogramが必須です。segmentはprogramがある場合だけ指定できます。
ideaはstatusにspark（思いつき）、draft（下書き）、sent（送信済み）、accepted（採用）を指定できます。省略時はsparkです。
bookmarkとhighlightにはairDate（YYYY-MM-DDの放送日）、marker（時刻の目印、分と秒が分かる場合はMM:SS）、insight（どこが面白かったか）、url（出典のURL）を指定できます。highlightにはscore（0〜100の整数）を指定できます。
どのtypeでもtags（文字列の配列）、favorite（trueまたはfalse）を指定できます。
分からない任意項目は省略し、番組名、放送日、URLなどを推測で補わないでください。複数件はentriesに並べてください。
''';

enum ImportType {
  idea('ネタ'),
  bookmark('ブックマーク'),
  highlight('神回');

  const ImportType(this.label);
  final String label;
}

typedef ImportRow = ({
  ImportType type,
  String? program,
  String? segment,
  Entry entry,
});

class ChatGptImport {
  const ChatGptImport._(this.next, this.rows, this.skipped, this.newPrograms);

  final NotebookData next;
  final List<ImportRow> rows;
  final int skipped;
  final List<String> newPrograms;

  factory ChatGptImport.preview(String text, NotebookData existing) {
    if (text.length > 256 * 1024) {
      throw const FormatException('一度に取り込む文章を短くしてください。');
    }
    final blocks = RegExp(
      r'^[ \t]*```(?:json)?[ \t]*\r?\n([\s\S]*?)\r?\n[ \t]*```[ \t]*$',
      multiLine: true,
      caseSensitive: false,
    ).allMatches(text).toList();
    if (blocks.length > 1) {
      throw const FormatException('JSONのコードブロックを1つだけ貼り付けてください。');
    }
    final Object? decoded;
    try {
      decoded = jsonDecode((blocks.singleOrNull?.group(1) ?? text).trim());
    } on FormatException {
      throw const FormatException('ChatGPTの回答から取り込み用のJSONを貼り付けてください。');
    }
    if (decoded is! Map<String, dynamic> ||
        decoded['radioNotebookImport'] != 1 ||
        decoded['entries'] is! List) {
      throw const FormatException('取り込み用のJSON形式を確認してください。');
    }
    final entries = decoded['entries'] as List;
    if (entries.isEmpty || entries.length > 100) {
      throw const FormatException('1〜100件ずつ取り込んでください。');
    }

    final programs = existing.programs.toList();
    final segments = existing.segments.toList();
    final ideas = <Entry>[];
    final memos = <Entry>[];
    final ideaKeys = existing.ideas.map(_contentKey).toSet();
    final memoKeys = existing.memos.map(_contentKey).toSet();
    final ids = {
      ...programs.map((item) => item.id),
      ...segments.map((item) => item.id),
      ...existing.ideas.map((item) => item.id),
      ...existing.memos.map((item) => item.id),
    };
    final time = DateTime.now();
    var sequence = 0;
    String allocateId() {
      String id;
      do {
        id = 'import-${time.microsecondsSinceEpoch}-${sequence++}';
      } while (!ids.add(id));
      return id;
    }

    final newPrograms = <String>[];
    final rows = <ImportRow>[];
    var skipped = 0;
    for (final (index, value) in entries.indexed) {
      try {
        if (value is! Map<String, dynamic>) {
          throw const FormatException('項目の形式が正しくありません。');
        }
        final type = ImportType.values
            .where((type) => type.name == value['type'])
            .firstOrNull;
        if (type == null) throw const FormatException('記録の種類を確認してください。');
        final body = _text(value, 'body');
        final programName = _text(value, 'program');
        final segmentName = _text(value, 'segment');
        if (body.isEmpty) throw const FormatException('本文が空です。');
        if (programName.isEmpty &&
            (type != ImportType.idea || segmentName.isNotEmpty)) {
          throw const FormatException('番組名を指定してください。');
        }
        final airDate = _text(value, 'airDate');
        final url = _text(value, 'url');
        final marker = _text(value, 'marker');
        final insight = _text(value, 'insight');
        if (type == ImportType.idea &&
            [airDate, url, marker, insight].any((field) => field.isNotEmpty)) {
          throw const FormatException('放送日・出典・時刻・感想はブックマークまたは神回に指定してください。');
        }
        if (!validDate(airDate) || !validUrl(url)) {
          throw const FormatException('放送日または出典URLを確認してください。');
        }
        final score = value['score'];
        if (score != null &&
            (type != ImportType.highlight ||
                score is! int ||
                score < 0 ||
                score > 100)) {
          throw const FormatException('点数は神回に0〜100の整数で指定してください。');
        }
        final status = IdeaStatus.values
            .where((status) => status.name == (value['status'] ?? 'spark'))
            .firstOrNull;
        if (status == null ||
            (type != ImportType.idea && value['status'] != null)) {
          throw const FormatException('投稿状態はネタに指定してください。');
        }
        final rawTags = value['tags'] ?? const [];
        if (rawTags is! List || rawTags.any((tag) => tag is! String)) {
          throw const FormatException('タグは文字列の配列で指定してください。');
        }
        final favorite = value['favorite'] ?? false;
        if (favorite is! bool)
          throw const FormatException('お気に入りの形式を確認してください。');

        String? programId;
        String? segmentId;
        if (programName.isNotEmpty) {
          final candidates =
              programs.where((item) => item.name.trim() == programName);
          if (candidates.length > 1) {
            throw FormatException('同じ名前の番組「$programName」が複数あります。');
          }
          final program =
              candidates.firstOrNull ?? Program(allocateId(), programName);
          if (candidates.isEmpty) {
            programs.add(program);
            newPrograms.add(programName);
          }
          programId = program.id;
          if (segmentName.isNotEmpty) {
            final candidates = segments.where((item) =>
                item.programId == programId && item.name.trim() == segmentName);
            if (candidates.length > 1) {
              throw FormatException('同じ名前のコーナー「$segmentName」が複数あります。');
            }
            final segment = candidates.firstOrNull ??
                Segment(allocateId(), programId, segmentName);
            if (candidates.isEmpty) segments.add(segment);
            segmentId = segment.id;
          }
        }
        final entry = Entry(
          id: allocateId(),
          body: type == ImportType.idea
              ? body
              : body.replaceAll(RegExp(r'\s*\r?\n\s*'), ' '),
          programId: programId,
          segmentId: segmentId,
          status: status,
          tags: rawTags
              .cast<String>()
              .map((tag) => tag.trim())
              .where((tag) => tag.isNotEmpty)
              .toSet()
              .toList(),
          airDate: airDate,
          marker: marker,
          insight: insight,
          url: url,
          favorite: favorite,
          highlight: type == ImportType.highlight,
          score: score as int?,
          createdAt: time,
        );
        final keys = type == ImportType.idea ? ideaKeys : memoKeys;
        if (!keys.add(_contentKey(entry))) {
          skipped++;
          continue;
        }
        (type == ImportType.idea ? ideas : memos).add(entry);
        rows.add((
          type: type,
          program: programName.isEmpty ? null : programName,
          segment: segmentName.isEmpty ? null : segmentName,
          entry: entry,
        ));
      } on FormatException catch (error) {
        throw FormatException('${index + 1}件目。 ${error.message}');
      }
    }
    return ChatGptImport._(
      existing.copyWith(
        programs: programs,
        segments: segments,
        ideas: [...ideas, ...existing.ideas],
        memos: [...memos, ...existing.memos],
      ),
      rows,
      skipped,
      newPrograms,
    );
  }

  static String _text(Map<String, dynamic> value, String key) {
    final text = value[key];
    if (text == null) return '';
    if (text is! String) throw FormatException('$keyは文字列で指定してください。');
    return text.trim();
  }

  static String _contentKey(Entry entry) => jsonEncode([
        entry.body.trim(),
        entry.programId,
        entry.segmentId,
        entry.airDate,
        entry.marker,
        entry.insight,
        entry.url,
        entry.highlight,
        entry.score,
        entry.status.name,
        entry.favorite,
        [...entry.tags]..sort(),
      ]);
}
