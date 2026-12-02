import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../../../core/theme/app_colors.dart';
import '../domain/ghost_replay.dart';
import 'ghost_replay_3d_painter.dart';
import 'replay_circuit.dart';

/// 바닥 층마다 노면 위로 띄우는 높이(m): 겹친 면이 깜빡이지 않게(잔디 < 그래블 < 포장 런오프 < 아스팔트 < 흰 선 < 연석).
const double _gravelLiftM = 0.02;
const double _runoffLiftM = 0.03;
const double _asphaltLiftM = 0.04;

/// 포장 런오프 아스팔트 색(본선보다 아주 조금 밝게 — 흰 선·연석 너머라는 것만 구분된다).
const double _runoffLighten = 0.05;

/// 지형(트랙 높이를 따라가는 바닥): 격자 한 칸(m), 트랙에서 이 거리(m)까지 깔고, 이 거리(m)부터 넓은 바닥 높이로 서서히 내려간다.
/// 높이는 가까운 중심선 높이의 거리 가중 평균(가중치 = 1 / (거리² + [_terrainSoftM]²)²)이고, 노면·잔디 면보다 [_terrainBelowM] 아래에 둔다.
const double _terrainCellM = 20;
const double _terrainReachM = 320;
const double _terrainFadeStartM = 60;
const double _terrainSoftM = 12;
const double _terrainBelowM = 0.25;

/// 지형을 누르는 노면 표본을 중심선에서 방호벽까지 이 간격(m)으로 잡고, 지형 높이를 재는 중심선 점은 이 칸마다 하나씩 쓴다.
const double _terrainSampleStepM = 5;
const int _terrainAnchorStride = 2;

/// 지형이 내려가 닿는 바닥: 가장 낮은 노면보다 이만큼(m) 아래.
const double _terrainBaseBelowM = 0.5;
const double _edgeLineLiftM = 0.05;

/// 연석 단면 높이(m): 도로 쪽 끝, 가장 솟은 곳(폭의 [_kerbCrownAt] 지점), 바깥 끝. 살짝 솟은 둔덕 모양.
const double _kerbInnerLiftM = 0.045;
const double _kerbCrownLiftM = 0.1;
const double _kerbOuterLiftM = 0.07;
const double _kerbCrownAt = 0.35;

/// 흰 가장자리 선 폭(m, 도로 안쪽으로).
const double _edgeLineWidthM = 0.4;

/// 출발·결승선 폭(m, 진행 방향).
const double _startLineDepthM = 1.2;

/// 출발 그리드: 칸 수, 출발선에서 첫 칸까지와 칸 사이 거리(m, 진행 반대쪽), 칸 앞 가로선 폭·두께, 옆 다리 길이·두께(m),
/// 칸 가운데의 옆 위치(길 절반 폭에 대한 비, 칸마다 좌우 번갈아).
const int _gridSlots = 22;
const double _gridFirstSlotM = 8;
const double _gridSlotGapM = 8;
const double _gridBarWidthM = 2.4;
const double _gridBarDepthM = 0.2;
const double _gridLegLengthM = 1.2;
const double _gridLegWidthM = 0.15;
const double _gridSideRatio = 0.45;

/// 실제 출발 위치로 칸을 그릴 때 앞 가로선을 차 기준점에서 앞으로 띄우는 거리(m, 앞바퀴 바로 앞).
const double _gridBarAheadM = 2.1;

/// 방호벽 위 펜스 높이(m).
const double _fenceHeightM = 2.6;

/// 피트 레인 아스팔트 색(본선보다 조금 밝게).
const double _pitLaneLighten = 0.08;

/// 프레임 상태 묶음: 카메라(눈 XYZ·목표 XYZ·세로 화각) 7칸, 차 수 1칸, 차마다 [kReplayFrameCarStride]칸.
const int _cameraFields = 7;
const int _headerFields = _cameraFields + 1;

/// 차 한 대 칸 수: 기준점 XYZ, 진행 방향, 기울기, 몸체 색 RGB, 불투명도, 스티어, 달린 거리(바퀴 회전), 타이어 띠 색 RGB,
/// 옆 기울기(뱅크, 차의 왼쪽이 높으면 +), DRS 열림(0/1), 브레이크(0~1), 속도(m/s), 먼지([replayDustCode]).
const int kReplayFrameCarStride = 19;

/// 먼지 종류(three.js `Dust`와 같은 값): 없음, 자갈, 잔디.
const int kReplayDustNone = 0;
const int kReplayDustGravel = 1;
const int kReplayDustGrass = 2;

/// 먼지 칸에서 한쪽 바퀴 종류가 차지하는 자리 수(3진수 한 자리).
const int _dustBase = 3;

/// 뒷바퀴 자리: 차 기준점에서 뒤로, 옆으로(m). three.js 차 모델의 뒷바퀴와 같다.
const double _rearWheelBackM = 1.95;
const double _rearWheelSideM = 0.77;

/// 바퀴가 포장 끝을 이만큼(m) 넘어야 포장 밖으로 본다(끝에 걸친 정도로는 먼지를 내지 않는다).
const double _dustEdgeMarginM = 0.3;

/// 피트 레인 가운데에서 이 거리(m) 안이면 피트 레인 위로 본다.
const double _pitLaneReachM = kCircuitPitLaneWidthM / 2 + 1.5;

const double _percentMax = 100;
const double _kphPerMps = 3.6;

/// 그래블 바깥 끝을 잔디 색으로 섞는 폭(m). 자갈밭과 잔디의 경계가 칼로 자른 선처럼 보이지 않게 한다.
const double _gravelFadeM = 3;

/// 피트 레인 아스팔트의 무늬 좌표 U를 본선 길이 뒤로 이만큼(m) 띄운다 — 본선의 고무 자국 지도가 피트 레인에 찍히지 않게.
const double _pitUvGapM = 1000;

/// 고무 자국 지도: 가로 한 칸 길이(m)와 가로 칸 수 상한, 중심선 좌우로 담는 폭(m)과 세로 칸 수.
const double _rubberCellM = 2.5;
const int _rubberMaxColumns = 2048;
const double _rubberHalfWidthM = 16;
const int _rubberRows = 64;

/// 주행선을 이 간격(m)으로 다시 찍어 지도에 올리고, 찍을 때마다 옆으로 이 폭(m, 표준편차)만큼 번지게 한다.
const double _rubberStepM = 2;
const double _rubberSigmaM = 1.2;

/// 직선에서의 진하기(0~1). 곡률이 [_rubberCornerCurvature](1/m) 이상인 코너에서 1 — 코너에서 타이어가 더 닳아 고무가 많이 쌓인다.
const double _rubberStraight = 0.5;
const double _rubberCornerCurvature = 0.02;

/// 여러 번 지나간 곳이 더 짙어지되 1을 넘지 않게 누르는 세기(값 = 1 − e^(−쌓인 양 × 이 값)).
const double _rubberSaturation = 1.4;

/// 타이어 띠 색을 모를 때 R 칸에 넣는 값(띠를 숨긴다).
const double kReplayFrameNoTyre = -1;

/// 트랙 면 종류(three.js 쪽이 종류마다 재질·무늬를 고른다). 순서 번호를 그대로 넘긴다.
enum ReplaySurface { ground, gravel, asphalt, line, kerb, barrier, fence }

/// 한 면 종류의 삼각형 목록: 꼭짓점 위치 XYZ(월드, m), 무늬 좌표 UV(m — 길이 방향 거리, 옆 거리 또는 높이), 꼭짓점 색 RGB(0~1).
class ReplayTrackLayer {
  const ReplayTrackLayer({required this.surface, required this.positions, required this.uvs, required this.colors});

  final ReplaySurface surface;
  final Float32List positions;
  final Float32List uvs;
  final Float32List colors;

  int get vertexCount => positions.length ~/ 3;
}

/// 고무 자국 지도(한 칸 1바이트, 행 우선): 가로 = 중심선을 따라 잰 거리(0 ~ [lengthM]),
/// 세로 = 중심선에서 잰 옆 거리(−[halfWidthM] ~ +[halfWidthM], 왼쪽 +). 값 0~255 = 고무가 쌓인 정도.
class ReplayRubberMap {
  const ReplayRubberMap({
    required this.data,
    required this.width,
    required this.height,
    required this.lengthM,
    required this.halfWidthM,
  });

  final Uint8List data;
  final int width;
  final int height;
  final double lengthM;
  final double halfWidthM;

  /// 거리 [alongM]·옆 거리 [lateralM] 칸의 값(0~1). 지도 밖이면 0.
  double at(double alongM, double lateralM) {
    final column = (alongM / lengthM * width).floor();
    final row = ((lateralM + halfWidthM) / (2 * halfWidthM) * height).floor();
    if (column < 0 || column >= width || row < 0 || row >= height) {
      return 0;
    }
    return data[row * width + column] / 255;
  }
}

/// three.js에 넘기는 트랙 메시: 면 종류별 층, 도로 밖 바닥 색, 시가지인지, 아스팔트에 굽는 고무 자국 지도(주행선을 모르면 null).
class ReplayTrackMesh {
  const ReplayTrackMesh({
    required this.layers,
    required this.groundColor,
    required this.minElevationM,
    required this.street,
    this.rubber,
  });

  final List<ReplayTrackLayer> layers;

  /// 아스팔트 고무 자국 지도.
  final ReplayRubberMap? rubber;

  /// 메시 밖 넓은 바닥 색(시가지는 회색, 그 밖은 잔디).
  final Color groundColor;

  /// 가장 낮은 노면 높이(m). 넓은 바닥을 이보다 조금 아래에 깐다.
  final double minElevationM;

  /// 시가지 서킷(방호벽을 콘크리트로, 바닥을 회색으로 그린다).
  final bool street;

  int get vertexCount => layers.fold(0, (sum, layer) => sum + layer.vertexCount);

  /// [surface] 층. 그 면이 하나도 없으면 null.
  ReplayTrackLayer? layer(ReplaySurface surface) {
    for (final l in layers) {
      if (l.surface == surface) {
        return l;
      }
    }
    return null;
  }
}

/// 경과 시간마다 타이어 옆 띠 색(컴파운드 — 피트에서 바뀐다, 모르면 null).
typedef ReplayTyreAt = Color? Function(double elapsedMs);

/// 경과 시간마다 DRS(뒷날개 플랩)가 열려 있는지.
typedef ReplayDrsAt = bool Function(double elapsedMs);

/// 그릴 차 한 대: 움직임·몸체 색·불투명도(고스트는 반투명)·타이어 옆 띠 색(없으면 null)·DRS(모르면 null = 늘 닫힘).
typedef ReplaySceneCar = ({ReplayCar car, Color color, double opacity, ReplayTyreAt? tyre, ReplayDrsAt? drs});

/// 실제 출발 그리드 한 칸: 소등 전 차 기준점(월드 X·Z, m)과 진행 방향(라디안, 차 자세와 같은 기준).
typedef ReplayGridSlot = ({double x, double z, double heading});

/// 메시 꼭짓점 하나: 월드 위치와 무늬 좌표(m).
typedef _Vertex = ({double x, double y, double z, double u, double v});

/// 면 종류 하나를 쌓는 버퍼.
class _LayerBuilder {
  _LayerBuilder(this.surface);

  final ReplaySurface surface;
  final positions = <double>[];
  final uvs = <double>[];
  final colors = <double>[];

  /// 네 꼭짓점 사각형. 바닥 면은 한쪽 면만 그리므로(three.js 앞면 = 위에서 볼 때 반시계) 법선이 아래를 향하면 순서를 뒤집는다 —
  /// 왼쪽·오른쪽 가장자리를 같은 순서로 쌓아도 양쪽 다 보이게.
  /// [farColor]를 주면 뒤 두 꼭짓점([c]·[d])을 그 색으로 칠해 [a]·[b] 쪽에서 서서히 바뀌게 한다.
  void quad(_Vertex a, _Vertex b, _Vertex c, _Vertex d, Color color, {Color? farColor}) {
    final normalY = (b.z - a.z) * (c.x - a.x) - (b.x - a.x) * (c.z - a.z);
    final far = farColor ?? color;
    final va = (a, color);
    final vb = (b, color);
    final vc = (c, far);
    final vd = (d, far);
    for (final (p, tint) in normalY < 0 ? [va, vc, vb, va, vd, vc] : [va, vb, vc, va, vc, vd]) {
      positions
        ..add(p.x)
        ..add(p.y)
        ..add(p.z);
      uvs
        ..add(p.u)
        ..add(p.v);
      colors
        ..add(tint.r)
        ..add(tint.g)
        ..add(tint.b);
    }
  }

  ReplayTrackLayer build() => ReplayTrackLayer(
    surface: surface,
    positions: Float32List.fromList(positions),
    uvs: Float32List.fromList(uvs),
    colors: Float32List.fromList(colors),
  );
}

/// [track]을 three.js 메시로(순수 계산): 방호벽 사이 바닥(잔디), 그래블, 포장 런오프(도로 끝 너머 차들이 포장 노면으로 달린 자리),
/// 아스팔트, 흰 가장자리 선(연석 옆으로도 이어진다)·출발선, 연석(살짝 솟은 단면), 방호벽, 그 위 펜스, 피트 레인,
/// 그리고 방호벽 바깥으로 트랙 높이를 따라가는 지형(트랙이 낮은 바닥 위에 떠 보이지 않게). 층마다 조금씩 띄워 겹친 면이 깜빡이지 않게 한다.
/// 무늬 좌표 U는 중심선을 따라 잰 거리, V는 중심선에서 잰 옆 거리(벽·펜스는 높이)라 무늬가 길을 따라 흐른다.
/// 출발 그리드는 [grid](실제 출발 위치)가 있으면 그 자리에, 없으면 출발선 뒤로 일정한 간격으로 그린다.
/// [rubberLines](주행선들)을 주면 아스팔트에 구울 고무 자국 지도도 만든다.
ReplayTrackMesh buildReplayTrackMesh(
  ReplayTrack3d track, {
  List<ReplayGridSlot>? grid,
  List<List<Offset>> rubberLines = const [],
}) {
  final circuit = track.circuit;
  final center = circuit.center;
  final n = center.length;
  final ground = circuit.street ? AppColors.replayStreetGround : AppColors.replayGrass3d;
  final layers = {for (final s in ReplaySurface.values) s: _LayerBuilder(s)};
  final runoffColor = Color.lerp(AppColors.replayAsphalt, AppColors.replayRoadEdge, _runoffLighten)!;

  // 점마다 중심선을 따라 잰 거리(m).
  final along = List<double>.filled(n, 0);
  for (var i = 1; i < n; i++) {
    along[i] = along[i - 1] + (center[i] - center[i - 1]).distance;
  }

  // 점 [i]에서 길이 방향 [u]인 꼭짓점: 수평 위치 [p], 노면(뱅크 포함) 위 [lift]. 옆 거리는 중심선에서 잰다(왼쪽 +).
  _Vertex vertex(int i, double u, Offset p, double lift, {required bool left}) {
    final side = (p - center[i]).distance;
    return (x: p.dx, y: circuit.heightAt(i, p) + lift, z: p.dy, u: u, v: left ? side : -side);
  }

  final segments = circuit.closed ? n : n - 1;
  for (var i = 0; i < segments; i++) {
    final j = (i + 1) % n;
    final ui = along[i];
    final uj = ui + (center[j] - center[i]).distance;
    _Vertex li(Offset p, double lift) => vertex(i, ui, p, lift, left: true);
    _Vertex lj(Offset p, double lift) => vertex(j, uj, p, lift, left: true);
    _Vertex ri(Offset p, double lift) => vertex(i, ui, p, lift, left: false);
    _Vertex rj(Offset p, double lift) => vertex(j, uj, p, lift, left: false);

    final leftI = circuit.leftPoints[i];
    final leftJ = circuit.leftPoints[j];
    final rightI = circuit.rightPoints[i];
    final rightJ = circuit.rightPoints[j];
    final oli = track.outwardLeft[i];
    final olj = track.outwardLeft[j];
    final ori = track.outwardRight[i];
    final orj = track.outwardRight[j];

    // 방호벽 사이 바닥(그래블·아스팔트 밑까지, 중심선 양쪽으로 한 장씩).
    layers[ReplaySurface.ground]!
      ..quad(li(leftI + oli * track.wallLeftM[i], 0), lj(leftJ + olj * track.wallLeftM[j], 0), lj(center[j], 0), li(center[i], 0), ground)
      ..quad(ri(center[i], 0), rj(center[j], 0), rj(rightJ + orj * track.wallRightM[j], 0), ri(rightI + ori * track.wallRightM[i], 0), ground);

    final gravel = track.gravelSide[i];
    if (gravel != 0) {
      final isLeft = gravel > 0;
      final (ei, ej, oi, oj) = isLeft ? (leftI, leftJ, oli, olj) : (rightI, rightJ, ori, orj);
      final inset = (isLeft ? circuit.kerbLeft : circuit.kerbRight)[i] ? kCircuitKerbWidthM : 0.0;
      final (wi, wj) = isLeft ? (track.wallLeftM[i], track.wallLeftM[j]) : (track.wallRightM[i], track.wallRightM[j]);
      final (vi, vj) = isLeft ? (li, lj) : (ri, rj);
      // 안쪽은 자갈 색 그대로, 바깥 [_gravelFadeM]는 잔디 색으로 서서히 바꿔 경계를 흐린다.
      const solid = kCircuitGravelWidthM - _gravelFadeM;
      layers[ReplaySurface.gravel]!
        ..quad(
          vi(ei + oi * math.min(inset, wi), _gravelLiftM),
          vj(ej + oj * math.min(inset, wj), _gravelLiftM),
          vj(ej + oj * math.min(inset + solid, wj), _gravelLiftM),
          vi(ei + oi * math.min(inset + solid, wi), _gravelLiftM),
          AppColors.replayGravel,
        )
        ..quad(
          vi(ei + oi * math.min(inset + solid, wi), _gravelLiftM),
          vj(ej + oj * math.min(inset + solid, wj), _gravelLiftM),
          vj(ej + oj * math.min(inset + kCircuitGravelWidthM, wj), _gravelLiftM),
          vi(ei + oi * math.min(inset + kCircuitGravelWidthM, wi), _gravelLiftM),
          AppColors.replayGravel,
          farColor: ground,
        );
    }

    // 포장 런오프: 도로 끝 너머 포장 노면 끝까지(방호벽 안쪽에서만). 흰 선·연석은 그 위에 그대로 남는다.
    for (final (ei, ej, oi, oj, extraI, extraJ, wi, wj, vi, vj) in [
      (
        leftI,
        leftJ,
        oli,
        olj,
        circuit.runoffLeftM[i] - circuit.leftWidths[i],
        circuit.runoffLeftM[j] - circuit.leftWidths[j],
        track.wallLeftM[i],
        track.wallLeftM[j],
        li,
        lj,
      ),
      (
        rightI,
        rightJ,
        ori,
        orj,
        circuit.runoffRightM[i] - circuit.rightWidths[i],
        circuit.runoffRightM[j] - circuit.rightWidths[j],
        track.wallRightM[i],
        track.wallRightM[j],
        ri,
        rj,
      ),
    ]) {
      if (extraI > kCircuitRunoffMinM || extraJ > kCircuitRunoffMinM) {
        layers[ReplaySurface.asphalt]!.quad(
          vi(ei, _runoffLiftM),
          vj(ej, _runoffLiftM),
          vj(ej + oj * math.min(extraJ, wj), _runoffLiftM),
          vi(ei + oi * math.min(extraI, wi), _runoffLiftM),
          runoffColor,
        );
      }
    }

    layers[ReplaySurface.asphalt]!
      ..quad(li(leftI, _asphaltLiftM), lj(leftJ, _asphaltLiftM), lj(center[j], _asphaltLiftM), li(center[i], _asphaltLiftM), AppColors.replayAsphalt)
      ..quad(ri(center[i], _asphaltLiftM), rj(center[j], _asphaltLiftM), rj(rightJ, _asphaltLiftM), ri(rightI, _asphaltLiftM), AppColors.replayAsphalt);

    for (final (kerbs, ei, ej, oi, oj, vi, vj) in [
      (circuit.kerbLeft, leftI, leftJ, oli, olj, li, lj),
      (circuit.kerbRight, rightI, rightJ, ori, orj, ri, rj),
    ]) {
      if (kerbs[i]) {
        // 도로 쪽 끝 → 가장 솟은 곳 → 바깥 끝, 두 장으로 둔덕 단면을 만든다. 줄무늬는 무늬가 그린다(꼭짓점 색은 흰색).
        const crown = kCircuitKerbWidthM * _kerbCrownAt;
        layers[ReplaySurface.kerb]!
          ..quad(
            vi(ei, _kerbInnerLiftM),
            vj(ej, _kerbInnerLiftM),
            vj(ej + oj * crown, _kerbCrownLiftM),
            vi(ei + oi * crown, _kerbCrownLiftM),
            AppColors.replayRoadEdge,
          )
          ..quad(
            vi(ei + oi * crown, _kerbCrownLiftM),
            vj(ej + oj * crown, _kerbCrownLiftM),
            vj(ej + oj * kCircuitKerbWidthM, _kerbOuterLiftM),
            vi(ei + oi * kCircuitKerbWidthM, _kerbOuterLiftM),
            AppColors.replayRoadEdge,
          );
      }
      // 흰 가장자리 선은 연석이 있는 곳에도 도로 끝 안쪽에 그대로 이어 그린다(실제 서킷처럼 연석은 흰 선 바깥에 붙는다) —
      // 연석 구간에서 선을 끊으면 연석이 끝나는 자리에서 흰 선이 연석보다 도로 쪽으로 튀어나와 보인다.
      layers[ReplaySurface.line]!.quad(
        vi(ei - oi * _edgeLineWidthM, _edgeLineLiftM),
        vj(ej - oj * _edgeLineWidthM, _edgeLineLiftM),
        vj(ej, _edgeLineLiftM),
        vi(ei, _edgeLineLiftM),
        AppColors.replayRoadEdge,
      );
    }

    for (final (standing, edges, outward, offsets) in [
      (track.hasWallLeft, circuit.leftPoints, track.outwardLeft, track.wallLeftM),
      (track.hasWallRight, circuit.rightPoints, track.outwardRight, track.wallRightM),
    ]) {
      if (!standing[i] || !standing[j]) {
        continue;
      }
      final bi = edges[i] + outward[i] * offsets[i];
      final bj = edges[j] + outward[j] * offsets[j];
      // 벽의 무늬 좌표 V는 노면에서 잰 높이, 펜스는 벽 위에서 잰 높이.
      final top = track.wallHeightM;
      _Vertex wall(int k, double u, Offset p, double height, [double base = 0]) =>
          (x: p.dx, y: circuit.heightAt(k, p) + base + height, z: p.dy, u: u, v: height);
      layers[ReplaySurface.barrier]!.quad(wall(i, ui, bi, 0), wall(j, uj, bj, 0), wall(j, uj, bj, top), wall(i, ui, bi, top), AppColors.replayWall);
      layers[ReplaySurface.fence]!.quad(
        wall(i, ui, bi, 0, top),
        wall(j, uj, bj, 0, top),
        wall(j, uj, bj, _fenceHeightM, top),
        wall(i, ui, bi, _fenceHeightM, top),
        AppColors.replayWall,
      );
    }
  }

  // 출발·결승선: 출발점에서 길을 가로지르는 띠.
  final start = track.startIndex;
  final dir = center[track.wrap(start + 1)] - center[track.wrap(start - 1)];
  if (dir.distance > 0) {
    final half = dir / dir.distance * (_startLineDepthM / 2);
    final sl = circuit.leftPoints[start];
    final sr = circuit.rightPoints[start];
    final u = along[start];
    const d = _startLineDepthM / 2;
    _Vertex v(Offset p, double du, {required bool left}) => vertex(start, u + du, p, _edgeLineLiftM, left: left);
    layers[ReplaySurface.line]!.quad(
      v(sl - half, -d, left: true),
      v(sl + half, d, left: true),
      v(sr + half, d, left: false),
      v(sr - half, -d, left: false),
      AppColors.replayRoadEdge,
    );
  }

  // 출발 그리드 칸 하나: 앞 가로선 가운데 [bar], 진행 방향 [forward]. 앞 가로선과 뒤로 뻗은 옆 다리 두 개(ㄷ 모양).
  // 높이는 차를 올리는 노면 높이와 같은 방식으로 꼭짓점마다 잰다(오르내리는 곳에서 아스팔트 밑으로 묻히지 않게).
  void gridSlot(Offset bar, Offset forward) {
    final leftward = Offset(forward.dy, -forward.dx);
    _Vertex g(Offset p) => (x: p.dx, y: track.locate(p).elevation + _edgeLineLiftM, z: p.dy, u: 0, v: 0);
    void strip(Offset from, Offset to, double width) {
      final d = to - from;
      final side = Offset(-d.dy, d.dx) / d.distance * (width / 2);
      layers[ReplaySurface.line]!.quad(g(from + side), g(to + side), g(to - side), g(from - side), AppColors.replayRoadEdge);
    }

    const halfBar = _gridBarWidthM / 2;
    strip(bar - leftward * halfBar, bar + leftward * halfBar, _gridBarDepthM);
    for (final s in const [1.0, -1.0]) {
      final end = bar + leftward * (s * (halfBar - _gridLegWidthM / 2));
      strip(end, end - forward * _gridLegLengthM, _gridLegWidthM);
    }
  }

  if (grid != null && grid.isNotEmpty) {
    // 실제 출발 위치를 알면 차마다 그 자리에, 앞 가로선은 앞바퀴 바로 앞에.
    for (final slot in grid) {
      final forward = Offset(math.cos(slot.heading), math.sin(slot.heading));
      gridSlot(Offset(slot.x, slot.z) + forward * _gridBarAheadM, forward);
    }
  } else {
    // 모르면 출발선 뒤로 좌우 번갈아 일정한 간격으로.
    final lapLength = circuit.closed ? along[n - 1] + (center[0] - center[n - 1]).distance : along[n - 1];
    for (var k = 0; k < _gridSlots; k++) {
      final spot = _pointAlong(circuit, along, lapLength, along[start] - _gridFirstSlotM - k * _gridSlotGapM);
      if (spot == null) {
        break;
      }
      final (i: _, :at, :forward, :leftward, :halfWidth) = spot;
      gridSlot(at + leftward * (halfWidth * _gridSideRatio * (k.isEven ? 1 : -1)), forward);
    }
  }

  final lane = circuit.pitLane;
  const halfLane = kCircuitPitLaneWidthM / 2;
  final pitColor = Color.lerp(AppColors.replayAsphalt, AppColors.replayRoadEdge, _pitLaneLighten)!;
  final trackLengthM = circuit.closed ? along[n - 1] + (center[0] - center[n - 1]).distance : along[n - 1];
  var laneU = trackLengthM + _pitUvGapM;
  for (var i = 0; i + 1 < lane.length; i++) {
    final step = (lane[i + 1] - lane[i]).distance;
    _Vertex pit(int k, double u, double side) {
      final p = lane[k] + circuit.pitNormals[k] * side;
      return (x: p.dx, y: circuit.pitElevations[k] + _asphaltLiftM, z: p.dy, u: u, v: side);
    }

    layers[ReplaySurface.asphalt]!.quad(
      pit(i, laneU, halfLane),
      pit(i + 1, laneU + step, halfLane),
      pit(i + 1, laneU + step, -halfLane),
      pit(i, laneU, -halfLane),
      pitColor,
    );
    laneU += step;
  }

  _addTerrain(layers[ReplaySurface.ground]!, track, ground);

  // 넓은 바닥은 가장 낮은 꼭짓점 아래에 깐다 — 뱅크 안쪽 끝은 중심선보다 몇 m 낮을 수 있다(Zandvoort 마지막 코너).
  var lowest = double.infinity;
  for (final b in layers.values) {
    for (var k = 1; k < b.positions.length; k += 3) {
      lowest = math.min(lowest, b.positions[k]);
    }
  }
  return ReplayTrackMesh(
    layers: [
      for (final b in layers.values)
        if (b.positions.isNotEmpty) b.build(),
    ],
    groundColor: ground,
    minElevationM: lowest.isFinite ? lowest : 0,
    street: circuit.street,
    rubber: buildReplayRubberMap(track, rubberLines),
  );
}

/// 주행선들([lines], 월드 X·Z 점 목록)이 지나간 자리를 고무 자국 지도로 굽는다(순수 계산). 주행선이 없으면 null.
/// 선을 따라 [_rubberStepM]마다 점을 찍어 그 자리의 (중심선을 따라 잰 거리, 옆 거리) 칸 둘레에 번지게 올린다.
/// 코너일수록 진하고, 여러 선이 겹치는 곳은 더 짙어진다.
ReplayRubberMap? buildReplayRubberMap(ReplayTrack3d track, List<List<Offset>> lines) {
  final circuit = track.circuit;
  final center = circuit.center;
  final n = center.length;
  if (n < 2 || lines.every((line) => line.length < 2)) {
    return null;
  }
  final along = List<double>.filled(n, 0);
  for (var i = 1; i < n; i++) {
    along[i] = along[i - 1] + (center[i] - center[i - 1]).distance;
  }
  final lengthM = circuit.closed ? along[n - 1] + (center[0] - center[n - 1]).distance : along[n - 1];
  if (lengthM <= 0) {
    return null;
  }
  final width = math.min(_rubberMaxColumns, math.max(1, (lengthM / _rubberCellM).ceil()));
  const height = _rubberRows;
  const rowM = 2 * _rubberHalfWidthM / height;
  final amounts = Float32List(width * height);
  final reach = (3 * _rubberSigmaM / rowM).ceil();

  void stamp(Offset p) {
    final spot = track.locate(p);
    final i = spot.index;
    final ahead = center[track.wrap(i + 1)] - center[track.wrap(i - 1)];
    final off = p - center[i];
    final lateral = off.dx * spot.normal.dx + off.dy * spot.normal.dy;
    var u = along[i] + (ahead.distance == 0 ? 0 : (off.dx * ahead.dx + off.dy * ahead.dy) / ahead.distance);
    u = circuit.closed ? u % lengthM : u.clamp(0.0, lengthM);
    final column = math.min(width - 1, (u / lengthM * width).floor());
    final strength =
        _rubberStraight + (1 - _rubberStraight) * (circuit.curvatures[i].abs() / _rubberCornerCurvature).clamp(0.0, 1.0);
    final middle = ((lateral + _rubberHalfWidthM) / rowM).floor();
    for (var row = math.max(0, middle - reach); row <= math.min(height - 1, middle + reach); row++) {
      final d = (row + 0.5) * rowM - _rubberHalfWidthM - lateral;
      final weight = strength * math.exp(-d * d / (2 * _rubberSigmaM * _rubberSigmaM));
      // 길이 방향으로도 앞뒤 칸에 절반씩 번지게 해 칸 사이가 끊겨 보이지 않게 한다.
      for (final (dc, share) in const [(-1, 0.5), (0, 1.0), (1, 0.5)]) {
        final c = column + dc;
        final wrapped = circuit.closed ? (c % width + width) % width : c;
        if (wrapped >= 0 && wrapped < width) {
          amounts[row * width + wrapped] += weight * share;
        }
      }
    }
  }

  for (final line in lines) {
    for (var k = 0; k + 1 < line.length; k++) {
      final step = line[k + 1] - line[k];
      final pieces = math.max(1, (step.distance / _rubberStepM).ceil());
      for (var s = 0; s < pieces; s++) {
        stamp(line[k] + step * (s / pieces));
      }
    }
  }

  // 한 번 지나갈 때 한 칸에 쌓이는 양(진하기 1 기준) = 칸 길이 ÷ 찍는 간격 × 길이 방향 번짐 합(0.5 + 1 + 0.5).
  // 이 값으로 나눠 "지나간 횟수 × 진하기"로 맞춘 뒤 누른다.
  final perPass = (lengthM / width) / _rubberStepM * 2;
  final data = Uint8List(width * height);
  for (var k = 0; k < amounts.length; k++) {
    data[k] = ((1 - math.exp(-amounts[k] / perPass * _rubberSaturation)) * 255).round();
  }
  return ReplayRubberMap(data: data, width: width, height: height, lengthM: lengthM, halfWidthM: _rubberHalfWidthM);
}

/// [frame]의 차 뒷바퀴가 포장 밖을 달리면 그 노면 종류를 묶어 돌려준다(순수 계산):
/// (차의 +법선 쪽 바퀴 종류) + 3 × (반대쪽 바퀴 종류). 종류는 [kReplayDustGravel]·[kReplayDustGrass], 포장 위는 0.
/// 그려진 트랙으로 판단한다 — 도로·포장 런오프·연석 밖이면서 방호벽 안쪽이고 피트 레인이 아닌 곳. 시가지는 도로 밖도 포장이라 늘 0.
int replayDustCode(ReplayTrack3d track, ReplayFrame frame) {
  final circuit = track.circuit;
  if (circuit.street) {
    return 0;
  }
  final forward = Offset(math.cos(frame.heading), math.sin(frame.heading));
  final side = Offset(-forward.dy, forward.dx);

  int kindAt(Offset wheel) {
    final spot = track.locate(wheel);
    final i = spot.index;
    final off = wheel - circuit.center[i];
    final lateral = off.dx * spot.normal.dx + off.dy * spot.normal.dy;
    final left = lateral >= 0;
    final distance = lateral.abs();
    final road = left ? circuit.leftWidths[i] : circuit.rightWidths[i];
    final kerb = (left ? circuit.kerbLeft : circuit.kerbRight)[i] ? kCircuitKerbWidthM : 0.0;
    final paved = math.max(road, left ? circuit.runoffLeftM[i] : circuit.runoffRightM[i]) + kerb;
    final wall = road + (left ? track.wallLeftM[i] : track.wallRightM[i]);
    if (distance <= paved + _dustEdgeMarginM || distance > wall) {
      return kReplayDustNone;
    }
    for (final p in circuit.pitLane) {
      if ((p - wheel).distance <= _pitLaneReachM) {
        return kReplayDustNone;
      }
    }
    final gravelHere = track.gravelSide[i] != 0 && (track.gravelSide[i] > 0) == left;
    return gravelHere && distance <= road + kerb + kCircuitGravelWidthM ? kReplayDustGravel : kReplayDustGrass;
  }

  final rear = Offset(frame.x, frame.z) - forward * _rearWheelBackM;
  return kindAt(rear + side * _rearWheelSideM) + _dustBase * kindAt(rear - side * _rearWheelSideM);
}

/// 방호벽 바깥 지형: 트랙 둘레 [_terrainReachM]까지 [_terrainCellM] 격자를 깔고, 꼭짓점 높이를 가까운 중심선 높이의 거리 가중 평균으로 잡는다
/// (트랙 옆에서는 그 자리 트랙 높이, 멀어질수록 넓은 바닥 높이로 내려간다). 그래서 오르막·내리막 구간에서도 방호벽 밖 땅이 트랙과 같은
/// 높이로 이어지고, 트랙이 저 아래 평평한 바닥 위에 떠 보이지 않는다. 격자가 노면·잔디 면 위로 올라오지 않게, 중심선에서 방호벽까지와
/// 피트 레인 위의 표본마다 그 칸의 네 꼭짓점을 필요한 만큼 내린다(겹쳐 지나는 길에서는 낮은 길에 맞춰 내려가 높은 길 밑이 비어 보일 수 있다).
void _addTerrain(_LayerBuilder layer, ReplayTrack3d track, Color color) {
  final circuit = track.circuit;
  final center = circuit.center;
  final n = center.length;
  if (n < 2) {
    return;
  }
  var minX = double.infinity;
  var maxX = double.negativeInfinity;
  var minZ = double.infinity;
  var maxZ = double.negativeInfinity;
  var lowest = double.infinity;
  for (var i = 0; i < n; i++) {
    minX = math.min(minX, center[i].dx);
    maxX = math.max(maxX, center[i].dx);
    minZ = math.min(minZ, center[i].dy);
    maxZ = math.max(maxZ, center[i].dy);
    lowest = math.min(lowest, circuit.elevations[i]);
  }
  final base = lowest - _terrainBaseBelowM;
  final originX = minX - _terrainReachM;
  final originZ = minZ - _terrainReachM;
  final columns = ((maxX - minX + _terrainReachM * 2) / _terrainCellM).ceil();
  final rows = ((maxZ - minZ + _terrainReachM * 2) / _terrainCellM).ceil();
  final stride = columns + 1;

  // 꼭짓점 높이: 중심선 점(몇 칸마다 하나)의 높이를 거리로 가중 평균한다. 트랙에서 먼 꼭짓점은 쓰지 않는다(null).
  final anchors = [for (var i = 0; i < n; i += _terrainAnchorStride) i];
  const soft = _terrainSoftM * _terrainSoftM;
  final heights = List<double?>.filled(stride * (rows + 1), null);
  for (var r = 0; r <= rows; r++) {
    final z = originZ + r * _terrainCellM;
    for (var c = 0; c <= columns; c++) {
      final x = originX + c * _terrainCellM;
      var weightSum = 0.0;
      var heightSum = 0.0;
      var nearest = double.infinity;
      for (final i in anchors) {
        final dx = center[i].dx - x;
        final dz = center[i].dy - z;
        final d2 = dx * dx + dz * dz;
        if (d2 < nearest) {
          nearest = d2;
        }
        final w = 1 / ((d2 + soft) * (d2 + soft));
        weightSum += w;
        heightSum += w * circuit.elevations[i];
      }
      final distance = math.sqrt(nearest);
      if (distance > _terrainReachM) {
        continue;
      }
      // 멀어질수록 넓은 바닥 높이로(부드럽게) 내려간다.
      final t = ((distance - _terrainFadeStartM) / (_terrainReachM - _terrainFadeStartM)).clamp(0.0, 1.0);
      final fade = t * t * (3 - 2 * t);
      final near = heightSum / weightSum - _terrainBelowM;
      heights[r * stride + c] = near + (base - near) * fade;
    }
  }

  // 표본 [p](높이 [y])가 든 칸의 지형이 그 높이 − [_terrainBelowM]보다 위면 네 꼭짓점을 그만큼 내린다.
  // 칸은 대각선(왼쪽 아래 → 오른쪽 위)으로 나눈 두 삼각형이라 그 면에서 잰다(그리는 면과 같다).
  void press(Offset p, double y) {
    final fx = (p.dx - originX) / _terrainCellM;
    final fz = (p.dy - originZ) / _terrainCellM;
    final c = fx.floor();
    final r = fz.floor();
    if (c < 0 || r < 0 || c >= columns || r >= rows) {
      return;
    }
    final ia = r * stride + c;
    final ib = ia + 1;
    final ic = ia + stride + 1;
    final id = ia + stride;
    final a = heights[ia];
    final b = heights[ib];
    final cc = heights[ic];
    final d = heights[id];
    if (a == null || b == null || cc == null || d == null) {
      return;
    }
    final u = fx - c;
    final v = fz - r;
    final surface = u >= v ? a + (b - a) * u + (cc - b) * v : a + (cc - d) * u + (d - a) * v;
    final over = surface - (y - _terrainBelowM);
    if (over > 0) {
      heights[ia] = a - over;
      heights[ib] = b - over;
      heights[ic] = cc - over;
      heights[id] = d - over;
    }
  }

  for (var i = 0; i < n; i++) {
    for (final wall in [
      circuit.leftPoints[i] + track.outwardLeft[i] * track.wallLeftM[i],
      circuit.rightPoints[i] + track.outwardRight[i] * track.wallRightM[i],
    ]) {
      final steps = math.max(1, ((wall - center[i]).distance / _terrainSampleStepM).ceil());
      for (var s = 0; s <= steps; s++) {
        final p = Offset.lerp(center[i], wall, s / steps)!;
        press(p, circuit.heightAt(i, p));
      }
    }
  }
  final lane = circuit.pitLane;
  for (var k = 0; k < lane.length; k++) {
    for (final side in const [-kCircuitPitLaneWidthM / 2, 0.0, kCircuitPitLaneWidthM / 2]) {
      press(lane[k] + circuit.pitNormals[k] * side, circuit.pitElevations[k]);
    }
  }

  // 무늬 좌표는 월드 X·Z(m) — 잔디 무늬가 땅에 고정된다.
  _Vertex at(int c, int r, double y) {
    final x = originX + c * _terrainCellM;
    final z = originZ + r * _terrainCellM;
    return (x: x, y: y, z: z, u: x, v: z);
  }

  for (var r = 0; r < rows; r++) {
    for (var c = 0; c < columns; c++) {
      final a = heights[r * stride + c];
      final b = heights[r * stride + c + 1];
      final cc = heights[(r + 1) * stride + c + 1];
      final d = heights[(r + 1) * stride + c];
      if (a == null || b == null || cc == null || d == null) {
        continue;
      }
      layer.quad(at(c, r, a), at(c + 1, r, b), at(c + 1, r + 1, cc), at(c, r + 1, d), color);
    }
  }
}

/// 경과 시간 [elapsedMs]의 프레임 상태를 한 줄로 묶는다(순수 계산): 카메라 자세, 보이는 차 수, 차마다 자세·색·불투명도.
/// 카메라는 [cars] 첫 차를 [camera]로 따라간다.
Float32List packReplayFrame(ReplayTrack3d track, List<ReplaySceneCar> cars, ReplayCamera camera, double elapsedMs) {
  final pose = replayCameraPose(track, cars.first.car, camera, elapsedMs);
  final visible = [for (final c in cars) if (c.car.visibleAt(elapsedMs)) c];
  final out = Float32List(_headerFields + visible.length * kReplayFrameCarStride)
    ..[0] = pose.eye.x
    ..[1] = pose.eye.y
    ..[2] = pose.eye.z
    ..[3] = pose.target.x
    ..[4] = pose.target.y
    ..[5] = pose.target.z
    ..[6] = pose.fovRadians
    ..[7] = visible.length.toDouble();
  for (var k = 0; k < visible.length; k++) {
    final car = visible[k];
    final frame = car.car.frameAt(elapsedMs);
    final p = replayCarPose(track, frame);
    final tyre = car.tyre?.call(elapsedMs);
    final o = _headerFields + k * kReplayFrameCarStride;
    out
      ..[o] = p.origin.x
      ..[o + 1] = p.origin.y
      ..[o + 2] = p.origin.z
      ..[o + 3] = p.heading
      ..[o + 4] = p.pitch
      ..[o + 5] = car.color.r
      ..[o + 6] = car.color.g
      ..[o + 7] = car.color.b
      ..[o + 8] = car.opacity
      ..[o + 9] = frame.steer
      ..[o + 10] = frame.distanceM
      ..[o + 11] = tyre?.r ?? kReplayFrameNoTyre
      ..[o + 12] = tyre?.g ?? 0
      ..[o + 13] = tyre?.b ?? 0
      ..[o + 14] = p.roll
      ..[o + 15] = (car.drs?.call(elapsedMs) ?? false) ? 1 : 0
      ..[o + 16] = (frame.brake / _percentMax).clamp(0.0, 1.0)
      ..[o + 17] = frame.speedKph / _kphPerMps
      ..[o + 18] = replayDustCode(track, frame).toDouble();
  }
  return out;
}

/// 중심선을 따라 [distanceM] 지점(닫힌 서킷은 한 바퀴 [lapLength]로 감는다, 열린 길 밖이면 null):
/// 가장 가까운 앞쪽 점 번호, 위치, 진행 방향·왼쪽 단위 벡터, 그 자리 길 절반 폭.
({int i, Offset at, Offset forward, Offset leftward, double halfWidth})? _pointAlong(
  ReplayCircuit circuit,
  List<double> along,
  double lapLength,
  double distanceM,
) {
  final n = along.length;
  var d = distanceM;
  if (circuit.closed) {
    d %= lapLength;
  } else if (d < 0 || d > along[n - 1]) {
    return null;
  }
  var i = 0;
  while (i + 1 < n && along[i + 1] <= d) {
    i++;
  }
  final j = (i + 1) % n;
  final a = circuit.center[i];
  final step = circuit.center[j] - a;
  if (step.distance == 0) {
    return null;
  }
  final forward = step / step.distance;
  final at = a + forward * (d - along[i]);
  // 왼쪽 가장자리 쪽에서 진행 방향 성분을 뺀 단위 벡터.
  final toLeft = circuit.leftPoints[i] - a;
  final across = toLeft - forward * (toLeft.dx * forward.dx + toLeft.dy * forward.dy);
  if (across.distance == 0) {
    return null;
  }
  return (i: i, at: at, forward: forward, leftward: across / across.distance, halfWidth: toLeft.distance);
}
