import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'broadcast_calendar.dart';
import 'chatgpt_import.dart';
import 'notebook_data.dart';
import 'notebook_storage.dart';
import 'marker_picker.dart';
import 'score_picker.dart';
import 'safe_area_stub.dart' if (dart.library.js_interop) 'safe_area_web.dart';

const ink = Color(0xff132f45);
const blue = Color(0xff14557e);
const registrationBlue = Color(0xff75b6d6);
const sky = Color(0xffb7e6f7);
const muted = Color(0xff4d6577);
const paper = Colors.white;
const inputBlue = Color(0xfff3faff);
const line = Color(0xffd2e7f4);
const chromeBlue = Color(0xffa9d9ef);
const headingStyle = TextStyle(
  color: ink,
  fontFamily: 'Notebook Rounded',
  fontFamilyFallback: ['Hiragino Maru Gothic ProN', 'Notebook Sans'],
  fontSize: 16,
  fontWeight: FontWeight.w500,
);
const programBlue = Color(0xffe4f5fd);
const heartPink = Color(0xffd63a72);
const heartTint = Color(0xffffedf4);
const starInk = Color(0xff885b12);
const starTint = Color(0xfffff2d6);

enum EntryOrder {
  newest('登録日時が新しい順'),
  oldest('登録日時が古い順'),
  latestBroadcast('放送日が新しい順'),
  earliestBroadcast('放送日が古い順'),
  highest('点数が高い順'),
  lowest('点数が低い順');

  const EntryOrder(this.label);
  final String label;

  List<Entry> apply(List<Entry> entries) {
    final rows = entries.indexed.toList()
      ..sort((left, right) {
        final a = left.$2;
        final b = right.$2;
        final result = switch (this) {
          newest => _compare(a.registrationTime, b.registrationTime, true),
          oldest => _compare(a.registrationTime, b.registrationTime, false),
          latestBroadcast => _compare(_broadcast(a), _broadcast(b), true),
          earliestBroadcast => _compare(_broadcast(a), _broadcast(b), false),
          highest => _compare<num>(a.score, b.score, true),
          lowest => _compare<num>(a.score, b.score, false),
        };
        return result == 0 ? left.$1.compareTo(right.$1) : result;
      });
    return rows.map((row) => row.$2).toList();
  }

  static String? _broadcast(Entry item) =>
      item.airDate.isEmpty ? null : item.airDate;

  static int _compare<T extends Comparable<T>>(T? a, T? b, bool descending) {
    if (a == null) return b == null ? 0 : 1;
    if (b == null) return -1;
    return descending ? b.compareTo(a) : a.compareTo(b);
  }
}

void main() => runApp(const RadioNotebook());

class RadioNotebook extends StatelessWidget {
  const RadioNotebook(
      {super.key, this.storage = const BrowserNotebookStorage()});
  final NotebookStorage storage;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'ラジオネタ帳',
        debugShowCheckedModeBanner: false,
        scrollBehavior: const NotebookScrollBehavior(),
        theme: ThemeData(
          scrollbarTheme: ScrollbarThemeData(
            thickness: const WidgetStatePropertyAll(3),
            radius: const Radius.circular(4),
            thumbColor: WidgetStatePropertyAll(muted.withOpacity(0.34)),
          ),
          useMaterial3: true,
          fontFamily: 'Notebook Sans',
          scaffoldBackgroundColor: paper,
          colorScheme: ColorScheme.fromSeed(seedColor: blue, primary: blue),
          textTheme: ThemeData.light().textTheme.apply(
              fontFamily: 'Notebook Sans', bodyColor: ink, displayColor: ink),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10))),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
                side: const BorderSide(color: line),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10))),
          ),
          dialogTheme: const DialogTheme(
            backgroundColor: paper,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(22))),
            titleTextStyle: TextStyle(
                fontFamily: 'Notebook Sans',
                color: ink,
                fontSize: 20,
                fontWeight: FontWeight.w500),
          ),
          inputDecorationTheme: const InputDecorationTheme(
            filled: true,
            fillColor: inputBlue,
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            labelStyle: TextStyle(color: muted),
            floatingLabelStyle: TextStyle(color: blue),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(12)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(12)),
              borderSide: BorderSide(color: Color(0xffb6d7e9)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(12)),
              borderSide: BorderSide(color: blue, width: 1.6),
            ),
          ),
        ),
        builder: (context, child) => _DeviceSafeArea(child: child!),
        home: Notebook(storage: storage),
      );
}

class _DeviceSafeArea extends StatefulWidget {
  const _DeviceSafeArea({required this.child});
  final Widget child;

  @override
  State<_DeviceSafeArea> createState() => _DeviceSafeAreaState();
}

class _DeviceSafeAreaState extends State<_DeviceSafeArea> {
  EdgeInsets insets = EdgeInsets.zero;
  late final VoidCallback stop;

  @override
  void initState() {
    super.initState();
    stop = watchSafeArea((top, right, bottom, left) {
      final next = EdgeInsets.fromLTRB(left, top, right, bottom);
      if (next != insets) setState(() => insets = next);
    });
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets;
    return MediaQuery(
      data: media.copyWith(
        viewPadding: EdgeInsets.fromLTRB(
          math.max(media.viewPadding.left, insets.left),
          math.max(media.viewPadding.top, insets.top),
          math.max(media.viewPadding.right, insets.right),
          math.max(media.viewPadding.bottom, insets.bottom),
        ),
        padding: EdgeInsets.fromLTRB(
          math.max(media.padding.left, insets.left - keyboard.left),
          math.max(media.padding.top, insets.top - keyboard.top),
          math.max(media.padding.right, insets.right - keyboard.right),
          math.max(media.padding.bottom, insets.bottom - keyboard.bottom),
        ),
      ),
      child: widget.child,
    );
  }
}

class Notebook extends StatefulWidget {
  const Notebook({super.key, required this.storage});
  final NotebookStorage storage;
  @override
  State<Notebook> createState() => _NotebookState();
}

class _NotebookState extends State<Notebook> {
  final records = ValueNotifier(const NotebookData());
  NotebookData get data => records.value;
  String? persisted;
  bool loading = true;
  bool loadError = false;
  bool saving = false;
  int tab = 0;
  bool favoritesOnly = false;
  String? program;
  String? segment;
  IdeaStatus? status;
  final orders = <int, EntryOrder>{};
  EntryOrder? get entryOrder => orders[tab];
  final search = NotebookEditingController();

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    search.dispose();
    records.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final raw = await widget.storage.read();
      var loaded =
          raw == null ? const NotebookData() : NotebookData.decode(raw);
      final legacy = raw == null ? widget.storage.readPreview() : null;
      if (legacy != null) loaded = NotebookData.fromPreview(legacy);
      if (!mounted) return;
      setState(() {
        records.value = loaded.withEpisodeSegments();
        persisted = raw;
        loading = false;
        loadError = false;
      });
    } catch (_) {
      if (mounted)
        setState(() {
          loading = false;
          loadError = true;
        });
    }
  }

  Future<bool> commit(NotebookData next) async {
    if (saving || loadError) return false;
    saving = true;
    try {
      next = next.withEpisodeSegments();
      final encoded = next.encode();
      await widget.storage.write(encoded, previous: persisted);
      if (mounted)
        setState(() {
          records.value = next;
          persisted = encoded;
        });
      return true;
    } catch (_) {
      return false;
    } finally {
      saving = false;
    }
  }

  void notice(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void go(int index, {String? scope}) => setState(() {
        tab = index;
        program = scope;
        segment = null;
        status = null;
        favoritesOnly = false;
        search.clear();
      });

  Future<void> nameProgram({Program? existing}) async {
    final next = await showDialog<Program>(
        context: context,
        builder: (context) => NameEditor<Program>(
              title: existing == null ? '番組を登録' : '番組名を編集',
              fieldLabel: '番組名',
              initial: existing?.name,
              onSave: (name) async {
                final item = Program(existing?.id ?? newId(), name,
                    favorite: existing?.favorite ?? false);
                final programs = existing == null
                    ? [...data.programs, item]
                    : data.programs
                        .map((p) => p.id == item.id ? item : p)
                        .toList();
                return await commit(data.copyWith(programs: programs))
                    ? item
                    : null;
              },
            ));
    if (next == null || !mounted) return;
    notice(existing == null ? '番組を登録しました' : '番組名を更新しました');
  }

  Future<void> nameSegment(String owner, {Segment? existing}) async {
    final next = await showDialog<Segment>(
        context: context,
        builder: (context) => NameEditor<Segment>(
              title: existing == null ? '場面を登録' : '場面名を編集',
              fieldLabel: '場面名',
              initial: existing?.name,
              onSave: (name) async {
                final item = Segment(existing?.id ?? newId(), owner, name);
                final segments = existing == null
                    ? [...data.segments, item]
                    : data.segments
                        .map((s) => s.id == item.id ? item : s)
                        .toList();
                return await commit(data.copyWith(segments: segments))
                    ? item
                    : null;
              },
            ));
    if (next != null) notice('場面を保存しました');
  }

  Future<bool> saveEntry(Entry entry,
      {required bool memo, required bool creating}) {
    final entries = memo ? data.memos : data.ideas;
    final revised = creating
        ? [entry, ...entries]
        : entries.map((item) => item.id == entry.id ? entry : item).toList();
    return commit(
        memo ? data.copyWith(memos: revised) : data.copyWith(ideas: revised));
  }

  Future<void> edit(
      {required bool memo, String? scope, bool highlight = false}) async {
    if (memo && data.programs.isEmpty) {
      await nameProgram();
      if (!mounted || data.programs.isEmpty) return;
      scope = data.programs.last.id;
    }
    final saved = await showDialog<Entry>(
      context: context,
      builder: (context) => EntryEditor(
        data: data,
        memo: memo,
        scope: scope,
        highlight: highlight,
        onSave: (entry) => saveEntry(entry, memo: memo, creating: true),
      ),
    );
    if (saved == null || !mounted) return;
    go(
        highlight
            ? 3
            : memo
                ? 1
                : 2,
        scope: scope == null ? null : saved.programId);
    notice(saved.highlight
        ? '神回に登録しました'
        : memo
            ? 'ブックマークを保存しました'
            : 'ネタを保存しました');
  }

  Future<bool> confirm(String title, String message, String action) async =>
      await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
                title: Text(title),
                content: Text(message),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialog, false),
                      child: const Text('キャンセル')),
                  FilledButton(
                      onPressed: () => Navigator.pop(dialog, true),
                      child: Text(action)),
                ],
              )) ??
      false;

  Future<bool> remove(Entry item, bool memo) async {
    if (!await confirm(
        memo ? 'ブックマークを削除' : 'ネタを削除',
        memo ? 'このブックマークを削除します。参考にして書いたネタの本文は残ります。' : 'このネタを削除します。',
        '削除する')) return false;
    final next = memo
        ? data.removeMemo(item.id)
        : data.copyWith(
            ideas: data.ideas.where((idea) => idea.id != item.id).toList());
    final saved = await commit(next);
    notice(saved ? '削除しました' : '削除できませんでした。もう一度お試しください。');
    return saved;
  }

  Future<void> favoriteEntry(Entry item, bool memo) async {
    final entries = (memo ? data.memos : data.ideas)
        .map((entry) => entry.id == item.id ? entry.toggleFavorite() : entry)
        .toList();
    if (!await commit(
        memo ? data.copyWith(memos: entries) : data.copyWith(ideas: entries))) {
      notice('お気に入りを更新できませんでした');
    }
  }

  Widget favoriteButton(bool active, VoidCallback onPressed) => IconButton(
        tooltip: active ? 'お気に入りから外す' : 'お気に入りに登録',
        isSelected: active,
        selectedIcon: const Icon(Icons.favorite_rounded, color: heartPink),
        icon: const Icon(Icons.favorite_border_rounded, color: muted),
        onPressed: onPressed,
      );

  Widget resultCount(int count, {bool showFavorite = true}) {
    final selectedOrder = entryOrder;
    return Row(children: [
      Text('$count件', style: const TextStyle(color: muted)),
      Expanded(
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: selectedOrder != null
              ? Padding(
                  padding: const EdgeInsetsDirectional.only(start: 8),
                  child: InputChip(
                    label: Text(selectedOrder.label,
                        overflow: TextOverflow.ellipsis),
                    labelStyle: const TextStyle(color: blue, fontSize: 12),
                    backgroundColor: inputBlue,
                    side: const BorderSide(color: line),
                    deleteIconColor: blue,
                    deleteButtonTooltipMessage: '並び替えを解除',
                    onDeleted: () => setState(() => orders.remove(tab)),
                  ),
                )
              : null,
        ),
      ),
      IconButton(
        tooltip: '並び替え',
        icon:
            Icon(Icons.sort_rounded, color: entryOrder == null ? muted : blue),
        onPressed: showSortOptions,
      ),
      if (showFavorite)
        IconButton(
          tooltip: 'お気に入りのみ',
          isSelected: favoritesOnly,
          onPressed: () => setState(() => favoritesOnly = !favoritesOnly),
          icon:
              const Icon(Icons.favorite_border_rounded, color: muted, size: 20),
          selectedIcon:
              const Icon(Icons.favorite_rounded, color: heartPink, size: 20),
        ),
    ]);
  }

  Future<void> showSortOptions() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final currentTab = tab;
    final selected = await showModalBottomSheet<EntryOrder>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 460),
      backgroundColor: paper,
      builder: (sheet) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final order in [
                EntryOrder.newest,
                EntryOrder.oldest,
                if (currentTab == 1) ...[
                  EntryOrder.latestBroadcast,
                  EntryOrder.earliestBroadcast,
                ],
                if (currentTab == 3) ...[
                  EntryOrder.highest,
                  EntryOrder.lowest,
                ],
              ])
                ListTile(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  selected: order == orders[currentTab],
                  selectedTileColor: inputBlue,
                  selectedColor: blue,
                  title: Text(order.label),
                  trailing: order == orders[currentTab]
                      ? const Icon(Icons.check_rounded, size: 18)
                      : null,
                  onTap: () => Navigator.pop(sheet, order),
                ),
            ],
          ),
        ),
      ),
    );
    if (mounted && selected != null) {
      setState(() => orders[currentTab] = selected);
    }
  }

  Widget orderedList<T>({
    required List<Widget> header,
    required List<T> items,
    required String Function(T) id,
    required Widget Function(T) card,
    required NotebookData Function(int, int) reordered,
    bool allowReordering = true,
    List<Widget> footer = const [],
  }) =>
      ReorderableListView.builder(
        key: ValueKey(tab),
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 30),
        buildDefaultDragHandles: false,
        proxyDecorator: (child, index, animation) => AnimatedBuilder(
          animation: animation,
          child: child,
          builder: (context, child) {
            final lift = Curves.easeOut.transform(animation.value);
            return Transform.scale(
              scale: 1 + lift * 0.015,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  boxShadow: [
                    BoxShadow(
                      color: ink.withOpacity(0.2 * lift),
                      blurRadius: 14 * lift,
                      offset: Offset(0, 5 * lift),
                    ),
                  ],
                ),
                child: child,
              ),
            );
          },
        ),
        header: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: header),
        footer: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: footer),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return ReorderableDelayedDragStartListener(
            key: ValueKey(id(item)),
            index: index,
            enabled: allowReordering && items.length > 1,
            child: card(item),
          );
        },
        onReorder: (from, to) async {
          if (from == to || from + 1 == to) return;
          if (!await commit(reordered(from, to))) {
            notice('並び順を保存できませんでした');
          }
        },
      );

  Future<void> copyBody(String body) async {
    try {
      await Clipboard.setData(ClipboardData(text: body));
      notice('本文をコピーしました');
    } catch (_) {
      if (!mounted) return;
      await showDialog<void>(
          context: context,
          builder: (dialog) => AlertDialog(
                title: const Text('本文を選択してコピー'),
                content: SelectableText(body),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialog),
                      child: const Text('閉じる'))
                ],
              ));
    }
  }

  Future<void> restore() async {
    try {
      final file = await widget.storage.pickBackup();
      if (file == null || !mounted) return;
      final next = NotebookData.decode(file);
      if (!await confirm(
          'バックアップから復元',
          '現在のデータを、番組 ${next.programs.length}件・ブックマーク ${next.memos.length}件・ネタ ${next.ideas.length}件で置き換えます。',
          '復元する')) return;
      final saved = await commit(next);
      if (saved && mounted) go(0);
      notice(saved ? 'バックアップを復元しました' : '復元できませんでした。現在のデータは保持されています。');
    } on FormatException catch (error) {
      notice('読み込めませんでした。 ${error.message}');
    } catch (_) {
      notice('ファイルを読み込めませんでした');
    }
  }

  Future<void> importFromChatGpt() async {
    final count = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (context) => _ChatGptImportPage(
          records: records,
          onSave: commit,
        ),
      ),
    );
    if (count != null) notice('$count件を追加しました');
  }

  void export() {
    try {
      widget.storage.download(data.encode());
      notice('バックアップをダウンロードします');
    } catch (_) {
      notice('バックアップを書き出せませんでした');
    }
  }

  void openSource(Entry item) {
    final memo = data.memo(item.sourceMemoId);
    if (memo == null) return;
    showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
              scrollable: true,
              title: const Text('参照元のブックマーク'),
              content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entryLocation(memo),
                        style: const TextStyle(color: blue)),
                    const SizedBox(height: 8),
                    SelectableText(memo.body),
                    if (memo.insight.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(memo.insight)
                    ],
                  ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: const Text('閉じる'))
              ],
            ));
  }

  Future<void> openProgram(Program item) => Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (detailContext) => ValueListenableBuilder<NotebookData>(
            valueListenable: records,
            builder: (context, notebook, _) {
              final current = notebook.programs
                  .where((program) => program.id == item.id)
                  .firstOrNull;
              return Scaffold(
                appBar: AppBar(
                  toolbarHeight: 49,
                  backgroundColor: chromeBlue,
                  title: Text(current?.name ?? item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: headingStyle),
                  actions: [
                    IconButton(
                        tooltip: '削除',
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: current == null
                            ? null
                            : () async {
                                if (await deleteProgram(current) &&
                                    detailContext.mounted &&
                                    ModalRoute.of(detailContext)?.isCurrent ==
                                        true) {
                                  Navigator.pop(detailContext);
                                }
                              }),
                  ],
                ),
                body: current == null
                    ? null
                    : SafeArea(
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 560),
                            child: ListView(
                              padding: const EdgeInsets.all(16),
                              children: [
                                Surface(
                                  color: inputBlue,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      TextButton.icon(
                                          onPressed: () =>
                                              nameProgram(existing: current),
                                          icon: const Icon(Icons.edit_outlined),
                                          label: const Text('番組名を編集')),
                                      Wrap(
                                          spacing: 8,
                                          runSpacing: 6,
                                          children: [
                                            FilledButton(
                                                onPressed: () {
                                                  Navigator.pop(detailContext);
                                                  edit(
                                                      memo: true,
                                                      scope: item.id);
                                                },
                                                child: const Text('ブックマークを登録')),
                                            OutlinedButton(
                                                onPressed: () {
                                                  Navigator.pop(detailContext);
                                                  go(1, scope: item.id);
                                                },
                                                child:
                                                    const Text('この番組のブックマーク')),
                                            OutlinedButton(
                                                onPressed: () {
                                                  Navigator.pop(detailContext);
                                                  go(2, scope: item.id);
                                                },
                                                child: const Text('この番組のネタ')),
                                          ]),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Surface(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text('場面', style: sectionStyle),
                                      for (final part
                                          in notebook.segmentsFor(item.id))
                                        ListTile(
                                            contentPadding: EdgeInsets.zero,
                                            title: Text(part.name),
                                            trailing: IconButton(
                                                tooltip: '${part.name}を編集',
                                                icon: const Icon(
                                                    Icons.edit_outlined),
                                                onPressed: () => nameSegment(
                                                    item.id,
                                                    existing: part))),
                                      TextButton.icon(
                                          onPressed: () => nameSegment(item.id),
                                          icon: const Icon(Icons.add),
                                          label: const Text('場面を登録')),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
              );
            },
          ),
        ),
      );

  Future<bool> deleteProgram(Program item) async {
    final memoCount =
        data.memos.where((memo) => memo.programId == item.id).length;
    if (!await confirm(
        '番組を削除',
        '「${item.name}」と、場面・ブックマーク$memoCount件（神回を含む）を削除します。ネタの本文は残り、番組未定になります。',
        '削除する')) return false;
    if (!mounted) return false;
    final saved = await commit(data.removeProgram(item.id));
    if (mounted) notice(saved ? '番組を削除しました' : '番組を削除できませんでした');
    return saved;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: chromeBlue,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          toolbarHeight: 49,
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(height: 1, thickness: 1, color: line),
          ),
          title: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Image.asset('web/brand/radio-mark.png',
                  width: 24, height: 24, excludeFromSemantics: true),
            ),
            const SizedBox(width: 11),
            Flexible(
              child: Image.asset(
                'web/brand/wordmark.png',
                height: 22,
                alignment: AlignmentDirectional.centerStart,
                fit: BoxFit.contain,
                semanticLabel: 'ラジオネタ帳',
                errorBuilder: (context, error, stack) => const Text(
                  'ラジオネタ帳',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ]),
          actions: [
            PopupMenuButton<String>(
              tooltip: '取り込み・バックアップ',
              color: inputBlue,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: line)),
              position: PopupMenuPosition.under,
              icon: const Icon(Icons.more_horiz_rounded, color: ink),
              enabled: !loading && !loadError,
              onSelected: (item) => switch (item) {
                'chatgpt' => importFromChatGpt(),
                'export' => export(),
                _ => restore(),
              },
              itemBuilder: (context) => [
                backupOption(
                    'chatgpt', Icons.content_paste_rounded, 'ChatGPTから取り込む'),
                backupOption('export', Icons.download_rounded, 'バックアップを取得'),
                backupOption('restore', Icons.restore_rounded, 'バックアップから復元'),
              ],
            ),
          ],
        ),
        bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
            ? null
            : DecoratedBox(
                decoration: const BoxDecoration(
                  color: chromeBlue,
                  border: Border(top: BorderSide(color: Color(0xff8dc9e4))),
                ),
                child: SafeArea(
                    top: false,
                    minimum: EdgeInsets.only(
                        top: 1,
                        bottom:
                            MediaQuery.sizeOf(context).height < 500 ? 0 : 28),
                    child: NavigationBarTheme(
                        data: NavigationBarThemeData(
                          iconTheme: const WidgetStatePropertyAll(
                              IconThemeData(size: 20)),
                          labelTextStyle:
                              WidgetStateProperty.resolveWith((states) {
                            final selected =
                                states.contains(WidgetState.selected);
                            return TextStyle(
                                fontSize: 11,
                                height: 1.06,
                                fontFamily: '.AppleSystemUIFont',
                                fontFamilyFallback: const [
                                  '-apple-system',
                                  'BlinkMacSystemFont',
                                  'Hiragino Sans',
                                  'system-ui'
                                ],
                                color: selected
                                    ? (tab == 3 ? starInk : blue)
                                    : const Color(0xff516574),
                                fontWeight: FontWeight.w400);
                          }),
                        ),
                        child: NavigationBar(
                          height: 60,
                          elevation: 0,
                          backgroundColor: chromeBlue,
                          indicatorColor: programBlue,
                          selectedIndex: tab,
                          onDestinationSelected: (index) => go(index),
                          destinations: const [
                            NavigationDestination(
                                icon: Icon(Icons.home_outlined, color: muted),
                                selectedIcon:
                                    Icon(Icons.home_rounded, color: blue),
                                label: 'ホーム'),
                            NavigationDestination(
                                icon: Icon(Icons.bookmark_border_rounded,
                                    color: muted),
                                selectedIcon:
                                    Icon(Icons.bookmark_rounded, color: blue),
                                label: 'ブックマーク'),
                            NavigationDestination(
                                icon: Icon(Icons.edit_outlined, color: muted),
                                selectedIcon:
                                    Icon(Icons.edit_rounded, color: blue),
                                label: 'ネタ帳'),
                            NavigationDestination(
                                icon: Icon(Icons.star_border_rounded,
                                    color: starInk),
                                selectedIcon:
                                    Icon(Icons.star_rounded, color: starInk),
                                label: '神回'),
                          ],
                        )))),
        body: SafeArea(
            bottom: false,
            child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 940),
                  child: loading
                      ? const Center(child: CircularProgressIndicator())
                      : loadError
                          ? Center(
                              child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Text(
                                            '保存先を開けませんでした。ブラウザーの設定を確認してください。'),
                                        TextButton(
                                            onPressed: load,
                                            child: const Text('再試行')),
                                      ])))
                          : switch (tab) {
                              0 => home(),
                              1 => entriesPage(memo: true),
                              2 => entriesPage(memo: false),
                              _ => highlightsPage(),
                            },
                ))),
      );

  Widget home() {
    final recent = data.ideas
        .where((item) =>
            item.status == IdeaStatus.draft || item.status == IdeaStatus.spark)
        .take(2);
    final header = <Widget>[
      Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: [Color(0xff084369), Color(0xff196d99)],
          ),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Stack(children: [
          const Positioned.fill(
            child: CustomPaint(painter: SignalPainter()),
          ),
          Padding(
            padding: const EdgeInsets.all(22),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('聴いて、書きとめる。',
                  style: TextStyle(
                      color: paper,
                      fontSize: 25,
                      height: 1.3,
                      fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              const Text('あの夜の笑いと、自分のエピソードを一行から。',
                  style: TextStyle(
                      color: Color(0xffebf7ff), fontSize: 14, height: 1.55)),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 4, children: [
                FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: sky,
                        foregroundColor: ink,
                        minimumSize: const Size(0, 44)),
                    onPressed: () => edit(memo: true),
                    icon: const Icon(Icons.bookmark_add_outlined, size: 19),
                    label: const Text('ブックマークを登録')),
                FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: paper,
                        foregroundColor: ink,
                        minimumSize: const Size(0, 44)),
                    onPressed: () => edit(memo: false),
                    icon: const Icon(Icons.edit_outlined, size: 19),
                    label: const Text('ネタを書く')),
              ]),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 18),
      pageHeading('番組', Icons.podcasts_rounded, '番組を登録', () => nameProgram(),
          count: data.programs.length),
      const SizedBox(height: 6),
      if (data.programs.isEmpty) const Surface(child: Text('登録した番組がここに並びます')),
    ];
    return orderedList<Program>(
      header: header,
      items: data.programs,
      id: (item) => item.id,
      card: (item) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Surface(
              color: programBlue,
              padding: EdgeInsets.zero,
              child: ListTile(
                  dense: true,
                  leading: const Icon(Icons.podcasts_rounded, color: blue),
                  title: Text(item.name),
                  onTap: () => openProgram(item)))),
      reordered: (from, to) => data.copyWith(
          programs: reorderVisible(data.programs, data.programs, from, to)),
      footer: [
        if (recent.isNotEmpty) ...[
          const SizedBox(height: 20),
          const Text('最近の下書き', style: sectionStyle),
          const SizedBox(height: 8),
          for (final item in recent)
            entryCard(item, false, showFavorite: false),
        ]
      ],
    );
  }

  PopupMenuItem<String> backupOption(
          String value, IconData icon, String label) =>
      PopupMenuItem(
          value: value,
          child: Row(children: [
            Icon(icon, color: blue, size: 19),
            const SizedBox(width: 10),
            Flexible(
              child: Text(label,
                  style: const TextStyle(color: ink, fontSize: 14)),
            ),
          ]));

  Widget programFilter() => Selector<String>(
        compact: true,
        label: '番組',
        value: program,
        empty: 'すべての番組',
        options: {for (final item in data.programs) item.id: item.name},
        onChanged: (value) => setState(() {
          program = value;
          segment = null;
        }),
      );

  Widget bodySearch() => Align(
        alignment: AlignmentDirectional.centerStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 268),
          child: NotebookTextField(
              controller: search,
              label: '本文を検索',
              hideLabel: true,
              leading: Icons.search,
              onChanged: (_) => setState(() {})),
        ),
      );

  Widget entriesPage({required bool memo}) {
    final filtered = memo
        ? data.filterMemos(
            program: program,
            segment: segment,
            keyword: search.text,
            favoritesOnly: favoritesOnly)
        : data.filterIdeas(
            program: program,
            status: status,
            keyword: search.text,
            favoritesOnly: favoritesOnly);
    final visible = entryOrder?.apply(filtered) ?? filtered;
    return orderedList<Entry>(
        header: entryListHeader(
          heading: pageHeading(
              memo ? 'ブックマーク' : 'ネタ帳',
              memo ? Icons.bookmark_outline_rounded : Icons.edit_note_rounded,
              memo ? '登録' : 'ネタを書く',
              () => edit(memo: memo, scope: program)),
          filters: [
            programFilter(),
            if (memo && program != null)
              Selector<String>(
                  compact: true,
                  label: '場面',
                  value: segment,
                  empty: 'すべての場面',
                  options: {
                    for (final item in data.segmentsFor(program))
                      item.id: item.name
                  },
                  onChanged: (value) => setState(() => segment = value)),
            if (!memo)
              Selector<IdeaStatus>(
                  compact: true,
                  label: '投稿状態',
                  value: status,
                  empty: 'すべての状態',
                  options: {
                    for (final value in IdeaStatus.values) value: value.label
                  },
                  onChanged: (value) => setState(() => status = value)),
          ],
          count: visible.length,
          emptyMessage: memo ? '該当するブックマークはありません' : '該当するネタはありません',
        ),
        items: visible,
        allowReordering: entryOrder == null,
        id: (item) => item.id,
        card: (item) => entryCard(item, memo),
        reordered: (from, to) => memo
            ? data.copyWith(
                memos: reorderVisible(data.memos, visible, from, to))
            : data.copyWith(
                ideas: reorderVisible(data.ideas, visible, from, to)));
  }

  Widget highlightsPage() {
    final filtered = data
        .filterMemos(program: program, keyword: search.text)
        .where((item) => item.highlight)
        .toList();
    final entries = entryOrder?.apply(filtered) ?? filtered;
    return orderedList<Entry>(
      header: entryListHeader(
        heading: pageHeading('神回', Icons.star_outline_rounded, '登録',
            () => edit(memo: true, scope: program, highlight: true)),
        filters: [programFilter()],
        count: entries.length,
        emptyMessage: '該当する神回はありません',
        showFavorite: false,
      ),
      items: entries,
      allowReordering: entryOrder == null,
      id: (item) => item.id,
      card: (item) =>
          entryCard(item, true, showFavorite: false, showScore: true),
      reordered: (from, to) =>
          data.copyWith(memos: reorderVisible(data.memos, entries, from, to)),
    );
  }

  List<Widget> entryListHeader({
    required Widget heading,
    required List<Widget> filters,
    required int count,
    required String emptyMessage,
    bool showFavorite = true,
  }) =>
      [
        heading,
        const SizedBox(height: 8),
        bodySearch(),
        const SizedBox(height: 7),
        Wrap(spacing: 6, runSpacing: 6, children: filters),
        resultCount(count, showFavorite: showFavorite),
        if (count == 0) Surface(child: Text(emptyMessage)),
      ];

  Widget pageHeading(
      String title, IconData icon, String action, VoidCallback onPressed,
      {int? count}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: chromeBlue,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: line),
      ),
      child: Row(children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: const Color(0xffd4edfa),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 15, color: blue),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Row(children: [
            Flexible(
                child: Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: headingStyle)),
            if (count != null) ...[
              const SizedBox(width: 7),
              Text('$count件',
                  style: const TextStyle(color: muted, fontSize: 13)),
            ],
          ]),
        ),
        const SizedBox(width: 10),
        registrationButton(action, onPressed),
      ]),
    );
  }

  Widget registrationButton(String label, VoidCallback onPressed) =>
      FilledButton.icon(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: registrationBlue,
          foregroundColor: ink,
          padding: const EdgeInsets.symmetric(horizontal: 11),
        ),
        icon: const Icon(Icons.add, size: 17),
        label: Text(label),
      );

  String entryLocation(Entry item) => [
        data.programName(item.programId) ?? '番組未定',
        if (data.segmentName(item.segmentId) case final name?) name,
        if (item.airDate.isNotEmpty) item.airDate,
        if (item.marker.isNotEmpty) item.marker,
      ].join('　');

  Widget entryCard(Entry item, bool memo,
          {bool showFavorite = true, bool showScore = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Surface(
          color: inputBlue,
          padding: EdgeInsets.zero,
          child: Row(children: [
            Expanded(
              child: ListTile(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15)),
                dense: true,
                title: Text(item.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                    [entryLocation(item), if (!memo) item.status.label]
                        .join('　'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: muted)),
                onTap: () => openEntry(item.id, memo),
              ),
            ),
            if (showFavorite)
              favoriteButton(item.favorite, () => favoriteEntry(item, memo)),
            if (showScore && item.score != null)
              Padding(
                padding: const EdgeInsets.only(right: 7),
                child: scoreBadge(item.score!),
              ),
            const SizedBox(width: 4),
          ]),
        ),
      );

  Future<void> openEntry(String id, bool memo) async {
    final item = (memo ? data.memos : data.ideas)
        .where((entry) => entry.id == id)
        .firstOrNull;
    if (item == null) return;
    final saved = await Navigator.of(context).push(MaterialPageRoute<Entry>(
      builder: (detailContext) => EntryEditor(
        data: data,
        memo: memo,
        existing: item,
        onSave: (entry) => saveEntry(entry, memo: memo, creating: false),
        onCopy: (body) => copyBody(body),
        onDelete: () => remove(item, memo),
        onSource: item.sourceMemoId == null ? null : () => openSource(item),
      ),
    ));
    if (saved != null && mounted) notice('保存しました');
  }
}

const sectionStyle = TextStyle(fontSize: 19, fontWeight: FontWeight.w500);

Widget scoreBadge(int score) => DecoratedBox(
      decoration: BoxDecoration(
          color: starTint, borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text('$score点',
            style:
                const TextStyle(color: starInk, fontWeight: FontWeight.w700)),
      ),
    );

class SignalPainter extends CustomPainter {
  const SignalPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width + 10, size.height * 0.74);
    final ring = Paint()
      ..color = const Color(0x36c8e8f7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;
    for (final radius in [42.0, 72.0, 103.0, 134.0]) {
      canvas.drawCircle(center, radius, ring);
    }
  }

  @override
  bool shouldRepaint(SignalPainter oldDelegate) => false;
}

class Surface extends StatelessWidget {
  const Surface(
      {super.key,
      required this.child,
      this.color = paper,
      this.padding = const EdgeInsets.all(15)});
  final Widget child;
  final Color color;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Material(
        color: color,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
            side: const BorderSide(color: line)),
        child: Padding(padding: padding, child: child),
      );
}

class Selector<T> extends StatelessWidget {
  const Selector(
      {super.key,
      this.value,
      required this.label,
      required this.empty,
      required this.options,
      required this.onChanged,
      this.allowEmpty = true,
      this.compact = false,
      this.firstOption});
  final T? value;
  final String label;
  final String empty;
  final Map<T, String> options;
  final ValueChanged<T?> onChanged;
  final bool allowEmpty;
  final bool compact;
  final T? firstOption;

  @override
  Widget build(BuildContext context) {
    final choices = <T?, String>{
      if (firstOption != null && options.containsKey(firstOption))
        firstOption: options[firstOption]!,
      if (allowEmpty) null: empty,
      for (final option in options.entries)
        if (option.key != firstOption) option.key: option.value,
    };
    final field = Theme(
      data: Theme.of(context).copyWith(
        buttonTheme: ButtonTheme.of(context).copyWith(alignedDropdown: true),
        focusColor: programBlue,
        hoverColor: programBlue,
        highlightColor: programBlue,
      ),
      child: DropdownButtonFormField<T>(
        key: ValueKey((label, value)),
        value: value,
        isExpanded: true,
        elevation: 2,
        dropdownColor: const Color(0xfff3faff),
        borderRadius: BorderRadius.circular(12),
        icon: const Icon(Icons.keyboard_arrow_down_rounded, color: blue),
        style: compact
            ? const TextStyle(
                fontFamily: 'Notebook Sans', fontSize: 13, color: ink)
            : null,
        decoration: InputDecoration(
            labelText: label,
            isDense: true,
            contentPadding: compact
                ? const EdgeInsets.symmetric(horizontal: 9, vertical: 6)
                : null),
        hint: Text(empty, maxLines: 1, overflow: TextOverflow.ellipsis),
        selectedItemBuilder: (context) => [
          for (final title in choices.values)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
        ],
        items: [
          for (final choice in choices.entries)
            DropdownMenuItem<T>(
              value: choice.key,
              child: Row(children: [
                Expanded(
                  child: Text(choice.value,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                if (choice.key == value) ...[
                  const SizedBox(width: 8),
                  const Icon(Icons.check_rounded, color: blue, size: 18),
                ],
              ]),
            ),
        ],
        onChanged: onChanged,
      ),
    );
    return compact
        ? ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 142), child: field)
        : field;
  }
}

String? requiredText(String? value) =>
    value == null || value.trim().isEmpty ? '入力してください' : null;
const saveError = '保存できませんでした。入力を残しています。別のタブで編集中の場合はそちらを確認してください。';

class NameEditor<T> extends StatefulWidget {
  const NameEditor(
      {super.key,
      required this.title,
      required this.fieldLabel,
      this.initial,
      required this.onSave});
  final String title;
  final String fieldLabel;
  final String? initial;
  final Future<T?> Function(String) onSave;
  @override
  State<NameEditor<T>> createState() => _NameEditorState<T>();
}

class _NameEditorState<T> extends State<NameEditor<T>> {
  final form = GlobalKey<FormState>();
  late final name = NotebookEditingController(text: widget.initial);
  bool busy = false;
  bool failed = false;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      failed = false;
    });
    final result = await widget.onSave(name.text.trim());
    if (!mounted) return;
    if (result != null) {
      Navigator.pop(context, result);
    } else {
      setState(() {
        busy = false;
        failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: !busy,
      child: AlertDialog(
        scrollable: true,
        title: Text(widget.title),
        content: SizedBox(
            width: 380,
            child: Form(
                key: form,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  NotebookTextField(
                      controller: name,
                      label: widget.fieldLabel,
                      validator: requiredText,
                      onFieldSubmitted: (_) => save()),
                  if (failed)
                    const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(saveError)),
                ]))),
        actions: [
          TextButton(
              onPressed: busy ? null : () => Navigator.pop(context),
              child: const Text('キャンセル')),
          FilledButton(
              onPressed: busy ? null : save, child: Text(busy ? '保存中…' : '保存')),
        ],
      ));
}

class EntryEditor extends StatefulWidget {
  const EntryEditor(
      {super.key,
      required this.data,
      required this.memo,
      this.scope,
      this.existing,
      this.highlight = false,
      required this.onSave,
      this.onCopy,
      this.onDelete,
      this.onSource});
  final NotebookData data;
  final bool memo;
  final String? scope;
  final Entry? existing;
  final bool highlight;
  final Future<bool> Function(Entry) onSave;
  final ValueChanged<String>? onCopy;
  final Future<bool> Function()? onDelete;
  final VoidCallback? onSource;

  @override
  State<EntryEditor> createState() => _EntryEditorState();
}

class _EntryEditorState extends State<EntryEditor> {
  final form = GlobalKey<FormState>();
  late final body = NotebookEditingController(text: widget.existing?.body);
  late final insight =
      NotebookEditingController(text: widget.existing?.insight);
  late String date = widget.existing?.airDate ?? '';
  late String marker = widget.existing?.marker ?? '';
  late String? program = widget.existing != null
      ? widget.existing!.programId
      : widget.scope ??
          (widget.memo && widget.data.programs.length == 1
              ? widget.data.programs.single.id
              : null);
  late String? segment = widget.existing != null
      ? widget.existing!.segmentId
      : widget.data.episodeFor(program);
  late IdeaStatus status = widget.existing?.status ?? IdeaStatus.spark;
  late bool highlight = widget.existing?.highlight ?? widget.highlight;
  late int? score = widget.existing?.score;
  bool busy = false;
  bool failed = false;
  bool missingProgram = false;

  @override
  void dispose() {
    body.dispose();
    insight.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    if (widget.memo && program == null) {
      setState(() => missingProgram = true);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      busy = true;
      failed = false;
    });
    final previous = widget.existing;
    final entry = Entry(
        id: previous?.id ?? newId(),
        body: body.text.trim(),
        programId: program,
        segmentId: segment,
        tags: previous?.tags ?? const [],
        insight: insight.text.trim(),
        airDate: date,
        marker: marker,
        url: previous?.url ?? '',
        status: status,
        favorite: previous?.favorite ?? false,
        highlight: widget.memo && highlight,
        score: widget.memo ? score : null,
        createdAt:
            previous == null ? DateTime.now().toUtc() : previous.createdAt,
        sourceMemoId: previous?.sourceMemoId);
    final saved = await widget.onSave(entry);
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context, entry);
    } else {
      setState(() {
        busy = false;
        failed = true;
      });
    }
  }

  Future<void> delete() async {
    if (busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => busy = true);
    final deleted = await widget.onDelete!();
    if (!mounted) return;
    if (deleted) {
      Navigator.pop(context);
    } else {
      setState(() => busy = false);
    }
  }

  Future<void> pickBroadcastDate() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final saved = DateTime.tryParse(date);
    final result = await showDialog<DateTime>(
        context: context,
        builder: (context) => BroadcastCalendar(
            initial:
                saved != null && saved.year >= 1 ? saved : DateTime.now()));
    if (!mounted || result == null) return;
    setState(() => date = result.toIso8601String().split('T').first);
  }

  Future<void> pickMarker() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final result = await showDialog<String>(
        context: context, builder: (context) => MarkerPicker(initial: marker));
    if (mounted && result != null) setState(() => marker = result);
  }

  Widget pickerField(String label, String value, String? hint, IconData icon,
          VoidCallback onTap,
          {VoidCallback? clear}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(label, style: fieldLabelStyle),
        const SizedBox(height: 4),
        Surface(
            color: inputBlue,
            padding: EdgeInsets.zero,
            child: ListTile(
                dense: true,
                leading: Tooltip(message: label, child: Icon(icon, size: 19)),
                title: value.isNotEmpty
                    ? Text(value)
                    : hint != null
                        ? Text(hint)
                        : null,
                onTap: busy ? null : onTap,
                trailing: clear == null
                    ? null
                    : IconButton(
                        tooltip: '$labelをクリア',
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: busy ? null : clear))),
      ]);

  Widget editorForm() => Form(
      key: form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NotebookTextField(
              controller: body,
              label: widget.memo ? '一行の要約' : 'ネタ本文',
              minLines: widget.memo ? 1 : 2,
              maxLines: widget.memo ? 1 : 5,
              validator: requiredText),
          const SizedBox(height: 10),
          Selector<String>(
              label: '番組',
              empty: widget.memo ? '番組を選ぶ' : '番組未定',
              value: program,
              options: {
                for (final item in widget.data.programs) item.id: item.name
              },
              onChanged: (value) => setState(() {
                    program = value;
                    missingProgram = false;
                    segment = widget.data.episodeFor(value);
                  })),
          if (missingProgram) const Text('番組を選んでください'),
          if (program != null) ...[
            const SizedBox(height: 9),
            Selector<String>(
                label: '場面',
                empty: 'コーナー未定',
                value: segment,
                firstOption: widget.data.episodeFor(program),
                options: {
                  for (final item in widget.data.segmentsFor(program))
                    item.id: item.name
                },
                onChanged: (value) => setState(() => segment = value)),
          ],
          const SizedBox(height: 9),
          if (widget.memo) ...[
            Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilterChip(
                    avatar: Icon(
                        highlight
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        size: 18,
                        color: starInk),
                    selected: highlight,
                    showCheckmark: false,
                    selectedColor: starTint,
                    onSelected: busy
                        ? null
                        : (value) => setState(() => highlight = value),
                    label: const Text('神回に登録'))),
            if (highlight) ...[
              const SizedBox(height: 8),
              scoreField(),
              const SizedBox(height: 12),
            ],
            pickerField('放送日', date, 'カレンダーから選ぶ', Icons.calendar_today_outlined,
                pickBroadcastDate,
                clear: date.isEmpty ? null : () => setState(() => date = '')),
            const SizedBox(height: 9),
            NotebookTextField(
                controller: insight,
                label: 'どこが面白かったか',
                minLines: 2,
                maxLines: 4),
            const SizedBox(height: 9),
            pickerField(
                '時刻の目印', marker, null, Icons.schedule_rounded, pickMarker),
          ] else
            Selector<IdeaStatus>(
                label: '投稿状態',
                empty: '思いつき',
                allowEmpty: false,
                value: status,
                options: {
                  for (final value in IdeaStatus.values) value: value.label
                },
                onChanged: (value) =>
                    setState(() => status = value ?? IdeaStatus.spark)),
          if (widget.existing?.url case final source?
              when source.isNotEmpty) ...[
            const SizedBox(height: 8),
            SelectableText('出典　$source', style: const TextStyle(color: muted)),
          ],
          if (widget.onSource != null)
            Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                    onPressed: widget.onSource, child: const Text('参照元を見る'))),
          if (failed)
            const Padding(
                padding: EdgeInsets.only(top: 8), child: Text(saveError)),
        ],
      ));

  Future<void> pickScore() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final result = await showDialog<int>(
      context: context,
      builder: (context) => ScorePicker(initial: score ?? 50),
    );
    if (mounted && result != null) setState(() => score = result);
  }

  Widget scoreField() => Surface(
        color: inputBlue,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Column(children: [
          Row(children: [
            const Icon(Icons.star_rounded, color: starInk, size: 19),
            const SizedBox(width: 6),
            const Expanded(child: Text('点数', style: fieldLabelStyle)),
            TextButton(
              onPressed: busy ? null : pickScore,
              style: TextButton.styleFrom(
                  foregroundColor: starInk, backgroundColor: starTint),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(score == null ? '未採点' : '$score点',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(width: 3),
                const Icon(Icons.expand_more_rounded, size: 16),
              ]),
            ),
          ]),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              tickMarkShape: SliderTickMarkShape.noTickMark,
            ),
            child: Slider(
              value: (score ?? 50).toDouble(),
              max: 100,
              divisions: 20,
              activeColor: blue,
              inactiveColor: line,
              semanticFormatterCallback: (value) => '点数 ${value.round()}点',
              onChanged: busy
                  ? null
                  : (value) => setState(() => score = value.round()),
              onChangeEnd: busy
                  ? null
                  : (value) => setState(() => score = value.round()),
            ),
          ),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('0点', style: TextStyle(color: muted)),
              Text('100点', style: TextStyle(color: muted)),
            ],
          ),
        ]),
      );

  Widget saveButton() => FilledButton(
      onPressed: busy ? null : save, child: Text(busy ? '保存中…' : '保存'));

  @override
  Widget build(BuildContext context) {
    final previous = widget.existing;
    return PopScope(
        canPop: !busy,
        child: previous == null
            ? AlertDialog(
                scrollable: true,
                insetPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                title: Text(widget.memo ? 'ブックマークを登録' : 'ネタを書く'),
                content: SizedBox(width: 410, child: editorForm()),
                actions: [
                    TextButton(
                        onPressed: busy ? null : () => Navigator.pop(context),
                        child: const Text('キャンセル')),
                    saveButton()
                  ])
            : Scaffold(
                appBar: AppBar(
                    toolbarHeight: 49,
                    backgroundColor: chromeBlue,
                    title: Text(previous.body,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: headingStyle),
                    actions: [
                      TextButton(
                          onPressed:
                              busy ? null : () => widget.onCopy!(body.text),
                          child: const Text('コピー')),
                      IconButton(
                          tooltip: '削除',
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: busy ? null : delete),
                    ]),
                body: SafeArea(
                    child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: ListView(
                              padding: const EdgeInsets.all(16),
                              children: [
                                editorForm(),
                                const SizedBox(height: 12),
                                Align(
                                    alignment: AlignmentDirectional.centerEnd,
                                    child: saveButton()),
                              ]),
                        ))),
              ));
  }
}

const fieldLabelStyle = TextStyle(color: ink, fontWeight: FontWeight.w600);

class _ChatGptImportPage extends StatefulWidget {
  const _ChatGptImportPage({required this.records, required this.onSave});
  final ValueListenable<NotebookData> records;
  final Future<bool> Function(NotebookData) onSave;

  @override
  State<_ChatGptImportPage> createState() => _ChatGptImportPageState();
}

class _ChatGptImportPageState extends State<_ChatGptImportPage> {
  final response = NotebookEditingController();
  final scroll = ScrollController();
  ChatGptImport? preview;
  NotebookData? reviewed;
  String? error;
  bool busy = false;

  @override
  void dispose() {
    response.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> copyPrompt() async {
    try {
      await Clipboard.setData(const ClipboardData(text: chatGptPrompt));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ChatGPTへの指示をコピーしました')),
        );
      }
    } catch (_) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: const Text('指示を選択してコピー'),
          content: const SelectableText(chatGptPrompt),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('閉じる'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> paste() async {
    final before = response.value;
    ClipboardData? clipboard;
    try {
      clipboard = await Clipboard.getData(Clipboard.kTextPlain);
    } catch (_) {
      // The browser may require a paste gesture in the text field.
    }
    if (!mounted || busy || preview != null || response.value != before) return;
    final text = clipboard?.text;
    setState(() {
      if (text != null && text.isNotEmpty) response.text = text;
      error = text == null || text.isEmpty
          ? '回答欄を長押しして貼り付けてください。'
          : null;
    });
  }

  void review() {
    FocusManager.instance.primaryFocus?.unfocus();
    final current = widget.records.value;
    try {
      final result = ChatGptImport.preview(response.text, current);
      setState(() {
        preview = result;
        reviewed = current;
        error = null;
      });
      if (scroll.hasClients) scroll.jumpTo(0);
    } on FormatException catch (invalid) {
      setState(() => error = invalid.message);
    }
  }

  Future<void> save() async {
    final batch = preview;
    if (busy || batch == null || batch.rows.isEmpty) return;
    if (!identical(reviewed, widget.records.value)) {
      review();
      setState(() => error = '記録が更新されました。追加内容をもう一度確認してください。');
      return;
    }
    setState(() => busy = true);
    final saved = await widget.onSave(batch.next);
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop(batch.rows.length);
    } else {
      setState(() {
        busy = false;
        error = saveError;
      });
    }
  }

  Widget previewCard(ImportRow row) => Surface(
        color: inputBlue,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text([
              row.type.label,
              if (row.program case final name?) name,
              if (row.segment case final name?) name,
              if (row.type == ImportType.idea) row.entry.status.label,
              if (row.entry.favorite) 'お気に入り',
            ].join('　'), style: fieldLabelStyle),
            const SizedBox(height: 4),
            Text(row.entry.body),
            for (final detail in [
              row.entry.airDate,
              row.entry.marker,
              row.entry.insight,
              row.entry.url,
              if (row.entry.score case final score?) '$score点',
              row.entry.tags.join('、'),
            ].where((value) => value.isNotEmpty))
              Text(detail, style: const TextStyle(color: muted)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final batch = preview;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 49,
          backgroundColor: chromeBlue,
          title: const Text('ChatGPTから取り込む', style: headingStyle),
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.all(16),
                children: [
                  if (batch == null) ...[
                    const Text('指示をChatGPTに貼り、ネタやブックマークの内容を口頭で伝えます。返ってきたJSONを下に貼り付けてください。'),
                    const SizedBox(height: 8),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: OutlinedButton(
                        onPressed: copyPrompt,
                        child: const Text('ChatGPTへの指示をコピー'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    NotebookTextField(
                      controller: response,
                      label: 'ChatGPTの回答',
                      minLines: 3,
                      maxLines: 6,
                      onChanged: (_) {
                        if (error != null) setState(() => error = null);
                      },
                    ),
                  ] else ...[
                    Text('追加する記録 ${batch.rows.length}件', style: headingStyle),
                    if (batch.skipped > 0) Text('同じ内容 ${batch.skipped}件をスキップ'),
                    if (batch.newPrograms.isNotEmpty)
                      Text('新しい番組　${batch.newPrograms.join('、')}'),
                  ],
                  const SizedBox(height: 8),
                  if (error case final message?)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(message,
                          style: TextStyle(color: Theme.of(context).colorScheme.error)),
                    ),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (batch == null) ...[
                        OutlinedButton(onPressed: paste, child: const Text('貼り付け')),
                        FilledButton(onPressed: review, child: const Text('内容を確認')),
                      ] else ...[
                        OutlinedButton(
                          onPressed: busy ? null : () => setState(() {
                            preview = null;
                            error = null;
                          }),
                          child: const Text('入力に戻る'),
                        ),
                        FilledButton(
                          onPressed: busy || batch.rows.isEmpty ? null : save,
                          child: Text(busy ? '追加中…' : '追加する'),
                        ),
                      ],
                    ],
                  ),
                  if (batch != null)
                    for (final row in batch.rows) ...[
                      const SizedBox(height: 8),
                      previewCard(row),
                    ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class NotebookEditingController extends TextEditingController {
  NotebookEditingController({super.text});

  @override
  set value(TextEditingValue incoming) {
    final selection = incoming.selection;
    final composing = incoming.composing;
    if (defaultTargetPlatform == TargetPlatform.iOS &&
        incoming.isComposingRangeValid &&
        !composing.isCollapsed &&
        selection.isCollapsed &&
        selection.extentOffset == composing.end &&
        incoming.text.codeUnitAt(composing.end - 1) != 0x0A) {
      // The Flutter web editor sends a UTF-16 offset without line affinity.
      // At a soft wrap, keep the caret beside the last composing character.
      incoming = incoming.copyWith(
        selection: selection.copyWith(affinity: TextAffinity.upstream),
      );
    }
    super.value = incoming;
  }
}

class NotebookTextField extends StatelessWidget {
  const NotebookTextField(
      {super.key,
      required this.controller,
      required this.label,
      this.minLines = 1,
      this.maxLines = 1,
      this.hideLabel = false,
      this.leading,
      this.validator,
      this.onChanged,
      this.onFieldSubmitted});
  final TextEditingController controller;
  final String label;
  final int minLines;
  final int maxLines;
  final bool hideLabel;
  final IconData? leading;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!hideLabel) ...[
          Text(label, style: fieldLabelStyle),
          const SizedBox(height: 4)
        ],
        Focus(
            onFocusChange: (focused) {
              if (!focused || hideLabel) return;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (context.mounted)
                  Scrollable.ensureVisible(context,
                      alignment: 0.14,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOut);
              });
            },
            child: Semantics(
                label: label,
                child: ScrollConfiguration(
                    behavior: const MaterialScrollBehavior()
                        .copyWith(scrollbars: false),
                    child: TextFormField(
                      controller: controller,
                      autocorrect: false,
                      enableSuggestions: false,
                      spellCheckConfiguration:
                          const SpellCheckConfiguration.disabled(),
                      minLines: minLines,
                      maxLines: maxLines,
                      textInputAction: maxLines == 1
                          ? TextInputAction.done
                          : TextInputAction.newline,
                      style: const TextStyle(fontSize: 16, height: 1.35),
                      scrollPadding: const EdgeInsets.fromLTRB(14, 24, 14, 40),
                      decoration: InputDecoration(
                          hintText: hideLabel ? label : null,
                          prefixIcon:
                              leading == null ? null : Icon(leading, size: 18),
                          prefixIconConstraints:
                              const BoxConstraints(minWidth: 33),
                          isDense: true),
                      validator: validator,
                      onChanged: onChanged,
                      onFieldSubmitted: onFieldSubmitted,
                    )))),
      ]);
}

class NotebookScrollBehavior extends MaterialScrollBehavior {
  const NotebookScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices =>
      {...super.dragDevices, PointerDeviceKind.mouse};

  @override
  Widget buildScrollbar(
          BuildContext context, Widget child, ScrollableDetails details) =>
      details.direction == AxisDirection.down
          ? Scrollbar(controller: details.controller, child: child)
          : child;
}
