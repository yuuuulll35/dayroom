import 'dart:math';

import 'package:dayroom/care.dart';
import 'package:dayroom/pet_sim.dart';
import 'package:dayroom/ui/room_pet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const normal = CareState(60, 60);

  test('10분 동안 돌아다녀도 무대 밖으로 나가지 않고 바닥 아래로 꺼지지 않는다', () {
    final sim = PetSim(Random(1));
    for (var i = 0; i < 36000; i++) {
      sim.step(1 / 60, 300, normal);
      if (i % 700 == 0) sim.hop();
      expect(sim.x, inInclusiveRange(0, 300));
      expect(sim.y, greaterThanOrEqualTo(0));
    }
  });

  test('걷기·멈춤·앉기를 골고루 한다', () {
    final sim = PetSim(Random(2));
    final seen = <PetMode>{};
    for (var i = 0; i < 6000; i++) {
      sim.step(1 / 60, 300, normal);
      seen.add(sim.mode);
    }
    expect(seen, containsAll([PetMode.walk, PetMode.idle, PetMode.sit]));
  });

  test('배고프면 더 자주 앉아 있다', () {
    double sitRatio(CareState c) {
      final sim = PetSim(Random(3));
      var sit = 0;
      for (var i = 0; i < 30000; i++) {
        sim.step(1 / 60, 300, c);
        if (sim.mode == PetMode.sit) sit++;
      }
      return sit / 30000;
    }

    expect(sitRatio(const CareState(10, 10)), greaterThan(sitRatio(const CareState(95, 95))));
  });

  test('집어 들었다 놓으면 떨어져서 바닥에 선다', () {
    final sim = PetSim(Random(4));
    sim.grab();
    sim.drag(50, -200, 300, 300);
    expect(sim.y, greaterThan(150));
    sim.release(800);
    for (var i = 0; i < 240; i++) {
      sim.step(1 / 60, 300, normal);
    }
    expect(sim.y, 0);
    expect(sim.mode, isNot(PetMode.air));
    expect(sim.x, inInclusiveRange(0, 300));
  });

  test('모든 반응 동작이 끝나고 무대 안에 남는다', () {
    for (final a in PetAct.values.where((a) => a != PetAct.none)) {
      for (final startX in [0.0, 150.0, 300.0]) {
        final sim = PetSim(Random(9), x: startX);
        sim.perform(a);
        var frames = 0;
        while (sim.acting && frames < 600) {
          sim.step(1 / 60, 300, normal);
          expect(sim.x, inInclusiveRange(0, 300), reason: '$a');
          expect(sim.y, greaterThanOrEqualTo(0), reason: '$a');
          frames++;
        }
        expect(sim.acting, isFalse, reason: '$a 가 끝나지 않음');
        for (var i = 0; i < 180; i++) {
          sim.step(1 / 60, 300, normal);
        }
        expect(sim.y, 0, reason: '$a 후 바닥에 서야 함');
      }
    }
  });

  test('장난감마다 서로 다른 반응, 음식은 냠냠', () {
    final acts = {for (final t in toys) t: reactionFor(t, Random(1)).$1};
    expect(acts.values.toSet().length, toys.length);
    expect(acts.values.contains(PetAct.none), isFalse);
    for (final f in foods) {
      expect(reactionFor(f, Random(1)).$1, PetAct.munch);
    }
  });

  test('반응 도중에 집어 들면 동작이 멈춘다', () {
    final sim = PetSim(Random(1))..perform(PetAct.dance);
    sim.step(0.1, 300, normal);
    sim.grab();
    expect(sim.acting, isFalse);
  });

  test('큰 프레임 지연(앱 복귀)에도 튀어 나가지 않는다', () {
    final sim = PetSim(Random(5))..hop();
    sim.step(5, 300, normal);
    expect(sim.x, inInclusiveRange(0, 300));
    expect(sim.y, greaterThanOrEqualTo(0));
  });
}
