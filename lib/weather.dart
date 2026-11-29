import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

enum WeatherKind { clear, cloudy, rain, snow, hot, cold }

const weatherNames = {
  WeatherKind.clear: '맑음',
  WeatherKind.cloudy: '흐림',
  WeatherKind.rain: '비',
  WeatherKind.snow: '눈',
  WeatherKind.hot: '더위',
  WeatherKind.cold: '추위',
};

WeatherKind weatherKindOf(int code, double tMax, double tMin) {
  if ((code >= 71 && code <= 77) || code == 85 || code == 86) return WeatherKind.snow;
  if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82) || code >= 95) return WeatherKind.rain;
  if (tMax >= 30) return WeatherKind.hot;
  if (tMax <= 3) return WeatherKind.cold;
  if (code <= 1) return WeatherKind.clear;
  return WeatherKind.cloudy;
}

String _key(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class DayWeather {
  const DayWeather(this.code, this.tMax, this.tMin);
  final int code;
  final double tMax;
  final double tMin;

  WeatherKind get kind => weatherKindOf(code, tMax, tMin);
}

class Forecast {
  Forecast({required this.fetchedAt, required this.approx, required this.days, this.currentCode, this.currentTemp});

  final DateTime fetchedAt;
  final bool approx;
  final Map<String, DayWeather> days;
  final int? currentCode;
  final double? currentTemp;

  DayWeather? dayOf(DateTime d) => days[_key(d)];

  WeatherKind? kindAt(DateTime d) => dayOf(d)?.kind;

  WeatherKind? get todayKind => kindAt(DateTime.now());

  Map<String, dynamic> toJson() => {
    'fetchedAt': fetchedAt.toIso8601String(),
    'approx': approx,
    'currentCode': currentCode,
    'currentTemp': currentTemp,
    'days': {
      for (final e in days.entries) e.key: [e.value.code, e.value.tMax, e.value.tMin],
    },
  };

  static Forecast? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final at = DateTime.tryParse('${raw['fetchedAt']}');
    final days = raw['days'];
    if (at == null || days is! Map) return null;
    final out = <String, DayWeather>{};
    for (final e in days.entries) {
      final v = e.value;
      if (v is List && v.length == 3 && v.every((x) => x is num)) {
        out['${e.key}'] = DayWeather((v[0] as num).toInt(), (v[1] as num).toDouble(), (v[2] as num).toDouble());
      }
    }
    return Forecast(
      fetchedAt: at,
      approx: raw['approx'] == true,
      days: out,
      currentCode: (raw['currentCode'] as num?)?.toInt(),
      currentTemp: (raw['currentTemp'] as num?)?.toDouble(),
    );
  }

  static Forecast? fromOpenMeteo(Object? raw, {required bool approx, DateTime? now}) {
    if (raw is! Map) return null;
    final daily = raw['daily'];
    if (daily is! Map) return null;
    final times = daily['time'];
    final codes = daily['weather_code'];
    final maxes = daily['temperature_2m_max'];
    final mins = daily['temperature_2m_min'];
    if (times is! List || codes is! List || maxes is! List || mins is! List) return null;
    final out = <String, DayWeather>{};
    for (var i = 0; i < times.length && i < codes.length && i < maxes.length && i < mins.length; i++) {
      if (codes[i] is! num || maxes[i] is! num || mins[i] is! num) continue;
      out['${times[i]}'] = DayWeather(
        (codes[i] as num).toInt(),
        (maxes[i] as num).toDouble(),
        (mins[i] as num).toDouble(),
      );
    }
    if (out.isEmpty) return null;
    final current = raw['current'];
    return Forecast(
      fetchedAt: now ?? DateTime.now(),
      approx: approx,
      days: out,
      currentCode: current is Map ? (current['weather_code'] as num?)?.toInt() : null,
      currentTemp: current is Map ? (current['temperature_2m'] as num?)?.toDouble() : null,
    );
  }
}

class WeatherService {
  WeatherService(this.readCache, this.writeCache, this.onForecast);

  final Future<String?> Function() readCache;
  final Future<void> Function(String) writeCache;
  final void Function(Forecast) onForecast;
  bool _busy = false;

  static const seoul = (37.5665, 126.9780);

  Future<Forecast?> loadCache() async {
    try {
      final raw = await readCache();
      if (raw == null) return null;
      final f = Forecast.fromJson(jsonDecode(raw));
      if (f != null) onForecast(f);
      return f;
    } catch (_) {
      return null;
    }
  }

  Future<bool> hasLocation() async {
    final p = await Geolocator.checkPermission();
    return p == LocationPermission.always || p == LocationPermission.whileInUse;
  }

  Future<void> refresh({bool ask = false, bool force = false, Forecast? current}) async {
    if (_busy) return;
    if (!force && current != null && DateTime.now().difference(current.fetchedAt) < const Duration(hours: 1)) {
      return;
    }
    _busy = true;
    try {
      var perm = await Geolocator.checkPermission();
      if (ask && (perm == LocationPermission.denied)) perm = await Geolocator.requestPermission();
      var lat = seoul.$1;
      var lon = seoul.$2;
      var approx = true;
      if (perm == LocationPermission.always || perm == LocationPermission.whileInUse) {
        Position? pos;
        try {
          pos = await Geolocator.getLastKnownPosition();
        } catch (_) {}
        if (pos == null || DateTime.now().difference(pos.timestamp) > const Duration(hours: 6)) {
          try {
            pos = await Geolocator.getCurrentPosition(
              locationSettings: !kIsWeb && defaultTargetPlatform == TargetPlatform.android
                  ? AndroidSettings(
                      accuracy: LocationAccuracy.low,
                      timeLimit: const Duration(seconds: 8),
                      forceLocationManager: true,
                    )
                  : const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 8)),
            );
          } catch (_) {}
        }
        if (pos != null) {
          lat = (pos.latitude * 100).round() / 100;
          lon = (pos.longitude * 100).round() / 100;
          approx = false;
        }
      }
      final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': '$lat',
        'longitude': '$lon',
        'daily': 'weather_code,temperature_2m_max,temperature_2m_min',
        'current': 'temperature_2m,weather_code',
        'timezone': 'auto',
        'forecast_days': '16',
      });
      final client = http.Client();
      try {
        final res = await client.get(uri).timeout(const Duration(seconds: 12));
        if (res.statusCode != 200) return;
        final f = Forecast.fromOpenMeteo(jsonDecode(utf8.decode(res.bodyBytes)), approx: approx);
        if (f == null) return;
        await writeCache(jsonEncode(f.toJson()));
        onForecast(f);
      } finally {
        client.close();
      }
    } catch (_) {
    } finally {
      _busy = false;
    }
  }
}
