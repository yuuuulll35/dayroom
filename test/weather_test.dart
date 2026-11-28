import 'dart:math';

import 'package:dayroom/lines.dart';
import 'package:dayroom/models.dart';
import 'package:dayroom/persona.dart';
import 'package:dayroom/weather.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('weather codes map to kinds, rain and snow win over temperature', () {
    expect(weatherKindOf(0, 20, 10), WeatherKind.clear);
    expect(weatherKindOf(3, 20, 10), WeatherKind.cloudy);
    expect(weatherKindOf(45, 20, 10), WeatherKind.cloudy);
    expect(weatherKindOf(61, 35, 25), WeatherKind.rain);
    expect(weatherKindOf(81, 10, 5), WeatherKind.rain);
    expect(weatherKindOf(95, 20, 10), WeatherKind.rain);
    expect(weatherKindOf(73, -2, -8), WeatherKind.snow);
    expect(weatherKindOf(0, 33, 24), WeatherKind.hot);
    expect(weatherKindOf(2, 1, -6), WeatherKind.cold);
  });

  test('open-meteo response parses into days and survives the cache', () {
    final raw = {
      'current': {'temperature_2m': 12.4, 'weather_code': 3},
      'daily': {
        'time': ['2026-11-29', '2026-11-30', '2026-12-01'],
        'weather_code': [3, 61, 'x'],
        'temperature_2m_max': [14.0, 11.5, 9.0],
        'temperature_2m_min': [6.0, 4.0, 1.0],
      },
    };
    final f = Forecast.fromOpenMeteo(raw, approx: false, now: DateTime(2026, 11, 29, 9))!;
    expect(f.days.length, 2);
    expect(f.kindAt(DateTime(2026, 11, 29, 20)), WeatherKind.cloudy);
    expect(f.kindAt(DateTime(2026, 11, 30)), WeatherKind.rain);
    expect(f.kindAt(DateTime(2026, 12, 5)), isNull);
    expect(f.currentTemp, 12.4);
    final back = Forecast.fromJson(f.toJson())!;
    expect(back.kindAt(DateTime(2026, 11, 30)), WeatherKind.rain);
    expect(back.approx, isFalse);
    expect(Forecast.fromOpenMeteo({'daily': 3}, approx: true), isNull);
    expect(Forecast.fromJson('broken'), isNull);
  });

  test('every persona has two lines for every weather', () {
    for (final p in personas) {
      for (final k in weatherKeys) {
        expect(personaWeather[p.type]![k], hasLength(2), reason: '${p.name} $k');
      }
    }
  });

  test('rainy days bring rain lines in the character voice', () {
    final c = Character(id: 'c', persona: 6);
    final rain = {...personaWeather[6]!['rain']!};
    var hits = 0;
    for (var i = 0; i < 300; i++) {
      final l = generateLine(
        character: c,
        settings: NotifySettings(useDday: false, useTodo: false, useCustom: false, useCare: false),
        at: DateTime(2026, 11, 30, 9),
        ddays: const [],
        todos: const [],
        rng: Random(i),
        weather: WeatherKind.rain,
      );
      if (rain.contains(l)) hits++;
    }
    expect(hits, greaterThan(120));
  });

  test('custom weather lines are used only in that weather, and can be switched off', () {
    final c = Character(
      id: 'c',
      weatherLines: {
        'snow': ['눈사람 만들러 가자'],
      },
    );
    final s = NotifySettings(useDday: false, useTodo: false, useCustom: false, useCare: false, useGreeting: false);
    final seen = <String>{};
    for (var i = 0; i < 200; i++) {
      seen.add(
        generateLine(
          character: c,
          settings: s,
          at: DateTime(2026, 12, 1, 9),
          ddays: const [],
          todos: const [],
          rng: Random(i),
          weather: WeatherKind.snow,
        ),
      );
    }
    expect(seen, contains('눈사람 만들러 가자'));
    for (var i = 0; i < 50; i++) {
      final l = generateLine(
        character: c,
        settings: s,
        at: DateTime(2026, 12, 1, 9),
        ddays: const [],
        todos: const [],
        rng: Random(i),
        weather: WeatherKind.clear,
      );
      expect(l, isNot('눈사람 만들러 가자'));
    }
    s.useWeather = false;
    for (var i = 0; i < 50; i++) {
      final l = generateLine(
        character: c,
        settings: s,
        at: DateTime(2026, 12, 1, 9),
        ddays: const [],
        todos: const [],
        rng: Random(i),
        weather: WeatherKind.snow,
      );
      expect(personaWeather[0]!['snow']!.contains(l) || l == '눈사람 만들러 가자', isFalse);
    }
  });

  test('weather lines and toggle survive save and reject junk', () {
    final c = Character(
      id: 'c',
      weatherLines: {
        'rain': ['우산!'],
      },
    );
    c.notify.useWeather = false;
    final back = Character.fromJson(c.toJson());
    expect(back.weatherLines, {
      'rain': ['우산!'],
    });
    expect(back.notify.useWeather, isFalse);
    final junk = Character.fromJson({
      'id': 'x',
      'weatherLines': {
        'rain': ['ok', 3, ' '],
        'tornado': ['no'],
        'snow': 'nope',
      },
    });
    expect(junk.weatherLines, {
      'rain': ['ok'],
    });
    expect(Character.fromJson({'id': 'x'}).notify.useWeather, isTrue);
  });

  test('time-of-day lines show up only in their slot', () {
    final c = Character(
      id: 'c',
      timeLines: {
        'evening': ['오늘 하루도 고생했어'],
      },
    );
    final s = NotifySettings(useDday: false, useTodo: false, useCare: false);
    var evening = 0;
    for (var i = 0; i < 200; i++) {
      final l = generateLine(
        character: c,
        settings: s,
        at: DateTime(2026, 12, 1, 20),
        ddays: const [],
        todos: const [],
        rng: Random(i),
      );
      if (l == '오늘 하루도 고생했어') evening++;
    }
    expect(evening, greaterThan(80));
    for (var i = 0; i < 100; i++) {
      final l = generateLine(
        character: c,
        settings: s,
        at: DateTime(2026, 12, 1, 9),
        ddays: const [],
        todos: const [],
        rng: Random(i),
      );
      expect(l, isNot('오늘 하루도 고생했어'));
    }
    s.useCustom = false;
    for (var i = 0; i < 50; i++) {
      final l = generateLine(
        character: c,
        settings: s,
        at: DateTime(2026, 12, 1, 20),
        ddays: const [],
        todos: const [],
        rng: Random(i),
      );
      expect(l, isNot('오늘 하루도 고생했어'));
    }
  });

  test('time-of-day lines survive save and reject unknown slots', () {
    final c = Character(
      id: 'c',
      timeLines: {
        'night': ['잘 자'],
      },
    );
    expect(Character.fromJson(c.toJson()).timeLines, {
      'night': ['잘 자'],
    });
    final junk = Character.fromJson({
      'id': 'x',
      'timeLines': {
        'dawn': ['no'],
        'lunch': ['밥!', 1],
      },
    });
    expect(junk.timeLines, {
      'lunch': ['밥!'],
    });
  });
}
