import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:simcenter_app/features/lap_detail/domain/ghost_replay.dart';
import 'package:simcenter_app/features/lap_detail/domain/lap_detail_models.dart';
import 'package:simcenter_app/features/lap_detail/presentation/ghost_replay_3d_painter.dart';
import 'package:simcenter_app/features/lap_detail/presentation/replay_circuit.dart';
import 'package:simcenter_app/features/lap_detail/presentation/replay_three_scene.dart';
import 'package:simcenter_app/features/tracks/domain/track_sample_geometry.dart';
import 'package:simcenter_app/features/tracks/domain/track_width_profile.dart';

/// 원 서킷(반지름 100m) 표본 형상. [pit]이면 반지름 [pitRadius]m에 피트 레인(점 [pitPoints]개, 칸마다 하나)을 붙인다.
/// [columns]는 칸마다 같은 값으로 채울 열(가장자리·연석 바깥·도달 폭).
Map<String, dynamic> _geometryJson({
  bool pit = true,
  double pitRadius = 115,
  int pitPoints = 10,
  Map<String, double> columns = const {},
}) {
  const n = 126;
  double angle(int i) => i * 5 / 100;
  return {
    'resolutionM': 5,
    'sessionCount': 1,
    'x': [for (var i = 0; i < n; i++) 100 * math.cos(angle(i))],
    'z': [for (var i = 0; i < n; i++) 100 * math.sin(angle(i))],
    'y': [for (var i = 0; i < n; i++) 2.0],
    'bandLeftM': [for (var i = 0; i < n; i++) 2.0],
    'bandRightM': [for (var i = 0; i < n; i++) 2.0],
    'kerbLeft': [for (var i = 0; i < n; i++) false],
    'kerbRight': [for (var i = 0; i < n; i++) false],
    for (final MapEntry(:key, :value) in columns.entries) key: [for (var i = 0; i < n; i++) value],
    if (pit) ...{
      'pitX': [for (var i = 0; i < pitPoints; i++) pitRadius * math.cos(angle(i))],
      'pitZ': [for (var i = 0; i < pitPoints; i++) pitRadius * math.sin(angle(i))],
      'pitY': [for (var i = 0; i < pitPoints; i++) 1.5],
    },
  };
}

/// [radius]m 원을 [resolutionM]m 간격으로 한 바퀴 도는 내 랩.
LapTrace _circleLap({double radius = 100, int resolutionM = 5}) {
  final count = (2 * math.pi * radius / resolutionM).ceil();
  return LapTrace(
    lapId: 'lap',
    resolutionM: resolutionM,
    timeMs: [for (var i = 0; i < count; i++) i * 100],
    speedKph: [for (var i = 0; i < count; i++) 180],
    throttle: [for (var i = 0; i < count; i++) 100],
    brake: [for (var i = 0; i < count; i++) 0],
    steer: [for (var i = 0; i < count; i++) 0],
    gear: [for (var i = 0; i < count; i++) 6],
    rpm: [for (var i = 0; i < count; i++) 11000],
    worldPosX: [for (var i = 0; i < count; i++) radius * math.cos(i * resolutionM / radius)],
    worldPosZ: [for (var i = 0; i < count; i++) radius * math.sin(i * resolutionM / radius)],
  );
}

void main() {
  test('피트 레인 선을 읽어 서킷에 피트 레인(점·높이·법선)을 싣고, 도로 밖에서 시작·끝나면 도로 끝에서 갈라지는 입구·출구 길을 잇는다', () {
    final geometry = TrackSampleGeometry.fromJsonOrNull(_geometryJson())!;
    final circuit = ReplayCircuit.build(LapReplay(_circleLap()), samples: geometry);
    final first = circuit.pitLane.indexOf(geometry.pitLine.first);

    expect(geometry.pitLine, hasLength(10));
    // 표본 피트 레인(반지름 115m)은 도로(바깥 끝 106.5m) 밖이라, 피트 상태가 켜지기 전 입구 길과 꺼진 뒤 출구 길이 없다.
    expect(circuit.pitLane, containsAllInOrder(geometry.pitLine));
    expect(first, greaterThan(0));
    expect(circuit.pitLane.length, greaterThan(first + geometry.pitLine.length));
    expect(circuit.pitLane.first.distance, closeTo(106.5, 0.01));
    expect(circuit.pitLane.last.distance, closeTo(106.5, 0.01));
    expect(circuit.pitElevations[first], 1.5);
    expect(circuit.pitElevations.first, 2); // 이은 길은 가까운 도로 높이
    expect(circuit.pitNormals.first.distance, closeTo(1, 1e-9));
    expect(circuit.pitAsphalt.getBounds().isEmpty, isFalse);
  });

  test('안쪽 연석 기록이 없는 급한 코너는 안쪽 도로 끝을 아스팔트 바퀴 끝에 붙여, 레이싱 라인이 꼭짓점에서 안쪽 끝을 지난다', () {
    // 원(반지름 100m)을 반시계로 돈다(왼쪽 = 안쪽). 연석 기록이 없고 차들의 아스팔트 바퀴는 라인 왼쪽 1.5m까지만 갔다
    // (Hungaroring T12·T13). 연석 단서가 없으면 도로 가운데가 라인에 머물러 안쪽 끝이 반폭 6.5m에 선다.
    final geometry = TrackSampleGeometry.fromJsonOrNull(_geometryJson(
      pit: false,
      columns: {'edgeLeftM': 1.5, 'edgeRightM': 3, 'kerbOuterLeftM': 0, 'kerbOuterRightM': 0},
    ))!;
    final circuit = ReplayCircuit.build(LapReplay(_circleLap()), samples: geometry);
    Offset at(double radius) => Offset(radius * math.cos(1.0), radius * math.sin(1.0));

    expect(circuit.asphalt.contains(at(98.7)), isTrue);
    expect(circuit.asphalt.contains(at(98.2)), isFalse);
    expect(circuit.kerbRed.contains(at(97.8)) || circuit.kerbWhite.contains(at(97.8)), isTrue);
    // 도로 폭(13m)은 바깥으로 채운다.
    expect(circuit.asphalt.contains(at(110.8)), isTrue);
  });

  test('피트 레인이 없으면 비어 있다', () {
    final geometry = TrackSampleGeometry.fromJsonOrNull(_geometryJson(pit: false))!;
    final circuit = ReplayCircuit.build(LapReplay(_circleLap()), samples: geometry);

    expect(geometry.pitX, isNull);
    expect(circuit.pitLane, isEmpty);
  });

  test('표본 형상이 있으면 지도 실측보다 표본 형상으로 도로를 그린다(지도가 옛 레이아웃일 수 있다)', () {
    final geometry = TrackSampleGeometry.fromJsonOrNull(_geometryJson(pit: false))!;
    // 지도 실측: 같은 원, 좌우 9m(표본 형상 도로 반폭 5m보다 넓다).
    final real = TrackWidthProfile(
      center: geometry.line,
      leftM: List.filled(geometry.length, 9),
      rightM: List.filled(geometry.length, 9),
    );
    final circuit = ReplayCircuit.build(LapReplay(_circleLap()), real: real, samples: geometry, baseWidthM: 10);
    Offset at(double radius) => Offset(radius * math.cos(1.0), radius * math.sin(1.0));

    expect(circuit.asphalt.contains(at(104)), isTrue);
    expect(circuit.asphalt.contains(at(107)), isFalse);
  });

  test('바퀴 가장자리 열이 있으면 아스팔트는 바퀴가 닿은 끝까지, 연석을 밟은 차는 연석 위에 오도록 넓힌다', () {
    final geometry = TrackSampleGeometry.fromJsonOrNull(_geometryJson(
      pit: false,
      columns: {'edgeLeftM': 7, 'edgeRightM': 3, 'kerbOuterLeftM': 0, 'kerbOuterRightM': 8},
    ))!;
    final circuit = ReplayCircuit.build(LapReplay(_circleLap()), samples: geometry, baseWidthM: 10);
    Offset at(double radius) => Offset(radius * math.cos(1.0), radius * math.sin(1.0));

    expect(geometry.edgeLeftM, isNotNull);
    // 왼쪽(안쪽): 바퀴가 아스팔트를 밟은 끝 7m(기본 반폭 5m보다 넓다).
    expect(circuit.asphalt.contains(at(93.5)), isTrue);
    expect(circuit.asphalt.contains(at(92.5)), isFalse);
    // 오른쪽: 연석 바깥 끝 8m − 연석 폭 1.5m(바퀴 가장자리 3m보다 넓다).
    expect(circuit.asphalt.contains(at(106)), isTrue);
    expect(circuit.asphalt.contains(at(107.5)), isFalse);
  });

  test('연석이 있는 칸은 아스팔트가 연석 안쪽 끝까지, 연석은 그 바깥에 그린다(그 너머 포장 런오프는 도로가 아니다)', () {
    final json = _geometryJson(
      pit: false,
      // 안쪽(왼쪽)은 아스팔트 바퀴 끝 3.5m — 안쪽 끝에 붙여도 연석 안쪽 끝(6.5m)까지 도로 폭 10m가 찬다.
      columns: {'edgeLeftM': 3.5, 'edgeRightM': 20, 'kerbOuterLeftM': 0, 'kerbOuterRightM': 8},
    );
    json['kerbRight'] = [for (var i = 0; i < (json['x'] as List).length; i++) true];
    final circuit = ReplayCircuit.build(
      LapReplay(_circleLap()),
      samples: TrackSampleGeometry.fromJsonOrNull(json)!,
      baseWidthM: 10,
    );
    Offset at(double radius) => Offset(radius * math.cos(1.0), radius * math.sin(1.0));

    // 오른쪽(바깥): 포장 런오프로 20m까지 나간 차가 있어도 아스팔트는 연석 안쪽 끝(8m − 1.5m)까지, 연석은 그 바깥 1.5m.
    expect(circuit.asphalt.contains(at(106)), isTrue);
    expect(circuit.asphalt.contains(at(107)), isFalse);
    expect(circuit.kerbRed.contains(at(107.2)) || circuit.kerbWhite.contains(at(107.2)), isTrue);
    expect(circuit.asphalt.contains(at(115)), isFalse);
  });

  group('포장 런오프', () {
    Offset at(double radius, [double angle = 1.0]) => Offset(radius * math.cos(angle), radius * math.sin(angle));
    ReplayCircuit build(Map<String, dynamic> json) =>
        ReplayCircuit.build(LapReplay(_circleLap()), samples: TrackSampleGeometry.fromJsonOrNull(json)!, baseWidthM: 10);

    test('도로 끝(연석) 너머 차들이 포장 노면으로 달린 자리까지 런오프로 칠하고, 3D 메시에도 아스팔트로 깐다', () {
      final json = _geometryJson(
        pit: false,
        columns: {
          'edgeLeftM': 3.5,
          'edgeRightM': 20,
          'kerbOuterLeftM': 0,
          'kerbOuterRightM': 8,
          'reachLeftM': 4.5,
          'reachRightM': 21,
        },
      );
      json['kerbRight'] = [for (var i = 0; i < (json['x'] as List).length; i++) true];
      final circuit = build(json);

      // 오른쪽(바깥): 도로는 연석 안쪽 끝(6.5m)까지지만, 네 바퀴가 아스팔트에 있던 차가 20m까지 나갔다 — 그 자리까지 런오프.
      expect(circuit.asphalt.contains(at(115)), isFalse);
      expect(circuit.runoff.contains(at(115)), isTrue);
      expect(circuit.runoff.contains(at(119)), isTrue);
      expect(circuit.runoff.contains(at(122)), isFalse);
      // 왼쪽(안쪽): 포장 노면 끝이 도로 끝과 같아 런오프가 없다.
      expect(circuit.runoffLeftM[20], closeTo(circuit.leftWidths[20], 1e-6));
      expect(circuit.runoff.contains(at(92)), isFalse);

      final asphalt = buildReplayTrackMesh(ReplayTrack3d.build(circuit)).layer(ReplaySurface.asphalt)!.positions;
      var farthest = 0.0;
      for (var k = 0; k < asphalt.length; k += 3) {
        farthest = math.max(farthest, Offset(asphalt[k], asphalt[k + 2]).distance);
      }
      expect(farthest, closeTo(120, 0.5));
    });

    test('서버가 가장 먼 포장 자리(빼는 표본 없이)를 주면 그 자리까지 칠한다 — 가장 먼 1%로 달린 차도 잔디 위에 그리지 않는다', () {
      const columns = {'edgeLeftM': 7.0, 'edgeRightM': 3.0, 'kerbOuterLeftM': 0.0, 'kerbOuterRightM': 0.0};
      final usual = build(_geometryJson(pit: false, columns: columns));
      final far = build(_geometryJson(pit: false, columns: {...columns, 'pavedOuterLeftM': 12, 'pavedOuterRightM': 3}));

      expect(usual.runoff.contains(at(89)), isFalse);
      expect(far.runoff.contains(at(89)), isTrue);
      expect(far.runoff.contains(at(87)), isFalse);
      // 도로 가운데가 레이싱 라인에서 안쪽으로 2m 옮겨져(아스팔트 끝 7m · 3m), 가운데에서 잰 포장 노면 끝은 10m.
      expect(far.runoffLeftM.every((w) => (w - 10).abs() < 0.1), isTrue);
    });

    test('가장 먼 자리가 피트 레인에 닿으면: 평소 자리도 닿고 피트 레인이 붙어 있으면 피트 레인까지 잇고, 아니면 평소 자리까지만', () {
      // 오른쪽(바깥) 연석 바깥 끝 8m → 도로 끝 106.5m. 네 바퀴가 아스팔트에 있던 차는 평소 13m(반지름 113m)까지 나간다.
      Map<String, dynamic> json({required double pitRadius, required double farthest}) {
        final json = _geometryJson(
          pitRadius: pitRadius,
          columns: {
            'edgeLeftM': 3.5,
            'edgeRightM': 13,
            'kerbOuterLeftM': 0,
            'kerbOuterRightM': 8,
            'pavedOuterLeftM': 3.5,
            'pavedOuterRightM': farthest,
          },
        );
        json['kerbRight'] = [for (var i = 0; i < (json['x'] as List).length; i++) true];
        return json;
      }

      // 피트 레인 가운데가 115m(가까운 끝 111.5m, 도로 끝과 5m): 평소 자리도 피트 레인에 닿는다 — 한 포장 구역이라 피트 레인까지 잇는다.
      final near = build(json(pitRadius: 115, farthest: 14));
      expect(near.runoff.contains(at(110, 0.2)), isTrue);
      expect(near.runoff.contains(at(112.5, 0.2)), isFalse);
      // 피트 레인에서 먼 곳은 가장 먼 자리(114m) 그대로.
      expect(near.runoff.contains(at(113.5, 3.6)), isTrue);

      // 피트 레인 가운데가 130m(가까운 끝 126.5m): 25m까지 나간 차만 피트 레인을 지났다 — 그 차는 버리고 평소 자리(113m)까지만.
      final apart = build(json(pitRadius: 130, farthest: 25));
      expect(apart.runoff.contains(at(112, 0.2)), isTrue);
      expect(apart.runoff.contains(at(115, 0.2)), isFalse);
      expect(apart.runoff.contains(at(120, 3.6)), isTrue);
    });

    test('시가지 서킷은 피트 월이 설 자리를 남기고 포장한다 — 가장 먼 자리가 그 자리에 닿으면 평소 자리까지만 칠한다', () {
      // 폭 10m 도로(급한 코너라 안쪽 끝이 바퀴 끝 3.5m에 붙어 바깥 끝은 106.5m), 피트 레인 가운데 118m(가까운 끝 114.5m):
      // 벽이 설 자리(1.5m)를 빼면 113m까지 포장할 수 있다.
      ReplayCircuit street(double farthest) => ReplayCircuit.build(
            LapReplay(_circleLap()),
            samples: TrackSampleGeometry.fromJsonOrNull(_geometryJson(
              pitRadius: 118,
              pitPoints: 80,
              columns: {
                'edgeLeftM': 3.5,
                'edgeRightM': 3.5,
                'kerbOuterLeftM': 0,
                'kerbOuterRightM': 0,
                'pavedOuterLeftM': 3.5,
                'pavedOuterRightM': farthest,
                'reachLeftM': 4.5,
                'reachRightM': farthest + 1,
              },
            ))!,
            baseWidthM: 10,
            street: true,
          );

      // 가장 먼 차가 10m(반지름 110m)까지: 벽 자리 안쪽이라 그 자리까지 포장하고, 벽은 그 바깥·피트 레인 안쪽에 선다.
      final wide = street(10);
      final wideTrack = ReplayTrack3d.build(wide);
      // 가장 먼 차가 14m(반지름 114m, 벽이 설 자리)까지: 피트 레인을 지난 차로 보고 버린다 — 런오프 없이 도로(연석) 바로 옆에 벽이 선다.
      final tight = street(14);
      final tightTrack = ReplayTrack3d.build(tight);
      for (var i = 25; i <= 55; i++) {
        final wideWall = 100 + wide.rightWidths[i] + wideTrack.wallRightM[i];
        expect(wide.runoffRightM[i], closeTo(10, 0.05));
        expect(wideTrack.hasWallRight[i], isTrue);
        expect(wideWall, greaterThanOrEqualTo(110));
        expect(wideWall, lessThan(118 - kCircuitPitLaneWidthM / 2));

        expect(tight.runoffRightM[i], closeTo(tight.rightWidths[i], 1e-6));
        expect(tightTrack.hasWallRight[i], isTrue);
        expect(100 + tight.rightWidths[i] + tightTrack.wallRightM[i], lessThan(110));
      }
    });
  });

  test('양쪽 연석이 다 밟힌 코너는 안쪽 연석에 도로 가장자리를 맞춰, 레이싱 라인이 꼭짓점에서 연석을 타고 지난다', () {
    // 원을 반시계로 돈다(왼쪽 = 안쪽). 모든 칸에서 양쪽 연석이 밟혔고, 연석 바깥 끝은 라인에서 2.5m(안쪽 끝 1m).
    final json = _geometryJson(
      pit: false,
      columns: {'edgeLeftM': 1, 'edgeRightM': 1, 'kerbOuterLeftM': 2.5, 'kerbOuterRightM': 2.5},
    );
    final n = (json['x'] as List).length;
    json['kerbLeft'] = [for (var i = 0; i < n; i++) true];
    json['kerbRight'] = [for (var i = 0; i < n; i++) true];
    final circuit = ReplayCircuit.build(LapReplay(_circleLap()), samples: TrackSampleGeometry.fromJsonOrNull(json)!);
    Offset at(double radius) => Offset(radius * math.cos(1.0), radius * math.sin(1.0));

    // 안쪽 가장자리 = 라인에서 1m(두 쪽을 평균하면 라인이 도로 가운데로 돌아와 안쪽 가장자리가 6.5m에 선다).
    expect(circuit.asphalt.contains(at(99.5)), isTrue);
    expect(circuit.asphalt.contains(at(98.5)), isFalse);
    expect(circuit.kerbRed.contains(at(98.3)) || circuit.kerbWhite.contains(at(98.3)), isTrue);
  });

  test('에이펙스 안쪽 연석 앞뒤로 바깥 연석이 밟혀도 안쪽 가장자리는 연석 안쪽 끝에 붙고, 도로 폭은 바깥으로 채운다', () {
    // 원을 반시계로 돈다(왼쪽 = 안쪽). 40~44칸은 안쪽 연석(에이펙스), 그 앞뒤 34~37·47~50칸은 바깥 연석(진입·탈출).
    // 연석 바깥 끝은 모두 라인에서 2.5m(안쪽 끝 1m). 고른 가운데 이동은 두 단서가 섞여 꼭짓점에서 0 가까이 무뎌진다.
    final json = _geometryJson(
      pit: false,
      columns: {'edgeLeftM': 1, 'edgeRightM': 1, 'kerbOuterLeftM': 2.5, 'kerbOuterRightM': 2.5},
    );
    final n = (json['x'] as List).length;
    json['kerbLeft'] = [for (var i = 0; i < n; i++) i >= 40 && i <= 44];
    json['kerbRight'] = [for (var i = 0; i < n; i++) (i >= 34 && i <= 37) || (i >= 47 && i <= 50)];
    final circuit = ReplayCircuit.build(LapReplay(_circleLap()), samples: TrackSampleGeometry.fromJsonOrNull(json)!);
    Offset at(double radius) => Offset(radius * math.cos(42 * 0.05), radius * math.sin(42 * 0.05));

    // 꼭짓점(42칸): 안쪽 가장자리 = 라인에서 1m, 그 안쪽은 연석(고른 가운데 이동만 쓰면 반폭 6.5m에 가까이 선다).
    // 바깥은 도로 폭(13m)이 되도록 넓어진다 — 앞뒤 바깥 연석이 있어도 도로가 좁아지지 않는다.
    expect(circuit.asphalt.contains(at(99.3)), isTrue);
    expect(circuit.asphalt.contains(at(98.7)), isFalse);
    expect(circuit.kerbRed.contains(at(98.3)) || circuit.kerbWhite.contains(at(98.3)), isTrue);
    expect(circuit.asphalt.contains(at(111.5)), isTrue);
  });

  test('에이펙스 연석 칸에서는 내 랩이 연석 바로 옆을 지나도 차 반폭만큼 도로를 넓혀 연석을 밀어내지 않는다', () {
    // 원을 반시계로 돈다(왼쪽 = 안쪽). 모든 칸에서 안쪽 연석이 밟혔고 연석 안쪽 끝은 라인에서 0.5m(바깥 끝 2m).
    // 내 랩은 라인 위를 달리고 연석 접촉 기록이 없다 — 차 반폭(1m)이 아스팔트 안에 들게 넓히면 연석이 1m 넘게 밀려난다.
    final json = _geometryJson(
      pit: false,
      columns: {'edgeLeftM': 0.5, 'edgeRightM': 1, 'kerbOuterLeftM': 2, 'kerbOuterRightM': 0},
    );
    final n = (json['x'] as List).length;
    json['kerbLeft'] = [for (var i = 0; i < n; i++) true];
    final circuit = ReplayCircuit.build(LapReplay(_circleLap()), samples: TrackSampleGeometry.fromJsonOrNull(json)!);
    Offset at(double radius) => Offset(radius * math.cos(1.0), radius * math.sin(1.0));

    expect(circuit.asphalt.contains(at(99.7)), isTrue);
    expect(circuit.asphalt.contains(at(99.2)), isFalse);
    expect(circuit.kerbRed.contains(at(99.0)) || circuit.kerbWhite.contains(at(99.0)), isTrue);
  });

  test('한두 칸만 튄 가장자리(피트 입구로 갈라지는 차 등)는 앞뒤 가운데값으로 눌러 도로가 부풀지 않는다', () {
    final json = _geometryJson(
      pit: false,
      columns: {'edgeLeftM': 3, 'edgeRightM': 3, 'kerbOuterLeftM': 0, 'kerbOuterRightM': 0},
    );
    (json['edgeLeftM'] as List)[60] = 20.0;
    final circuit = ReplayCircuit.build(
      LapReplay(_circleLap()),
      samples: TrackSampleGeometry.fromJsonOrNull(json)!,
      baseWidthM: 10,
    );
    Offset polar(double radius, double angle) => Offset(radius * math.cos(angle), radius * math.sin(angle));

    expect(circuit.asphalt.contains(polar(97.5, 3.0)), isTrue); // 안쪽 아스팔트 바퀴 끝 3m 안
    expect(circuit.asphalt.contains(polar(88, 3.0)), isFalse); // 칸 60(300m)에서 20m로 튄 값은 누른다
  });

  test('표본 형상은 주행선에 다시 맞추지 않고 그 칸 그대로 쓰고, 주행선은 폭을 넓혀 담는다', () {
    final geometry = TrackSampleGeometry.fromJsonOrNull(_geometryJson(pit: false))!;
    // 내 랩: 6m 바깥을 10m 간격으로 돈다(예전에는 표본 형상을 이 선에 맞춰 키우고 내 랩 점으로 옮겨 담았다).
    final circuit = ReplayCircuit.build(LapReplay(_circleLap(radius: 106, resolutionM: 10)), samples: geometry, baseWidthM: 10);
    Offset at(double radius) => Offset(radius * math.cos(1.0), radius * math.sin(1.0));

    expect(circuit.isMeasured, isTrue);
    expect(circuit.center, hasLength(geometry.length));
    for (final p in circuit.center) {
      expect(p.distance, closeTo(100, 0.01));
    }
    expect(circuit.asphalt.contains(at(106.8)), isTrue); // 내 랩 차(가운데 106m + 반폭 1m)도 아스팔트 위
  });

  test('표본 연석은 짧은 틈을 이어 그리고, 안쪽 연석 기록이 없는 급한 코너는 곡률로 안쪽 연석을 그린다', () {
    final json = _geometryJson(pit: false);
    final n = (json['x'] as List).length;
    // 오른쪽(바깥) 연석: 20~29칸과 31~40칸(가운데 한 칸만 비었다). 안쪽(왼쪽) 기록은 없다.
    json['kerbRight'] = [for (var i = 0; i < n; i++) (i >= 20 && i <= 29) || (i >= 31 && i <= 40)];
    // 내 랩: 연석 접촉 기록은 있지만 밟은 곳이 없다(기록이 아예 없어 곡률로 양쪽에 그리는 경우와 다르다).
    final lap = _circleLap();
    final trace = LapTrace(
      lapId: lap.lapId,
      resolutionM: lap.resolutionM,
      timeMs: lap.timeMs,
      speedKph: lap.speedKph,
      throttle: lap.throttle,
      brake: lap.brake,
      steer: lap.steer,
      gear: lap.gear,
      rpm: lap.rpm,
      worldPosX: lap.worldPosX,
      worldPosZ: lap.worldPosZ,
      kerbContact: [for (var i = 0; i < lap.length; i++) false],
    );
    final circuit = ReplayCircuit.build(LapReplay(trace), samples: TrackSampleGeometry.fromJsonOrNull(json)!, baseWidthM: 10);

    expect(circuit.kerbRight[30], isTrue); // 한 칸 틈은 잇는다
    expect(circuit.kerbRight[80], isFalse);
    // 원(반지름 100m, 왼쪽으로 굽는다)은 안쪽 연석 기록이 없어 곡률로 안쪽(왼쪽)에 그린다.
    expect(circuit.kerbLeft.every((kerb) => kerb), isTrue);
  });

  test('방호벽은 차 몸체가 닿은 가장 먼 자리보다 바깥에 선다', () {
    final geometry = TrackSampleGeometry.fromJsonOrNull(_geometryJson(
      pit: false,
      columns: {'reachLeftM': 2, 'reachRightM': 30},
    ))!;
    final circuit = ReplayCircuit.build(LapReplay(_circleLap()), samples: geometry, baseWidthM: 10);
    final track = ReplayTrack3d.build(circuit);
    // 도달 폭 열이 없는(예전 서버) 같은 서킷: 연석·런오프로만 정한 벽.
    final plain = ReplayTrack3d.build(ReplayCircuit.build(
      LapReplay(_circleLap()),
      samples: TrackSampleGeometry.fromJsonOrNull(_geometryJson(pit: false))!,
      baseWidthM: 10,
    ));

    for (var i = 0; i < circuit.center.length; i++) {
      // 오른쪽: 30m 밖까지 나간 차가 있어 연석·런오프로 정한 자리보다 멀리.
      expect(circuit.rightWidths[i] + track.wallRightM[i], greaterThanOrEqualTo(30.3 - 1e-9));
      expect(track.wallRightM[i], greaterThan(plain.wallRightM[i]));
      // 왼쪽: 닿은 차가 도로 안이라 그대로.
      expect(track.wallLeftM[i], closeTo(plain.wallLeftM[i], 1e-9));
    }
    expect(track.hasWallRight.every((standing) => standing), isTrue);
  });

  test('피트 레인이 나란한 쪽 방호벽은 피트 레인을 가로지르지 않고 도로와 피트 레인 사이에 선다', () {
    // 도로(반지름 100m, 폭 10m) 바깥 10m에 피트 레인(폭 7m): 도로 가장자리 105m, 피트 레인 안쪽 끝 106.5m —
    // 런오프(3m)대로 세우면 108m라 피트 레인 한가운데를 지난다.
    final geometry = TrackSampleGeometry.fromJsonOrNull(_geometryJson(pitRadius: 110))!;
    final circuit = ReplayCircuit.build(LapReplay(_circleLap()), samples: geometry, baseWidthM: 10);
    final track = ReplayTrack3d.build(circuit);
    final plain = ReplayTrack3d.build(ReplayCircuit.build(
      LapReplay(_circleLap()),
      samples: TrackSampleGeometry.fromJsonOrNull(_geometryJson(pit: false))!,
      baseWidthM: 10,
    ));

    for (var i = 2; i <= 7; i++) {
      final wallRadius = 100 + circuit.rightWidths[i] + track.wallRightM[i];
      expect(track.hasWallRight[i], isTrue);
      expect(wallRadius, lessThan(106.5));
      expect(wallRadius, greaterThan(100 + circuit.rightWidths[i]));
    }
    // 피트 레인과 먼 곳(반대편)은 피트 레인이 없는 서킷과 같다.
    final far = circuit.center.length ~/ 2;
    expect(track.wallRightM[far], closeTo(plain.wallRightM[far], 1e-9));
    expect(track.wallLeftM[far], closeTo(plain.wallLeftM[far], 1e-9));
  });

  test('차가 닿은 자리가 피트 레인 너머여도 방호벽은 피트 레인 안쪽에 서고, 런오프 끝 벽과 잇지 않고 끊긴다', () {
    // 도로(반지름 100m, 폭 10m) 바깥 40m에 피트 레인, 피트 레인 차까지 45m 밖에 닿았다 — 차가 닿은 자리대로 세우면 벽이 피트 레인 너머에 선다.
    final geometry = TrackSampleGeometry.fromJsonOrNull(_geometryJson(pitRadius: 140, columns: {'reachLeftM': 2, 'reachRightM': 45}))!;
    final circuit = ReplayCircuit.build(LapReplay(_circleLap()), samples: geometry, baseWidthM: 10);
    final track = ReplayTrack3d.build(circuit);
    final n = circuit.center.length;

    for (var i = 2; i <= 7; i++) {
      final wallRadius = 100 + circuit.rightWidths[i] + track.wallRightM[i];
      expect(track.hasWallRight[i], isTrue);
      expect(wallRadius, lessThan(140 - kCircuitPitLaneWidthM / 2));
    }
    // 피트 레인 앞뒤(도로에서 갈라지는 입구·출구 길 끝)에서 피트 월과 런오프 끝 벽(약 40m)을 비스듬히 잇지 않는다.
    expect([for (var i = n ~/ 2; i < n; i++) track.hasWallRight[i]], contains(false));
    expect([for (var i = 10; i < n ~/ 2; i++) track.hasWallRight[i]], contains(false));
    // 피트 레인과 먼 곳은 차가 닿은 자리 바깥에 그대로 선다.
    expect(circuit.rightWidths[n ~/ 2] + track.wallRightM[n ~/ 2], greaterThanOrEqualTo(45.3 - 1e-9));
  });

  test('띄울 거리를 주면 피트 레인이 나란히 붙은 칸의 도로 끝은 피트 레인 앞에서 멈추고, 잘린 폭은 반대쪽으로 넘어간다', () {
    // 폭 13m 도로(바깥 끝 106.5m)가 반지름 110m 피트 레인(폭 7m, 안쪽 끝 106.5m)에 닿아 있다.
    // 피트 레인 선에서 6m(반폭 3.5m + 틈 2.5m)를 띄우면 도로 끝은 104m다(피트 레인 점 사이 현은 원보다 조금 안쪽을 지나 그만큼 더 물러난다).
    final geometry = TrackSampleGeometry.fromJsonOrNull(_geometryJson(pitRadius: 110, pitPoints: 80))!;
    final plain = trackProfileFromSamples(geometry, widthM: 13, kerbWidthM: kCircuitKerbWidthM);
    final capped = trackProfileFromSamples(geometry, widthM: 13, kerbWidthM: kCircuitKerbWidthM, pitClearanceM: 6);
    double rightEnd(TrackWidthProfile profile, int k) => profile.center[k].distance + profile.rightM[k];

    // 피트 레인 가운데 구간(양 끝 합류 구간 [kPitMergeLengthM]을 뺀 곳).
    for (var k = 25; k <= 55; k++) {
      expect(rightEnd(plain, k), closeTo(106.5, 0.01));
      expect(rightEnd(capped, k), closeTo(104, 0.1));
      expect(capped.leftM[k] + capped.rightM[k], closeTo(13, 0.01));
    }
    // 피트 레인이 도로에서 갈라지는 첫 칸과 피트 레인이 없는 반대편은 그대로다.
    expect(rightEnd(capped, 0), closeTo(106.5, 0.01));
    expect(rightEnd(capped, 105), closeTo(106.5, 0.01));
  });

  test('피트 레인에 막혀 잘린 폭은 반대쪽 에이펙스 연석 너머로 넘기지 않아, 레이싱 라인이 꼭짓점에서 안쪽 연석을 지난다', () {
    // 원을 반시계로 돈다(왼쪽 = 안쪽). 바깥(오른쪽)에는 반지름 110m 피트 레인이 나란히 붙어 도로 끝이 104m에서 멈추고,
    // 38~46칸 안쪽에는 에이펙스 연석(바깥 끝 2.5m, 안쪽 끝 1m)이 있다. 잘린 폭을 안쪽으로 다 넘기면 안쪽 끝이 라인에서 9m로 밀려난다.
    final json = _geometryJson(
      pitRadius: 110,
      pitPoints: 80,
      columns: {'edgeLeftM': 1, 'edgeRightM': 1, 'kerbOuterLeftM': 2.5, 'kerbOuterRightM': 0},
    );
    final n = (json['x'] as List).length;
    json['kerbLeft'] = [for (var i = 0; i < n; i++) i >= 38 && i <= 46];
    final profile = trackProfileFromSamples(
      TrackSampleGeometry.fromJsonOrNull(json)!,
      widthM: 13,
      kerbWidthM: kCircuitKerbWidthM,
      pitClearanceM: 6,
    );
    double leftEnd(int k) => 100 - (profile.center[k].distance - profile.leftM[k]);
    double rightEnd(int k) => profile.center[k].distance + profile.rightM[k];

    // 꼭짓점: 안쪽 끝은 연석 안쪽 끝(라인에서 1m)에 붙고 바깥 끝은 피트 레인 앞에 멈춘다 — 그 칸은 도로가 13m보다 좁다.
    expect(leftEnd(42), closeTo(1, 0.05));
    expect(rightEnd(42), closeTo(104, 0.1));
    // 연석에서 먼 칸은 잘린 폭이 안쪽으로 넘어가 폭을 지킨다.
    expect(rightEnd(28), closeTo(104, 0.1));
    expect(profile.leftM[28] + profile.rightM[28], closeTo(13, 0.01));
  });

  test('피트 레인이 비스듬히 멀어지면 막았던 도로 끝이 그만큼 바로 풀려, 다음 코너에서 폭을 바깥으로 채우고 안쪽 연석에 붙는다', () {
    // 반지름 110m로 나란하던 피트 레인이 38칸부터 칸마다 4m씩 바깥으로 멀어진다(Madring 1번 코너: 도로가 꺾여 피트 레인에서 떨어진다).
    // 44~50칸 안쪽에는 에이펙스 연석(안쪽 끝 1m)이 있다. 막은 끝을 천천히 풀면 꼭짓점까지 바깥이 막혀 남고,
    // 잘린 폭이 안쪽으로 넘어가 레이싱 라인이 에이펙스에서 떨어진다.
    final json = _geometryJson(
      pitRadius: 110,
      pitPoints: 60,
      columns: {'edgeLeftM': 1, 'edgeRightM': 1, 'kerbOuterLeftM': 2.5, 'kerbOuterRightM': 0},
    );
    final n = (json['x'] as List).length;
    double pitRadius(int i) => i < 38 ? 110 : 110 + 4.0 * (i - 38);
    json['pitX'] = [for (var i = 0; i < 60; i++) pitRadius(i) * math.cos(i * 0.05)];
    json['pitZ'] = [for (var i = 0; i < 60; i++) pitRadius(i) * math.sin(i * 0.05)];
    json['kerbLeft'] = [for (var i = 0; i < n; i++) i >= 44 && i <= 50];
    final profile = trackProfileFromSamples(
      TrackSampleGeometry.fromJsonOrNull(json)!,
      widthM: 13,
      kerbWidthM: kCircuitKerbWidthM,
      pitClearanceM: 6,
    );
    double leftEnd(int k) => 100 - (profile.center[k].distance - profile.leftM[k]);
    double rightEnd(int k) => profile.center[k].distance + profile.rightM[k];

    // 나란한 구간은 피트 레인 앞에서 멈춘다.
    expect(rightEnd(30), closeTo(104, 0.1));
    // 꼭짓점(47칸): 피트 레인은 46m 밖이다. 안쪽 끝은 연석에 붙고 도로 폭 13m는 바깥으로 채운다.
    expect(leftEnd(47), closeTo(1, 0.05));
    expect(profile.leftM[47] + profile.rightM[47], closeTo(13, 0.05));
  });

  test('시가지 서킷은 피트 레인이 붙은 쪽 도로를 좁혀 사이에 피트 월을 세우고, 그 밖의 서킷은 그대로 둔다', () {
    // 폭 13m 도로(바깥 끝 106.5m)와 반지름 110m 피트 레인(안쪽 끝 106.5m)이 맞닿아 있다.
    final geometry = TrackSampleGeometry.fromJsonOrNull(_geometryJson(pitRadius: 110, pitPoints: 80))!;
    ReplayCircuit build({required bool street}) =>
        ReplayCircuit.build(LapReplay(_circleLap()), samples: geometry, baseWidthM: 13, street: street);
    final street = build(street: true);
    final streetTrack = ReplayTrack3d.build(street);
    final plain = build(street: false);
    final plainTrack = ReplayTrack3d.build(plain);

    for (var i = 25; i <= 55; i++) {
      // 시가지: 도로 끝이 피트 레인 안쪽 끝에서 틈만큼 물러나고(폭은 그대로), 그 사이에 벽이 선다.
      final edge = street.rightPoints[i].distance;
      expect(edge, closeTo(106.5 - kCircuitStreetPitGapM, 0.1));
      expect(street.leftWidths[i] + street.rightWidths[i], closeTo(13, 0.05));
      expect(streetTrack.hasWallRight[i], isTrue);
      expect(edge + streetTrack.wallRightM[i], lessThan(106.5));
      // 그 밖: 도로가 피트 레인에 닿은 한 포장 구역이라 벽이 없다.
      expect(plain.rightPoints[i].distance, closeTo(106.5, 0.05));
      expect(plainTrack.hasWallRight[i], isFalse);
    }
  });

  test('시가지 서킷에서 차들이 달린 가장자리 때문에 도로를 더 못 좁히면 피트 레인을 바깥으로 밀어 벽 자리를 낸다', () {
    // 차들이 달린 띠가 오른쪽 4.5m(가장자리 5m, 반지름 105m)까지라, 반지름 107m 피트 레인(안쪽 끝 103.5m) 앞에서 도로를 멈출 수 없다.
    // 도로 끝 105m에서 틈 2.5m + 피트 레인 반폭 3.5m = 111m로 피트 레인 가운데를 민다.
    final geometry = TrackSampleGeometry.fromJsonOrNull(
      _geometryJson(pitRadius: 107, pitPoints: 80, columns: {'bandRightM': 4.5}),
    )!;
    final circuit = ReplayCircuit.build(LapReplay(_circleLap()), samples: geometry, baseWidthM: 13, street: true);
    final track = ReplayTrack3d.build(circuit);

    for (var i = 25; i <= 55; i++) {
      expect(circuit.rightPoints[i].distance, closeTo(105, 0.05));
      expect(track.hasWallRight[i], isTrue);
    }
    // 피트 레인 가운데 구간(25~55번 칸의 각도)에 놓인 점.
    final middle = [
      for (final p in circuit.pitLane)
        if (math.atan2(p.dy, p.dx) case final angle when angle >= 25 * 0.05 && angle <= 55 * 0.05) p,
    ];
    expect(middle.length, greaterThanOrEqualTo(30));
    for (final p in middle) {
      expect(p.distance, closeTo(111, 0.05));
    }
    // 도로에서 갈라지는 첫 점은 밀지 않는다(합류 구간).
    expect(circuit.pitLane, contains(geometry.pitLine.first));
  });

  test('뱅크가 있으면 노면은 옆으로 기울고, 차는 그 높이에 올라 진행 방향에 맞춰 옆으로 기운다', () {
    // 원을 반시계로 돈다(왼쪽 = 안쪽). 모든 칸에서 안쪽(왼쪽)이 1m에 0.3m 높다.
    final json = _geometryJson(pit: false, columns: {'bankSlope': 0.3});
    final circuit = ReplayCircuit.build(LapReplay(_circleLap()), samples: TrackSampleGeometry.fromJsonOrNull(json)!, baseWidthM: 10);
    final flat = ReplayCircuit.build(LapReplay(_circleLap()), samples: TrackSampleGeometry.fromJsonOrNull(_geometryJson(pit: false))!, baseWidthM: 10);
    final track = ReplayTrack3d.build(circuit);
    const i = 20;
    final center = circuit.center[i];
    final normal = circuit.normals[i];

    expect(circuit.banks[i], closeTo(0.3, 1e-9));
    expect(flat.banks.every((b) => b == 0), isTrue);
    expect(circuit.heightAt(i, center + normal * 3) - circuit.heightAt(i, center), closeTo(0.9, 1e-9));
    expect(circuit.heightAt(i, circuit.leftPoints[i]), greaterThan(circuit.heightAt(i, circuit.rightPoints[i])));
    // 차 높이는 그 자리 노면 높이(뱅크 포함)다.
    final inside = center + normal * 2;
    expect(track.locate(inside).elevation, closeTo(circuit.heightAt(i, inside), 0.05));

    ReplayFrame frame(double heading) => (
          x: inside.dx,
          z: inside.dy,
          heading: heading,
          distanceM: 0,
          speedKph: 200,
          steer: 0,
          gear: 6,
          rpm: 11000,
          throttle: 100,
          brake: 0,
          finished: false,
          batteryPercent: null,
          ersFlowKw: null,
        );
    final along = math.atan2(-normal.dx, normal.dy); // 왼쪽 법선 (−sin, cos)의 진행 방향
    expect(replayCarPose(track, frame(along)).roll, closeTo(math.atan(0.3), 0.01));
    expect(replayCarPose(track, frame(along + math.pi)).roll, closeTo(-math.atan(0.3), 0.01)); // 거슬러 서면 반대로 기운다
    expect(replayCarPose(ReplayTrack3d.build(flat), frame(along)).roll, 0);
  });

  test('피트 월은 피트를 드나들지 않는 차가 연석 너머 포장 노면으로 달린 자리보다 바깥에 서고, 그 자리가 피트 레인에 닿으면 세우지 않는다', () {
    // 원을 반시계로 돈다(오른쪽 = 바깥). 오른쪽 연석 바깥 끝 8m → 도로 끝 106.5m, 피트 레인(반지름 118m) 안쪽 끝 114.5m.
    // 띠 끝 [band]m의 차 몸체는 100 + band + 1m까지 닿는다 — 가운데(110.5m)에 세우면 그 차들이 벽을 뚫고 지나간다(Zandvoort 1번 코너 안쪽).
    // 그 자리가 피트 레인에 닿으면(띠 13m) 도로와 피트 레인이 한 포장 구역이라 벽 없이 피트 레인까지 아스팔트로 잇는다.
    ReplayTrack3d build(double band, void Function(ReplayCircuit) check) {
      final json = _geometryJson(
        pitRadius: 118,
        columns: {'edgeLeftM': 3.5, 'edgeRightM': 9, 'kerbOuterLeftM': 0, 'kerbOuterRightM': 8, 'bandRightM': band},
      );
      json['kerbRight'] = [for (var i = 0; i < (json['x'] as List).length; i++) true];
      final circuit = ReplayCircuit.build(
        LapReplay(_circleLap()),
        samples: TrackSampleGeometry.fromJsonOrNull(json)!,
        baseWidthM: 10,
      );
      check(circuit);
      return ReplayTrack3d.build(circuit);
    }

    late ReplayCircuit wide;
    final passing = build(10, (c) => wide = c);
    // 피트 레인 가운데 칸만 본다 — 양 끝 칸은 도로로 이어지는 입구·출구 길 옆이라 한 포장 구역으로 이어져 벽이 없다.
    for (var i = 3; i <= 7; i++) {
      final wallRadius = wide.center[i].distance + wide.rightWidths[i] + passing.wallRightM[i];
      expect(passing.hasWallRight[i], isTrue);
      expect(wallRadius, greaterThanOrEqualTo(111));
      expect(wallRadius, lessThan(118 - kCircuitPitLaneWidthM / 2));
    }

    final merged = build(13, (_) {});
    for (var i = 2; i <= 7; i++) {
      expect(merged.hasWallRight[i], isFalse);
    }
  });
}
