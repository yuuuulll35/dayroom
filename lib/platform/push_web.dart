import 'dart:js_interop';

@JS('dayroomPush.supported')
external JSBoolean _supported();

@JS('dayroomPush.standalone')
external JSBoolean _standalone();

@JS('dayroomPush.permission')
external JSString _permission();

@JS('dayroomPush.subscribe')
external JSPromise<JSString?> _subscribe(JSString key);

@JS('dayroomPush.current')
external JSPromise<JSString?> _current();

@JS('dayroomPush')
external JSObject? get _helper;

bool pushSupported() => _helper != null && _supported().toDart;

bool isStandalone() => _helper != null && _standalone().toDart;

String pushPermission() => pushSupported() ? _permission().toDart : 'unsupported';

Future<String?> pushSubscribe(String vapidKey) async {
  if (!pushSupported()) return null;
  try {
    return (await _subscribe(vapidKey.toJS).toDart)?.toDart;
  } catch (_) {
    return null;
  }
}

Future<String?> pushCurrent() async {
  if (!pushSupported()) return null;
  try {
    return (await _current().toDart)?.toDart;
  } catch (_) {
    return null;
  }
}
