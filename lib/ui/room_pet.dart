import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/scheduler.dart' show Ticker;
import 'package:material_ui/material_ui.dart';

import '../care.dart';
import '../models.dart';
import '../notifier.dart';
import '../persona.dart';
import '../pet_sim.dart';
import 'common.dart';

class _Particle {
  _Particle(this.id, this.emoji, this.dx, this.delay, this.rise);
  final int id;
  final String emoji;
  final double dx;
  final int delay;
  final double rise;
}

(PetAct, List<String>) reactionFor(String? item, Random rng) {
  if (item != null && foods.contains(item)) return (PetAct.munch, [item, '💕', '✨']);
  switch (item) {
    case '🎵':
      return (PetAct.dance, ['🎵', '🎶', '🎵', '✨']);
    case '⚽':
      return (PetAct.zoomies, ['⚽', '💨', '💨']);
    case '🧶':
      return (PetAct.roll, ['🧶', '💫', '💫']);
    case '🎈':
      return (PetAct.float, ['✨']);
    case '🪁':
      return (PetAct.highJump, ['🪁', '⭐', '✨']);
    case '🫧':
      return (PetAct.wiggle, ['🫧', '🫧', '🫧', '🫧']);
  }
  const talk = [PetAct.wiggle, PetAct.spin, PetAct.bounce, PetAct.none];
  final a = talk[rng.nextInt(talk.length)];
  return (
    a,
    a == PetAct.spin
        ? ['💫']
        : a == PetAct.bounce
        ? ['♪']
        : const [],
  );
}

class RoomPet extends StatefulWidget {
  const RoomPet({super.key, required this.character, this.floor = 28, this.size = 64});

  final Character character;
  final double floor;
  final double size;

  @override
  State<RoomPet> createState() => RoomPetState();
}

class RoomPetState extends State<RoomPet> with SingleTickerProviderStateMixin {
  final _rng = Random();
  late final PetSim _sim = PetSim(_rng, x: 30 + _rng.nextDouble() * 120);
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _maxX = 200;
  double _maxY = 200;
  String? _bubble;
  Timer? _bubbleTimer;
  final _particles = <_Particle>[];
  int _pid = 0;
  double _selfTalk = 18;

  static const _bubbleStyle = TextStyle(fontSize: 13, height: 1.35, color: ink);
  static const _bubbleMax = 250.0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _bubbleTimer?.cancel();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    if (dt <= 0) return;
    _careAge += dt;
    if (_care == null || _careAge > 1) {
      _care = careAt(widget.character, DateTime.now());
      _careAge = 0;
    }
    final care = _care!;
    _sim.step(dt, _maxX, care);
    _selfTalk -= dt;
    if (_selfTalk <= 0) {
      _selfTalk = 20 + _rng.nextDouble() * 25;
      if (_bubble == null && (care.hungry || care.bored || _rng.nextDouble() < 0.35)) {
        final line = careLine(care, _rng, voice(widget.character.persona, widget.character.wing, _rng));
        if (line != null) say(line);
      }
    }
    final sig = Object.hash(
      _sim.x.round(),
      (_sim.y + _sim.bob).round(),
      (_sim.rotation * 60).round(),
      (_sim.squash * 200).round(),
      _sim.dir,
      _sim.act,
    );
    if (sig != _lastSig) {
      _lastSig = sig;
      setState(() {});
    }
  }

  CareState? _care;
  double _careAge = 0;
  int _lastSig = 0;

  void say(String line) {
    _bubbleTimer?.cancel();
    setState(() => _bubble = line);
    _bubbleTimer = Timer(Duration(milliseconds: 2400 + line.length * 60), () {
      if (mounted) setState(() => _bubble = null);
    });
  }

  void _burst(List<String> emojis) {
    for (var i = 0; i < emojis.length; i++) {
      final p = _Particle(
        _pid++,
        emojis[i],
        (i.isEven ? -1 : 1) * (48 + (i ~/ 2) * 18 + _rng.nextDouble() * 10),
        i * 110,
        26 + _rng.nextDouble() * 22,
      );
      _particles.add(p);
      Timer(Duration(milliseconds: 1300 + p.delay), () {
        if (mounted) setState(() => _particles.remove(p));
      });
    }
  }

  void react(String line, String? item) {
    say(line);
    final (act, fx) = reactionFor(item, _rng);
    if (act == PetAct.none) {
      _sim.hop(0.6);
    } else {
      _sim.perform(act);
    }
    if (item != null && foods.contains(item)) _sim.hop(0.5);
    _burst(fx);
  }

  void _onTap() {
    final store = AppScope.of(context);
    applyCare(widget.character, DateTime.now(), fun: 1);
    react(lineFor(store, widget.character, DateTime.now(), _rng), null);
  }

  Widget _body(double s) {
    final c = widget.character;
    final img = c.imagePath;
    if (img != null) {
      return Image.file(
        File(img),
        width: s,
        height: s,
        fit: BoxFit.contain,
        cacheWidth: (s * 3).round(),
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => Text(c.emoji, style: TextStyle(fontSize: s * 0.8)),
      );
    }
    return SizedBox(
      width: s,
      height: s,
      child: Center(
        child: Text(c.emoji, style: TextStyle(fontSize: s * 0.78, height: 1)),
      ),
    );
  }

  Size _measure(String text) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: _bubbleStyle),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: _bubbleMax - 24);
    return Size(tp.width.ceilToDouble() + 28, tp.height + 16);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return LayoutBuilder(
      builder: (context, box) {
        _maxX = max(0, box.maxWidth - s);
        _maxY = max(0, box.maxHeight - s - widget.floor - 40);
        final px = _sim.x.clamp(0, _maxX).toDouble();
        final lift = _sim.y + _sim.bob;
        final headX = px + s / 2;
        final headY = widget.floor + lift + s * _sim.squash;
        final shadowScale = (1 - (_sim.y / 220)).clamp(0.4, 1.0);
        final floating = _sim.act == PetAct.float;

        Widget? bubble;
        if (_bubble != null) {
          final size = _measure(_bubble!);
          final left = (headX - size.width / 2).clamp(6.0, max(6.0, box.maxWidth - size.width - 6)).toDouble();
          final tailX = (headX - left).clamp(16.0, size.width - 16).toDouble();
          bubble = Positioned(
            left: left,
            bottom: headY + (floating ? 34 : 10),
            width: size.width,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: size.width,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 10, offset: Offset(0, 2))],
                  ),
                  child: Text(_bubble!, style: _bubbleStyle),
                ),
                Padding(
                  padding: EdgeInsets.only(left: tailX - 6),
                  child: CustomPaint(size: const Size(12, 7), painter: _TailPainter()),
                ),
              ],
            ),
          );
        }

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: px + s * 0.2,
              bottom: widget.floor - 3,
              child: Transform.scale(
                scale: shadowScale,
                child: Container(
                  width: s * 0.6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ),
            if (floating)
              Positioned(
                left: headX - 14,
                bottom: headY - 4,
                child: Column(
                  children: [
                    const Text('🎈', style: TextStyle(fontSize: 26, height: 1)),
                    Container(width: 1, height: 12, color: Colors.white70),
                  ],
                ),
              ),
            Positioned(
              left: px,
              bottom: widget.floor + lift,
              child: GestureDetector(
                onTap: _onTap,
                onPanStart: (_) => _sim.grab(),
                onPanUpdate: (d) => _sim.drag(d.delta.dx, d.delta.dy, _maxX, _maxY),
                onPanEnd: (d) => _sim.release(d.velocity.pixelsPerSecond.dx * 0.4),
                child: Transform(
                  alignment: _sim.act == PetAct.spin || _sim.act == PetAct.roll
                      ? Alignment.center
                      : Alignment.bottomCenter,
                  transform: Matrix4.identity()
                    ..rotateZ(_sim.rotation)
                    ..scaleByDouble(_sim.dir < 0 ? -1.0 : 1.0, _sim.squash, 1, 1),
                  child: _body(s),
                ),
              ),
            ),
            ?bubble,
            for (final p in _particles)
              Positioned(
                key: ValueKey(p.id),
                left: headX - 12 + p.dx,
                bottom: widget.floor + lift + s * 0.35,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: -p.delay / 1100, end: 1),
                  duration: Duration(milliseconds: 1100 + p.delay),
                  builder: (context, t, child) {
                    if (t <= 0 || t >= 1) return const SizedBox.shrink();
                    final e = Curves.easeOut.transform(t);
                    return Transform.translate(
                      offset: Offset(sin(t * 6) * 4, -p.rise * e),
                      child: Transform.scale(scale: t < 0.2 ? t * 5 : (t > 0.8 ? (1 - t) * 5 : 1), child: child),
                    );
                  },
                  child: Text(p.emoji, style: const TextStyle(fontSize: 18)),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _TailPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = surface);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
