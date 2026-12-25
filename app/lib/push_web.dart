import 'dart:js_interop';

@JS('bengoAlerts')
external JSPromise<JSString> _subscribe(JSString key);
Future<String> subscribeAlerts(String key) async =>
    (await _subscribe(key.toJS).toDart).toDart;
