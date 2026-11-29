import 'storage_stub.dart' if (dart.library.js_interop) 'storage_web.dart'
    as platform;

abstract interface class NotebookStorage {
  Future<String?> read();
  String? readPreview();
  Future<void> write(String data, {required String? previous});
  Future<String?> pickBackup();
  void download(String data);
}

class BrowserNotebookStorage implements NotebookStorage {
  const BrowserNotebookStorage();
  @override
  Future<String?> read() => platform.readNotebook();
  @override
  String? readPreview() => platform.readPreview();
  @override
  Future<void> write(String data, {required String? previous}) =>
      platform.writeNotebook(data, previous);
  @override
  Future<String?> pickBackup() => platform.pickBackup();
  @override
  void download(String data) => platform.downloadBackup(data);
}
