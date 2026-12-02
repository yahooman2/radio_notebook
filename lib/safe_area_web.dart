import 'dart:js_interop';

@JS('radioNotebookPlatform.watchSafeArea')
external JSFunction _watchSafeArea(JSFunction callback);

void Function() watchSafeArea(
    void Function(double top, double right, double bottom, double left)
        onChange) {
  final stop = _watchSafeArea(onChange.toJS);
  return () => stop.callAsFunction();
}
