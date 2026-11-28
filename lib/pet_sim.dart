import 'dart:math';

import 'care.dart';

enum PetMode { walk, idle, sit, held, air }

enum PetAct { none, spin, wiggle, dance, zoomies, bounce, munch, float, roll, highJump }

const actDuration = {
  PetAct.spin: 0.7,
  PetAct.wiggle: 0.8,
  PetAct.dance: 1.8,
  PetAct.zoomies: 1.6,
  PetAct.bounce: 1.6,
  PetAct.munch: 1.2,
  PetAct.float: 2.2,
  PetAct.roll: 1.0,
  PetAct.highJump: 0.1,
};

class PetSim {
  PetSim(this.rng, {this.x = 40});

  final Random rng;
  double x;
  double y = 0;
  double vx = 0;
  double vy = 0;
  int dir = 1;
  PetMode mode = PetMode.idle;
  double timer = 1.2;
  double phase = 0;
  double tilt = 0;

  PetAct act = PetAct.none;
  double actT = 0;
  int _bounces = 0;
  double _floatBase = 0;

  static const gravity = 1600.0;
  static const hopSpeed = 360.0;

  bool get onFloor => y <= 0 && mode != PetMode.held;
  bool get acting => act != PetAct.none;

  double _speed(CareState care) {
    if (care.hungry || care.bored) return 18;
    if (care.happy) return 46;
    return 32;
  }

  void _pick(CareState care) {
    final low = care.hungry || care.bored;
    final r = rng.nextDouble();
    if (low ? r < 0.45 : r < 0.18) {
      mode = PetMode.sit;
      timer = 2.5 + rng.nextDouble() * 3;
    } else if (r < (low ? 0.7 : 0.45)) {
      mode = PetMode.idle;
      timer = 1 + rng.nextDouble() * 2;
    } else {
      mode = PetMode.walk;
      timer = 2 + rng.nextDouble() * 3;
      if (rng.nextDouble() < 0.4) dir = -dir;
      if (care.happy && rng.nextDouble() < 0.35) hop();
    }
  }

  void hop([double power = 1]) {
    if (mode == PetMode.held) return;
    vy = hopSpeed * power;
    mode = PetMode.air;
  }

  void perform(PetAct a) {
    if (mode == PetMode.held) return;
    act = a;
    actT = 0;
    switch (a) {
      case PetAct.bounce:
        _bounces = 3;
        hop(0.55);
      case PetAct.highJump:
        hop(1.45);
      case PetAct.zoomies:
        mode = PetMode.walk;
        timer = actDuration[a]! + 0.2;
      case PetAct.float:
        _floatBase = y;
        mode = PetMode.idle;
      default:
        if (mode == PetMode.walk) mode = PetMode.idle;
        timer = max(timer, actDuration[a]!);
    }
  }

  void grab() {
    act = PetAct.none;
    mode = PetMode.held;
    vx = 0;
    vy = 0;
  }

  void drag(double dx, double dy, double maxX, double maxY) {
    x = (x + dx).clamp(0, maxX).toDouble();
    y = (y - dy).clamp(0, maxY).toDouble();
    tilt = (dx * 0.03).clamp(-0.5, 0.5).toDouble();
    if (dx.abs() > 0.5) dir = dx > 0 ? 1 : -1;
  }

  void release(double flingVx) {
    vx = flingVx.clamp(-600, 600).toDouble();
    vy = 0;
    mode = PetMode.air;
  }

  void _stepAct(double dt, double maxX) {
    if (act == PetAct.none) return;
    actT += dt;
    final dur = actDuration[act]!;
    switch (act) {
      case PetAct.zoomies:
        x += dir * 170 * dt;
        if (actT > dur / 2 && actT - dt <= dur / 2) dir = -dir;
      case PetAct.roll:
        x += dir * 110 * dt;
      case PetAct.float:
        final p = (actT / dur).clamp(0.0, 1.0);
        y = _floatBase + 80 * sin(pi * p);
        x += sin(actT * 3) * 18 * dt;
        vy = 0;
      case PetAct.dance:
        if ((actT * 5).floor() != ((actT - dt) * 5).floor()) dir = -dir;
      case PetAct.bounce:
        if (_bounces > 0 && y <= 0 && mode != PetMode.air) {
          _bounces--;
          if (_bounces > 0) hop(0.55);
        }
      default:
        break;
    }
    if (actT >= dur && (act != PetAct.bounce || _bounces <= 0) && act != PetAct.highJump) {
      if (act == PetAct.float && y > 0) mode = PetMode.air;
      act = PetAct.none;
    }
    if (act == PetAct.highJump && y <= 0 && mode != PetMode.air && actT > 0.2) act = PetAct.none;
  }

  void step(double dt, double maxX, CareState care) {
    dt = dt.clamp(0, 0.05).toDouble();
    phase += dt;
    if (mode == PetMode.held) return;
    tilt *= 0.85;
    _stepAct(dt, maxX);
    if (act == PetAct.float) {
    } else if (mode == PetMode.air || y > 0) {
      vy -= gravity * dt;
      y += vy * dt;
      x += vx * dt;
      vx *= 0.98;
      if (y <= 0) {
        y = 0;
        if (vy < -500) {
          vy = -vy * 0.35;
        } else {
          vy = 0;
          vx = 0;
          mode = PetMode.idle;
          timer = act == PetAct.none ? 0.6 : timer;
        }
      }
    } else if (mode == PetMode.walk && act != PetAct.zoomies) {
      x += dir * _speed(care) * dt;
    }
    if (x <= 0) {
      x = 0;
      dir = 1;
      vx = vx.abs() * 0.5;
    } else if (x >= maxX) {
      x = maxX;
      dir = -1;
      vx = -vx.abs() * 0.5;
    }
    if (mode != PetMode.air && act == PetAct.none) {
      timer -= dt;
      if (timer <= 0) _pick(care);
    }
  }

  double get _p => act == PetAct.none ? 0 : (actT / actDuration[act]!).clamp(0.0, 1.0);

  double get rotation => switch (act) {
    PetAct.spin => 2 * pi * _easeInOut(_p),
    PetAct.roll => 2 * pi * dir * _p,
    PetAct.wiggle => sin(actT * 34) * 0.28 * (1 - _p),
    PetAct.dance => sin(actT * 10) * 0.22,
    PetAct.float => sin(actT * 4) * 0.12,
    _ => tilt,
  };

  double get bob => switch (act) {
    PetAct.dance => sin(actT * 16).abs() * 9,
    PetAct.zoomies => sin(actT * 26).abs() * 5,
    PetAct.none => mode == PetMode.walk ? sin(phase * 12).abs() * 3 : 0,
    _ => 0,
  };

  double get squash => switch (act) {
    PetAct.munch => 1 - 0.1 * sin(actT * 20).abs(),
    PetAct.bounce => y <= 2 ? 0.88 : 1.05,
    _ => switch (mode) {
      PetMode.sit => 0.86,
      PetMode.idle => 1 + sin(phase * 3) * 0.015,
      _ => 1,
    },
  };
}

double _easeInOut(double t) => t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2;
