import 'dart:convert';

enum IdeaStatus {
  spark('思いつき'),
  draft('下書き'),
  sent('送信済み'),
  accepted('採用');

  const IdeaStatus(this.label);
  final String label;
}

String newId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);

class Program {
  const Program(this.id, this.name, {this.favorite = false});
  final String id;
  final String name;
  final bool favorite;
  Map<String, Object> toJson() =>
      {'id': id, 'name': name, 'favorite': favorite};
}

class Segment {
  const Segment(this.id, this.programId, this.name);
  final String id;
  final String programId;
  final String name;
  Map<String, Object> toJson() =>
      {'id': id, 'programId': programId, 'name': name};
}

class Entry {
  const Entry({
    required this.id,
    required this.body,
    this.programId,
    this.segmentId,
    this.tags = const [],
    this.insight = '',
    this.airDate = '',
    this.marker = '',
    this.url = '',
    this.sourceMemoId,
    this.status = IdeaStatus.spark,
    this.favorite = false,
    this.highlight = false,
    this.score,
    this.createdAt,
  });

  final String id;
  final String body;
  final String? programId;
  final String? segmentId;
  final List<String> tags;
  final String insight;
  final String airDate;
  final String marker;
  final String url;
  final String? sourceMemoId;
  final IdeaStatus status;
  final bool favorite;
  final bool highlight;
  final int? score;
  final DateTime? createdAt;

  DateTime? get registrationTime {
    if (createdAt != null) return createdAt;
    // Older app-generated IDs encode the registration timestamp.
    if (!RegExp(r'^[0-9a-z]{10,11}$').hasMatch(id)) return null;
    final micros = int.tryParse(id, radix: 36);
    if (micros == null ||
        micros < 946684800000000 ||
        micros >= 4102444800000000) return null;
    return DateTime.fromMicrosecondsSinceEpoch(micros, isUtc: true);
  }

  Entry withStatus(IdeaStatus value) => _copy(status: value);

  Entry withoutSource() => _copy(clearSource: true);

  Entry withoutProgram() => _copy(clearProgram: true);

  Entry toggleFavorite() => _copy(favorite: !favorite);

  Entry _copy(
          {IdeaStatus? status,
          bool clearSource = false,
          bool clearProgram = false,
          bool? favorite}) =>
      Entry(
        id: id,
        body: body,
        programId: clearProgram ? null : programId,
        segmentId: clearProgram ? null : segmentId,
        tags: tags,
        insight: insight,
        airDate: airDate,
        marker: marker,
        url: url,
        sourceMemoId: clearSource ? null : sourceMemoId,
        status: status ?? this.status,
        favorite: favorite ?? this.favorite,
        highlight: highlight,
        score: score,
        createdAt: createdAt,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'body': body,
        'programId': programId,
        'segmentId': segmentId,
        'tags': tags,
        'insight': insight,
        'airDate': airDate,
        'marker': marker,
        'url': url,
        'sourceMemoId': sourceMemoId,
        'status': status.name,
        'favorite': favorite,
        'highlight': highlight,
        if (score != null) 'score': score,
        if (createdAt != null)
          'createdAt': createdAt!.toUtc().toIso8601String(),
      };
}

class NotebookData {
  const NotebookData({
    this.programs = const [],
    this.segments = const [],
    this.memos = const [],
    this.ideas = const [],
  });

  final List<Program> programs;
  final List<Segment> segments;
  final List<Entry> memos;
  final List<Entry> ideas;

  NotebookData withEpisodeSegments() {
    final ids = segments.map((item) => item.id).toSet();
    final covered = segments
        .where((item) => item.name == 'エピソード')
        .map((item) => item.programId)
        .toSet();
    final defaults = <Segment>[];
    for (final program
        in programs.where((item) => !covered.contains(item.id))) {
      var id = 'episode:${program.id}';
      while (!ids.add(id)) {
        id += '_';
      }
      defaults.add(Segment(id, program.id, 'エピソード'));
    }
    return defaults.isEmpty
        ? this
        : copyWith(segments: [...defaults, ...segments]);
  }

  NotebookData copyWith({
    List<Program>? programs,
    List<Segment>? segments,
    List<Entry>? memos,
    List<Entry>? ideas,
  }) =>
      NotebookData(
          programs: programs ?? this.programs,
          segments: segments ?? this.segments,
          memos: memos ?? this.memos,
          ideas: ideas ?? this.ideas);

  Iterable<Segment> segmentsFor(String? programId) => segments
      .where((item) => programId != null && item.programId == programId);
  String? episodeFor(String? programId) => segmentsFor(programId)
      .where((item) => item.name == 'エピソード')
      .firstOrNull
      ?.id;
  String? programName(String? id) =>
      programs.where((p) => p.id == id).firstOrNull?.name;
  String? segmentName(String? id) =>
      segments.where((s) => s.id == id).firstOrNull?.name;
  Entry? memo(String? id) => memos.where((m) => m.id == id).firstOrNull;

  List<List<Entry>> highlightedEpisodes(
      {String? program, bool favoritesOnly = false}) {
    final episodes = <(String?, String), List<Entry>>{};
    for (final memo
        in filterMemos(program: program, favoritesOnly: favoritesOnly)) {
      if (!memo.highlight) continue;
      final key =
          (memo.programId, memo.airDate.isEmpty ? memo.id : memo.airDate);
      (episodes[key] ??= []).add(memo);
    }
    return episodes.values.toList();
  }

  List<Entry> filterMemos(
          {String? program,
          String? segment,
          String keyword = '',
          bool favoritesOnly = false}) =>
      memos
          .where(
            (item) =>
                (program == null || item.programId == program) &&
                (segment == null || item.segmentId == segment) &&
                matchesBody(item.body, keyword) &&
                (!favoritesOnly || item.favorite),
          )
          .toList();

  List<Entry> filterIdeas(
      {String? program,
      IdeaStatus? status,
      String keyword = '',
      bool favoritesOnly = false}) {
    return ideas
        .where((item) =>
            (program == null || item.programId == program) &&
            (status == null || item.status == status) &&
            (!favoritesOnly || item.favorite) &&
            matchesBody(item.body, keyword))
        .toList();
  }

  static bool matchesBody(String body, String keyword) =>
      body.toLowerCase().contains(keyword.trim().toLowerCase());

  NotebookData removeMemo(String id) => copyWith(
        memos: memos.where((item) => item.id != id).toList(),
        ideas: ideas
            .map(
                (item) => item.sourceMemoId == id ? item.withoutSource() : item)
            .toList(),
      );

  NotebookData removeProgram(String id) {
    final removed = memos
        .where((item) => item.programId == id)
        .map((item) => item.id)
        .toSet();
    return copyWith(
      programs: programs.where((item) => item.id != id).toList(),
      segments: segments.where((item) => item.programId != id).toList(),
      memos: memos.where((item) => !removed.contains(item.id)).toList(),
      ideas: ideas.map((item) {
        final kept = item.programId == id ? item.withoutProgram() : item;
        return removed.contains(kept.sourceMemoId)
            ? kept.withoutSource()
            : kept;
      }).toList(),
    );
  }

  String encode() => const JsonEncoder.withIndent('  ').convert({
        'schemaVersion': 1,
        'programs': programs,
        'segments': segments,
        'memos': memos,
        'ideas': ideas,
      });

  factory NotebookData.decode(String json) {
    final root = _object(jsonDecode(json));
    if (root['schemaVersion'] != 1) throw const FormatException('対応していない形式です');
    final programs = _objects(root['programs'])
        .map((item) => Program(_required(item['id']), _required(item['name']),
            favorite: _flag(item, 'favorite')))
        .toList();
    final segments = _objects(root['segments'])
        .map((item) => Segment(_required(item['id']),
            _required(item['programId']), _required(item['name'])))
        .toList();
    final memos = _objects(root['memos'])
        .map((item) => _entry(item, memo: true))
        .toList();
    final ideas = _objects(root['ideas'])
        .map((item) => _entry(item, memo: false))
        .toList();
    final programIds = _unique(programs.map((item) => item.id));
    _unique(segments.map((item) => item.id));
    final memoIds = _unique(memos.map((item) => item.id));
    _unique(ideas.map((item) => item.id));
    final segmentPrograms = {
      for (final item in segments) item.id: item.programId
    };
    for (final item in segments) {
      if (!programIds.contains(item.programId))
        throw const FormatException('コーナーの番組が見つかりません');
    }
    for (final entry in [...memos, ...ideas]) {
      if (entry.programId != null && !programIds.contains(entry.programId)) {
        throw const FormatException('メモに指定された番組が見つかりません');
      }
      if (entry.segmentId != null &&
          (!segmentPrograms.containsKey(entry.segmentId) ||
              segmentPrograms[entry.segmentId] != entry.programId)) {
        throw const FormatException('番組とコーナーの組み合わせを確認してください');
      }
      if (entry.sourceMemoId != null && !memoIds.contains(entry.sourceMemoId)) {
        throw const FormatException('参照元の採用メモが見つかりません');
      }
    }
    return NotebookData(
        programs: programs, segments: segments, memos: memos, ideas: ideas);
  }

  factory NotebookData.fromPreview(String json) {
    final root = _object(jsonDecode(json));
    final programs = <String, Program>{};
    final memoRows = _objects(root['memos']);
    final ideaRows = _objects(root['ideas']);
    Entry convert(Map<String, dynamic> row, {String? source}) {
      final show = _optional(row['show']);
      final program = show == null
          ? null
          : programs.putIfAbsent(
              show, () => Program('preview-${programs.length}', show));
      return Entry(
          id: _required(row['id']),
          body: _required(row['body']),
          programId: program?.id,
          insight: _optional(row['insight']) ?? '',
          sourceMemoId: source);
    }

    final memos = memoRows.map((row) => convert(row)).toList();
    final ideas = ideaRows.map((row) {
      final origin = _optional(row['origin']);
      final candidates = memos.where((item) => item.body == origin).toList();
      return convert(row,
          source: candidates.length == 1 ? candidates.single.id : null);
    }).toList();
    return NotebookData(
        programs: programs.values.toList(), memos: memos, ideas: ideas);
  }

  static Entry _entry(Map<String, dynamic> item, {required bool memo}) {
    final rawTags = item['tags'];
    if (rawTags is! List) throw const FormatException('タグの形式が正しくありません');
    final tags = rawTags.map(_required).toSet().toList();
    final status = IdeaStatus.values
        .where((value) => value.name == item['status'])
        .firstOrNull;
    if (status == null) throw const FormatException('投稿状態が正しくありません');
    final programId =
        memo ? _required(item['programId']) : _optional(item['programId']);
    final airDate = _string(item['airDate']);
    final url = _string(item['url']);
    if (!validDate(airDate) || !validUrl(url))
      throw const FormatException('日付または出典URLが正しくありません');
    final score = item['score'];
    if (score != null && (score is! int || score < 0 || score > 100)) {
      throw const FormatException('点数は0〜100の整数で指定してください');
    }
    final rawCreatedAt = item['createdAt'];
    final createdAt =
        rawCreatedAt is String ? DateTime.tryParse(rawCreatedAt) : null;
    if (rawCreatedAt != null && createdAt == null) {
      throw const FormatException('登録日時が正しくありません');
    }
    return Entry(
      id: _required(item['id']),
      body: _required(item['body']),
      programId: programId,
      segmentId: _optional(item['segmentId']),
      tags: tags,
      status: status,
      sourceMemoId: memo ? null : _optional(item['sourceMemoId']),
      insight: _string(item['insight']),
      airDate: airDate,
      marker: _string(item['marker']),
      url: url,
      favorite: _flag(item, 'favorite'),
      highlight: memo && _flag(item, 'highlight'),
      score: memo ? score as int? : null,
      createdAt: createdAt,
    );
  }
}

// Reorder the visible subset while keeping every hidden item in its own slot.
List<T> reorderVisible<T>(List<T> all, List<T> visible, int from, int to) {
  final updated = visible.toList();
  final moved = updated.removeAt(from);
  updated.insert(to > from ? to - 1 : to, moved);
  final shown = visible.toSet();
  final order = updated.iterator;
  return all.map((item) {
    if (!shown.contains(item)) return item;
    order.moveNext();
    return order.current;
  }).toList();
}

bool _flag(Map<String, dynamic> row, String key) {
  if (!row.containsKey(key)) return false;
  final value = row[key];
  if (value is bool) return value;
  throw const FormatException('チェック項目の形式が正しくありません');
}

bool validDate(String value) {
  if (value.isEmpty) return true;
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return false;
  final date = DateTime.tryParse(value);
  return date != null && date.toIso8601String().startsWith(value);
}

bool validUrl(String value) {
  if (value.isEmpty) return true;
  final uri = Uri.tryParse(value);
  return uri != null &&
      (uri.scheme == 'https' || uri.scheme == 'http') &&
      uri.host.isNotEmpty;
}

List<String> parseTags(String text) => text
    .split(RegExp(r'[,、\n]'))
    .map((tag) => tag.trim())
    .where((tag) => tag.isNotEmpty)
    .toSet()
    .toList();

Map<String, dynamic> _object(dynamic value) {
  if (value is! Map<String, dynamic>)
    throw const FormatException('項目の形式が正しくありません');
  return value;
}

Iterable<Map<String, dynamic>> _objects(dynamic value) {
  if (value is! List) throw const FormatException('一覧の形式が正しくありません');
  return value.map(_object);
}

String _string(dynamic value) {
  if (value is! String) throw const FormatException('文字列の形式が正しくありません');
  return value;
}

String _required(dynamic value) {
  final text = _string(value);
  if (text.trim().isEmpty) throw const FormatException('必須項目が空です');
  return text;
}

String? _optional(dynamic value) => value == null ? null : _required(value);
Set<String> _unique(Iterable<String> ids) {
  final found = <String>{};
  for (final id in ids) {
    if (!found.add(id)) throw const FormatException('識別子が重複しています');
  }
  return found;
}
