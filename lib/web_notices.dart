import 'dart:convert';

import 'package:http/http.dart' as http;

import 'platform/push.dart';
import 'platform/web_db.dart';

class WebNoticeItem {
  const WebNoticeItem(this.at, this.title, this.body);
  final DateTime at;
  final String title;
  final String body;

  Map<String, Object> toJson() => {'at': at.millisecondsSinceEpoch, 'title': title, 'body': body};
}

String webNoticeText({required bool supported, required bool standalone, required String permission}) {
  if (!supported) {
    return standalone ? '이 기기에서는 알림을 받을 수 없어요.' : '사파리 공유 버튼 → 홈 화면에 추가한 뒤, 홈 화면의 dayroom으로 열어야 알림을 받을 수 있어요.';
  }
  if (permission == 'denied') return '알림이 꺼져 있어요. 설정 → 알림 → dayroom에서 켜 주세요.';
  return '알림을 켜지 못했어요. 잠시 뒤 다시 눌러 주세요.';
}

class WebNotices {
  WebNotices({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  String? _key;
  String? _sub;
  String? _sentSig;

  static const _sigKey = '${webPrefix}push_sig';

  bool get supported => pushSupported();
  bool get standalone => isStandalone();
  bool get subscribed => _sub != null;

  Uri _api(String path) => Uri.base.resolve('api/$path');

  Future<String?> _vapidKey() async {
    if (_key != null) return _key;
    try {
      final res = await _client.get(_api('key'));
      if (res.statusCode == 200) _key = (jsonDecode(res.body) as Map)['key'] as String?;
    } catch (_) {}
    return _key;
  }

  Future<void> init() async {
    if (!supported) return;
    _sub = await pushCurrent();
    try {
      _sentSig = await webGetText(_sigKey);
    } catch (_) {}
    await _vapidKey();
  }

  Future<bool> enable() async {
    if (!supported) return false;
    final key = _key ?? await _vapidKey();
    if (key == null) return false;
    final sub = await pushSubscribe(key);
    if (sub == null) return false;
    if (sub != _sub) _sentSig = null;
    _sub = sub;
    return true;
  }

  Future<bool> upload(List<WebNoticeItem> items) async {
    final sub = _sub;
    if (sub == null) return false;
    final list = [for (final i in items) i.toJson()];
    final body = jsonEncode({'sub': jsonDecode(sub), 'items': list});
    final sig = '${sub.hashCode}:${jsonEncode(list).hashCode}';
    if (sig == _sentSig) return true;
    try {
      final res = await _client.post(_api('plan'), headers: {'content-type': 'application/json'}, body: body);
      if (res.statusCode != 200) return false;
      _sentSig = sig;
      await webPutText(_sigKey, sig);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> sendTest(String title, String body) async {
    final sub = _sub;
    if (sub == null) return false;
    try {
      final res = await _client.post(
        _api('test'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'sub': jsonDecode(sub), 'title': title, 'body': body}),
      );
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
