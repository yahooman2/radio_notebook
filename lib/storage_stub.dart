Future<String?> readNotebook() async => null;
String? readPreview() => null;
Future<void> writeNotebook(String data, String? previous) async =>
    throw UnsupportedError('ブラウザーの保存先が必要です');
Future<String?> pickBackup() async => null;
void downloadBackup(String data) => throw UnsupportedError('ブラウザーで開いてください');
