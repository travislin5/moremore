import 'dart:js_interop';

@JS('window.open')
external void _windowOpen(JSString url, JSString target);

bool openExternalUrl(String url) {
  _windowOpen(url.toJS, '_blank'.toJS);
  return true;
}

String currentAppOrigin() {
  final origin = Uri.base.origin.trim();
  return origin.endsWith('/') ? origin.substring(0, origin.length - 1) : origin;
}
