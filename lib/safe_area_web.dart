import 'dart:js_interop';

@JS('radioNotebookPlatform.safeInset')
external double _safeInset(String edge);

({double top, double right, double bottom, double left}) webSafeArea() => (
      top: _safeInset('top'),
      right: _safeInset('right'),
      bottom: _safeInset('bottom'),
      left: _safeInset('left')
    );
