import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'ghost_replay_3d_painter.dart';
import 'replay_three_scene.dart';

/// 웹에서는 3D 시점을 three.js로 그린다. 앱 주소에 `?replay3d=canvas`가 있으면 예전 캔버스 그림을 쓴다(비교·문제 확인용).
const String _flagParameter = 'replay3d';
const String _canvasValue = 'canvas';

/// three.js 그림 모듈(앱 web 폴더, main.dart.js 기준 상대 경로). 프레임 상태 칸 수를 주소에 붙여, 칸 배치가 바뀌면
/// 브라우저에 남은 예전 모듈 대신 새 모듈을 받는다(예전 모듈이 새 프레임을 다른 칸 수로 읽으면 차가 엉뚱한 곳에 그려진다).
const String _modulePath = './replay3d/replay3d.js?stride=$kReplayFrameCarStride';
const String _containerTag = 'div';
const String _fill = '100%';

/// 그림 요소는 포인터를 받지 않는다 — 클릭(재생·일시정지)은 Flutter가 받는다.
const String _noPointerEvents = 'none';

bool get replayThreeEnabled => Uri.base.queryParameters[_flagParameter] != _canvasValue;

extension type _SceneModule(JSObject _) implements JSObject {
  external _SceneHandle createReplayScene(web.HTMLElement container);
}

extension type _SceneHandle(JSObject _) implements JSObject {
  external bool get ok;
  /// 면 종류별 층(종류 번호·위치·무늬 좌표·색을 같은 순서의 배열로), 넓은 바닥 색, 가장 낮은 노면 높이, 시가지인지,
  /// 고무 자국 지도(한 칸 1바이트 격자와 가로·세로 칸 수, 가로가 덮는 트랙 길이·세로가 덮는 좌우 폭 절반 — 없으면 빈 배열).
  external void setTrack(
    JSArray<JSNumber> surfaces,
    JSArray<JSFloat32Array> positions,
    JSArray<JSFloat32Array> uvs,
    JSArray<JSFloat32Array> colors,
    JSArray<JSNumber> groundRgb,
    double minElevation,
    bool street,
    JSUint8Array rubber,
    int rubberWidth,
    int rubberHeight,
    double rubberLengthM,
    double rubberHalfWidthM,
  );
  external void render(JSFloat32Array state);
  external void dispose();
}

/// 모듈은 한 번만 불러온다(다시보기를 처음 열 때).
Future<_SceneModule>? _module;

Future<_SceneModule> _loadModule() =>
    _module ??= importModule(_modulePath.toJS).toDart.then((module) => module as _SceneModule);

/// three.js(WebGL) 다시보기: [track] 메시를 한 번 넘기고, [time]이 바뀔 때마다 [cars](첫 차를 [camera]로 따라간다)의
/// 프레임 상태를 넘겨 그린다. 모듈을 불러오는 동안은 비워 두고(캔버스 그림이 먼저 떴다가 바뀌지 않게), WebGL을 못 쓰면 [fallback](캔버스 그림)을 그린다.
class ReplayThreeView extends StatefulWidget {
  const ReplayThreeView({
    super.key,
    required this.track,
    required this.cars,
    required this.camera,
    required this.time,
    required this.fallback,
    this.overlay,
    this.grid,
    this.rubberLines = const [],
  });

  final ReplayTrack3d track;

  /// 아스팔트에 고무 자국으로 구울 주행선들(월드 X·Z). 트랙 메시를 보낼 때 한 번 읽는다 — [track]이 바뀔 때 함께 바꾼다.
  final List<List<Offset>> rubberLines;

  /// 실제 출발 그리드 칸(모르면 null — 출발선 뒤로 일정한 간격으로 그린다).
  final List<ReplayGridSlot>? grid;
  final List<ReplaySceneCar> cars;
  final ReplayCamera camera;
  final ValueListenable<double> time;
  final Widget fallback;

  /// three.js 그림 위에 얹는 위젯(이름표 등). 대체 그림을 쓸 때는 얹지 않는다(대체 그림이 직접 그린다).
  final Widget? overlay;

  @override
  State<ReplayThreeView> createState() => _ReplayThreeViewState();
}

class _ReplayThreeViewState extends State<ReplayThreeView> {
  _SceneHandle? _scene;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    widget.time.addListener(_render);
  }

  @override
  void didUpdateWidget(ReplayThreeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.time, widget.time)) {
      oldWidget.time.removeListener(_render);
      widget.time.addListener(_render);
    }
    if (!identical(oldWidget.track, widget.track) || !identical(oldWidget.grid, widget.grid)) {
      _sendTrack();
    }
    _render();
  }

  @override
  void dispose() {
    widget.time.removeListener(_render);
    _scene?.dispose();
    super.dispose();
  }

  Future<void> _onElementCreated(Object element) async {
    final container = element as web.HTMLElement;
    container.style
      ..width = _fill
      ..height = _fill
      ..pointerEvents = _noPointerEvents;
    try {
      final module = await _loadModule();
      if (!mounted) {
        return;
      }
      final scene = module.createReplayScene(container);
      if (!scene.ok) {
        setState(() => _failed = true);
        return;
      }
      setState(() => _scene = scene);
      _sendTrack();
      _render();
    } catch (error) {
      debugPrint('replay3d: failed to load ($error)');
      if (mounted) {
        setState(() => _failed = true);
      }
    }
  }

  void _sendTrack() {
    final scene = _scene;
    if (scene == null) {
      return;
    }
    final mesh = buildReplayTrackMesh(widget.track, grid: widget.grid, rubberLines: widget.rubberLines);
    final ground = mesh.groundColor;
    final rubber = mesh.rubber;
    scene.setTrack(
      [for (final l in mesh.layers) l.surface.index.toJS].toJS,
      [for (final l in mesh.layers) l.positions.toJS].toJS,
      [for (final l in mesh.layers) l.uvs.toJS].toJS,
      [for (final l in mesh.layers) l.colors.toJS].toJS,
      [ground.r.toJS, ground.g.toJS, ground.b.toJS].toJS,
      mesh.minElevationM,
      mesh.street,
      (rubber?.data ?? Uint8List(0)).toJS,
      rubber?.width ?? 0,
      rubber?.height ?? 0,
      rubber?.lengthM ?? 0,
      rubber?.halfWidthM ?? 0,
    );
  }

  void _render() {
    _scene?.render(packReplayFrame(widget.track, widget.cars, widget.camera, widget.time.value).toJS);
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return widget.fallback;
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        HtmlElementView.fromTagName(tagName: _containerTag, onElementCreated: _onElementCreated),
        if (_scene != null && widget.overlay != null) widget.overlay!,
      ],
    );
  }
}
