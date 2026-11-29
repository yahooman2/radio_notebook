import 'dart:js_interop';

@JS('radioNotebookPlatform.read')
external JSPromise<JSString?> _read();
@JS('radioNotebookPlatform.preview')
external String? _preview();
@JS('radioNotebookPlatform.write')
external JSPromise<JSAny?> _write(String data, String? previous);
@JS('radioNotebookPlatform.pick')
external JSPromise<JSString?> _pick();
@JS('radioNotebookPlatform.download')
external void _download(String data);

Future<String?> readNotebook() async => (await _read().toDart)?.toDart;
String? readPreview() => _preview();
Future<void> writeNotebook(String data, String? previous) async {
  await _write(data, previous).toDart;
}

Future<String?> pickBackup() async => (await _pick().toDart)?.toDart;
void downloadBackup(String data) => _download(data);
