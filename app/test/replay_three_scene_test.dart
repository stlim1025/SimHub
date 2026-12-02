import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simcenter_app/core/theme/app_colors.dart';
import 'package:simcenter_app/features/lap_detail/domain/ghost_replay.dart';
import 'package:simcenter_app/features/lap_detail/domain/lap_detail_models.dart';
import 'package:simcenter_app/features/lap_detail/presentation/ghost_replay_3d_painter.dart';
import 'package:simcenter_app/features/lap_detail/presentation/replay_circuit.dart';
import 'package:simcenter_app/features/lap_detail/presentation/replay_three_scene.dart';
import 'package:simcenter_app/features/lap_detail/presentation/replay_three_view.dart';

/// 반지름 100m 원을 도는 랩(표본 5m 간격, 100ms마다).
LapTrace _circleLap() {
  const count = 126;
  return LapTrace(
    lapId: 'lap',
    resolutionM: 5,
    timeMs: [for (var i = 0; i < count; i++) i * 100],
    speedKph: [for (var i = 0; i < count; i++) 180],
    throttle: [for (var i = 0; i < count; i++) 100],
    brake: [for (var i = 0; i < count; i++) 0],
    steer: [for (var i = 0; i < count; i++) 0],
    gear: [for (var i = 0; i < count; i++) 6],
    rpm: [for (var i = 0; i < count; i++) 11000],
    worldPosX: [for (var i = 0; i < count; i++) 100 * math.cos(i * 5 / 100)],
    worldPosZ: [for (var i = 0; i < count; i++) 100 * math.sin(i * 5 / 100)],
  );
}

/// [layer]의 [vertex]번 꼭짓점부터 사각형 하나(삼각형 둘, 6꼭짓점)의 가운데(수평 X·Z).
Offset _quadCenter(ReplayTrackLayer layer, int vertex) {
  final p = layer.positions;
  var x = 0.0;
  var z = 0.0;
  for (var k = 0; k < 6; k++) {
    x += p[(vertex + k) * 3];
    z += p[(vertex + k) * 3 + 2];
  }
  return Offset(x / 6, z / 6);
}

/// 늘 숨는 차(기록이 끊긴 구간을 흉내 낸다).
class _HiddenCar implements ReplayCar {
  _HiddenCar(this.inner);

  final ReplayCar inner;

  @override
  ReplayFrame frameAt(double elapsedMs) => inner.frameAt(elapsedMs);

  @override
  double headingAt(double elapsedMs, {required double lookM}) => inner.headingAt(elapsedMs, lookM: lookM);

  @override
  bool visibleAt(double elapsedMs) => false;
}

void main() {
  final player = LapReplay(_circleLap());
  final track = ReplayTrack3d.build(ReplayCircuit.build(player));

  group('트랙 메시', () {
    final mesh = buildReplayTrackMesh(track);

    test('면 종류별 층: 꼭짓점마다 위치 XYZ·무늬 좌표 UV·색 RGB, 삼각형 단위', () {
      for (final layer in mesh.layers) {
        expect(layer.positions.length % 9, 0, reason: layer.surface.name);
        expect(layer.colors.length, layer.positions.length);
        expect(layer.uvs.length, layer.vertexCount * 2);
      }
      expect(mesh.layers.map((l) => l.surface).toSet().length, mesh.layers.length);
      expect(mesh.vertexCount, greaterThan(track.length * 6));
    });

    test('바닥·아스팔트·선(가장자리와 출발선)이 있고, 넓은 바닥은 잔디 색·지형이 내려가 닿는 높이', () {
      final asphalt = mesh.layer(ReplaySurface.asphalt)!;
      final ground = mesh.layer(ReplaySurface.ground)!;

      expect(asphalt.colors[0], closeTo(AppColors.replayAsphalt.r, 1e-6));
      expect(ground.colors[0], closeTo(AppColors.replayGrass3d.r, 1e-6));
      expect(mesh.layer(ReplaySurface.line), isNotNull);
      expect(mesh.groundColor, AppColors.replayGrass3d);
      // 평평한 서킷(노면 높이 0): 지형이 트랙에서 멀어지며 노면보다 0.5m 아래까지 내려간다.
      expect(mesh.minElevationM, closeTo(-0.5, 1e-3));
      expect(mesh.street, isFalse);
    });

    test('출발선 뒤 그리드 22칸(칸마다 가로선 + 옆 다리 둘)이 흰 선 층에 들어 있고, 좌우를 번갈아 앉는다', () {
      // 흰 가장자리 선(칸마다 양쪽 한 장씩 — 연석 옆으로도 이어 그린다)과 출발선 한 장 뒤에 그리드가 온다.
      final withoutGrid = track.length * 2 * 6 + 6;
      final line = mesh.layer(ReplaySurface.line)!;

      expect(line.vertexCount, withoutGrid + 22 * 3 * 6);
      // 첫 두 칸의 가로선 가운데는 중심선 양쪽에 있다(옆 거리 부호가 다르다).
      final first = _quadCenter(line, withoutGrid + 0 * 3 * 6).distance;
      final second = _quadCenter(line, withoutGrid + 1 * 3 * 6).distance;
      expect(first, isNot(closeTo(100, 0.5)));
      expect((first - 100).sign, isNot((second - 100).sign));
    });

    test('실제 출발 위치를 주면 차마다 그 앞바퀴 바로 앞에 칸을 노면 높이로 그린다', () {
      final withoutGrid = track.length * 2 * 6 + 6;
      final line = buildReplayTrackMesh(track, grid: [(x: 100, z: 0, heading: math.pi / 2)]).layer(ReplaySurface.line)!;

      expect(line.vertexCount, withoutGrid + 3 * 6);
      final bar = _quadCenter(line, withoutGrid);
      expect(bar.dx, closeTo(100, 0.01));
      expect(bar.dy, closeTo(2.1, 0.01));
      expect(line.positions[withoutGrid * 3 + 1], closeTo(track.locate(bar).elevation + 0.05, 1e-3));
    });

    test('흰 가장자리 선은 연석이 있는 곳에도 도로 끝 안쪽에 이어 그린다(연석이 끝나는 자리에서 선이 튀어나오지 않게)', () {
      // 반지름 100m 원은 곡률이 커서 둘레가 모두 연석이다.
      expect(track.circuit.kerbLeft.every((k) => k), isTrue);
      expect(mesh.layer(ReplaySurface.kerb), isNotNull);
      final line = mesh.layer(ReplaySurface.line)!;
      // 첫 칸의 왼쪽 가장자리 선: 도로 왼쪽 끝에서 안쪽으로 0.4m 폭.
      final edge = track.circuit.leftPoints[0].distance;
      final radii = [for (var k = 0; k < 6; k++) Offset(line.positions[k * 3], line.positions[k * 3 + 2]).distance];
      expect(radii.reduce(math.min), closeTo(edge, 0.05));
      expect(radii.reduce(math.max), closeTo(edge + 0.4, 0.05));
    });

    test('지형: 방호벽 바깥으로 트랙 높이를 따라 깔리고(멀어지면 넓은 바닥 높이로), 노면·잔디 면 위로 올라오지 않는다', () {
      final ground = mesh.layer(ReplaySurface.ground)!;
      final p = ground.positions;
      var farthest = 0.0;
      var highest = double.negativeInfinity;
      double? nearWall;
      for (var k = 0; k < p.length; k += 3) {
        final radius = Offset(p[k], p[k + 2]).distance;
        farthest = math.max(farthest, radius);
        highest = math.max(highest, p[k + 1]);
        // 방호벽 바로 바깥(중심에서 125~135m)의 지형 높이.
        if (radius > 125 && radius < 135 && p[k + 1] < 0) {
          nearWall = math.max(nearWall ?? double.negativeInfinity, p[k + 1]);
        }
      }
      // 트랙(반지름 100m)에서 300m 넘게 깔린다.
      expect(farthest, greaterThan(400));
      // 잔디 면(높이 0) 위로 올라온 꼭짓점이 없다.
      expect(highest, lessThanOrEqualTo(1e-6));
      // 트랙 옆 지형은 노면 바로 아래(0.25m)다 — 저 아래 바닥으로 뚝 떨어지지 않는다.
      expect(nearWall, closeTo(-0.25, 0.05));
    });

    test('바닥 면(잔디·그래블·아스팔트·선·연석)은 왼쪽·오른쪽 모두 위를 향한다(한쪽 면만 그리므로 뒤집히면 안 보인다)', () {
      for (final surface in [ReplaySurface.ground, ReplaySurface.gravel, ReplaySurface.asphalt, ReplaySurface.line, ReplaySurface.kerb]) {
        final layer = mesh.layer(surface);
        if (layer == null) {
          continue;
        }
        final p = layer.positions;
        for (var o = 0; o < p.length; o += 9) {
          final normalY = (p[o + 5] - p[o + 2]) * (p[o + 6] - p[o]) - (p[o + 3] - p[o]) * (p[o + 8] - p[o + 2]);
          expect(normalY, greaterThanOrEqualTo(0), reason: '${surface.name} triangle ${o ~/ 9}');
        }
      }
    });

    test('아스팔트 무늬 좌표: U는 중심선을 따라 늘고, V는 옆 거리(왼쪽 +, 오른쪽 −)', () {
      final uv = mesh.layer(ReplaySurface.asphalt)!.uvs;
      var maxU = 0.0;
      var minV = 0.0;
      var maxV = 0.0;
      for (var k = 0; k < uv.length; k += 2) {
        maxU = math.max(maxU, uv[k]);
        minV = math.min(minV, uv[k + 1]);
        maxV = math.max(maxV, uv[k + 1]);
      }

      // 반지름 100m 원 둘레(약 628m)를 따라 잰 거리, 길 폭 절반쯤의 옆 거리.
      expect(maxU, closeTo(2 * math.pi * 100, 30));
      expect(maxV, greaterThan(4));
      expect(minV, lessThan(-4));
    });
  });

  group('프레임 상태', () {
    test('카메라 자세 7칸 + 차 수 + 차마다 자세·색·불투명도, 숨은 차는 뺀다', () {
      const elapsed = 3000.0;
      final state = packReplayFrame(
        track,
        [
          (car: player, color: const Color(0xFFFF0000), opacity: 1, tyre: (_) => AppColors.tyreSoft, drs: (_) => true),
          (car: _HiddenCar(player), color: const Color(0xFF00FF00), opacity: 0.5, tyre: null, drs: null),
          (car: player, color: const Color(0xFF0000FF), opacity: 0.5, tyre: null, drs: null),
        ],
        ReplayCamera.chase,
        elapsed,
      );
      final pose = replayCameraPose(track, player, ReplayCamera.chase, elapsed);
      final frame = player.frameAt(elapsed);

      expect(state.length, 8 + 2 * kReplayFrameCarStride);
      expect(state[0], closeTo(pose.eye.x, 1e-3));
      expect(state[4], closeTo(pose.target.y, 1e-3));
      expect(state[6], closeTo(pose.fovRadians, 1e-6));
      expect(state[7], 2);
      expect(state[8], closeTo(frame.x, 1e-3));
      expect(state[10], closeTo(frame.z, 1e-3));
      expect(state[11], closeTo(frame.heading, 1e-5));
      expect(state[13], 1); // 첫 차 빨강
      expect(state[8 + kReplayFrameCarStride + 7], 1); // 둘째로 보이는 차 파랑
      expect(state[8 + kReplayFrameCarStride + 8], 0.5);
      expect(state[17], closeTo(frame.steer, 1e-6));
      expect(state[18], closeTo(frame.distanceM, 1e-2));
      expect(state[19], closeTo(AppColors.tyreSoft.r, 1e-6));
      expect(state[8 + kReplayFrameCarStride + 11], kReplayFrameNoTyre); // 고스트는 띠 없음
      // DRS 열림, 브레이크 0~1, 속도 m/s, 먼지(도로 위라 없음).
      expect(state[8 + 15], 1);
      expect(state[8 + kReplayFrameCarStride + 15], 0); // DRS를 모르는 차는 닫힘
      expect(state[8 + 16], 0);
      expect(state[8 + 17], closeTo(180 / 3.6, 1e-3));
      expect(state[8 + 18], 0);
    });

    test('먼지: 뒷바퀴가 포장(도로·연석) 밖 방호벽 안쪽에 있으면 그쪽 바퀴에 잔디·자갈 종류를 싣는다', () {
      final frame = player.frameAt(3000);
      final spot = track.locate(Offset(frame.x, frame.z));
      final i = spot.index;
      final circuit = track.circuit;
      // 도로(와 연석) 끝에서 1.5m 더 나간 곳(왼쪽)으로 차를 옮긴다 — 바퀴 둘 다 포장 밖이고 방호벽(끝에서 4.5m) 안쪽.
      final kerb = circuit.kerbLeft[i] ? kCircuitKerbWidthM : 0.0;
      final out = circuit.center[i] + spot.normal * (circuit.leftWidths[i] + kerb + 1.5);
      final ReplayFrame off = (
        x: out.dx,
        z: out.dy,
        heading: frame.heading,
        distanceM: frame.distanceM,
        speedKph: frame.speedKph,
        steer: 0,
        gear: frame.gear,
        rpm: frame.rpm,
        throttle: 0,
        brake: 0,
        finished: false,
        batteryPercent: null,
        ersFlowKw: null,
      );

      final code = replayDustCode(track, off);
      final kinds = [code % 3, code ~/ 3];
      final expected = track.gravelSide[i] > 0 ? kReplayDustGravel : kReplayDustGrass;

      expect(replayDustCode(track, frame), 0); // 도로 위
      expect(kinds, everyElement(expected));
    });
  });

  group('고무 자국 지도', () {
    final line = [for (var i = 0; i < track.length; i++) track.circuit.center[i]];
    final rubber = buildReplayRubberMap(track, [line])!;

    test('주행선이 지나간 자리(중심선 위)는 짙고, 도로 끝 쪽은 옅다', () {
      expect(rubber.data.length, rubber.width * rubber.height);
      expect(rubber.at(rubber.lengthM / 2, 0), greaterThan(0.3));
      expect(rubber.at(rubber.lengthM / 2, 6), lessThan(0.05));
      expect(rubber.at(rubber.lengthM / 2, -6), lessThan(0.05));
    });

    test('같은 선을 두 번 지나가면 더 짙어지되 1을 넘지 않는다', () {
      final twice = buildReplayRubberMap(track, [line, line])!;

      expect(twice.at(rubber.lengthM / 2, 0), greaterThan(rubber.at(rubber.lengthM / 2, 0)));
      expect(twice.data.reduce(math.max), lessThanOrEqualTo(255));
    });

    test('주행선을 주지 않으면 지도를 만들지 않고, 메시는 주행선을 받으면 지도를 싣는다', () {
      expect(buildReplayRubberMap(track, const []), isNull);
      expect(buildReplayTrackMesh(track).rubber, isNull);
      expect(buildReplayTrackMesh(track, rubberLines: [line]).rubber, isNotNull);
    });

    test('추격 카메라는 차 뒤 위에서 차 앞을 본다', () {
      final pose = replayCameraPose(track, player, ReplayCamera.chase, 3000);
      final frame = player.frameAt(3000);
      final toTarget = Offset(pose.target.x - pose.eye.x, pose.target.z - pose.eye.z);
      final forward = Offset(math.cos(frame.heading), math.sin(frame.heading));

      expect(pose.eye.y, greaterThan(pose.target.y));
      expect(toTarget.dx * forward.dx + toTarget.dy * forward.dy, greaterThan(0));
    });
  });

  testWidgets('웹이 아니면 WebGL 다시보기를 켜지 않고 대신 그림을 그린다', (tester) async {
    expect(replayThreeEnabled, isFalse);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ReplayThreeView(
          track: track,
          cars: [(car: player, color: AppColors.accent, opacity: 1, tyre: null, drs: null)],
          camera: ReplayCamera.chase,
          time: ValueNotifier<double>(0),
          fallback: const Text('fallback'),
        ),
      ),
    );

    expect(find.text('fallback'), findsOneWidget);
  });
}
