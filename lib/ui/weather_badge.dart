import 'package:material_ui/material_ui.dart';

import '../weather.dart';
import 'common.dart';

WeatherService? weatherService;

IconData weatherIcon(WeatherKind k) => switch (k) {
  WeatherKind.clear => Icons.wb_sunny_outlined,
  WeatherKind.cloudy => Icons.cloud_outlined,
  WeatherKind.rain => Icons.umbrella_outlined,
  WeatherKind.snow => Icons.ac_unit,
  WeatherKind.hot => Icons.wb_sunny_outlined,
  WeatherKind.cold => Icons.device_thermostat,
};

class WeatherBadge extends StatelessWidget {
  const WeatherBadge({super.key});

  Future<void> _tap(BuildContext context) async {
    final s = weatherService;
    if (s == null) return;
    await s.refresh(ask: true, force: true);
    if (!context.mounted) return;
    final f = AppScope.of(context).forecast;
    if (f == null) {
      showNotice(context, '날씨를 불러오지 못했어요. 인터넷 연결을 확인해 주세요.');
    } else if (f.approx) {
      showNotice(context, '위치를 알 수 없어서 서울 날씨를 보여 줘요. 위치 권한과 위치 기능을 확인해 주세요.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = AppScope.of(context).forecast;
    final today = f?.dayOf(DateTime.now());
    final kind = today?.kind;
    final temp = f?.currentTemp ?? today?.tMax;
    return Semantics(
      button: true,
      label: kind == null ? '날씨 불러오기' : '오늘 날씨 ${weatherNames[kind]}, ${temp?.round()}도',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _tap(context),
        child: Padding(
          padding: const EdgeInsets.only(left: 12, bottom: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                kind == null ? Icons.cloud_outlined : weatherIcon(kind),
                size: 20,
                color: kind == null ? muted : ink,
              ),
              if (temp != null) ...[
                const SizedBox(width: 6),
                Text(
                  '${temp.round()}°',
                  style: const TextStyle(fontSize: 16, color: ink, fontWeight: FontWeight.w300),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
