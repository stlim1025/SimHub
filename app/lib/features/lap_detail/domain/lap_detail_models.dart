import 'dart:math' as math;

import '../../laps/domain/lap_models.dart';
import 'lap_compare.dart';

/// 트레이스 해상도의 최솟값(m). 서버 검증은 1~50m(docs/15 §5) — 0 이하가 오면 이 값으로 본다.
const int _minResolutionM = 1;

/// JSON 숫자(정수·실수 모두) → double. 없거나 숫자가 아니면 null.
double? _doubleOrNull(Object? value) => value is num ? value.toDouble() : null;

/// JSON 숫자 → int(실수는 버림). 없거나 숫자가 아니면 null.
int? _intOrNull(Object? value) => value is num ? value.toInt() : null;

Map<String, dynamic>? _mapOrNull(Object? value) => value is Map<String, dynamic> ? value : null;

String? _stringOrNull(Object? value) => value is String ? value : null;

/// 바퀴 4개 값(docs/15 §3.1 `WheelSet`). 바퀴마다 null일 수 있다.
class WheelValues {
  const WheelValues({this.frontLeft, this.frontRight, this.rearLeft, this.rearRight});

  final double? frontLeft;
  final double? frontRight;
  final double? rearLeft;
  final double? rearRight;

  /// FL · FR · RL · RR 순서.
  List<double?> get ordered => [frontLeft, frontRight, rearLeft, rearRight];

  static WheelValues? fromJsonOrNull(Object? json) {
    final map = _mapOrNull(json);
    if (map == null) {
      return null;
    }
    return WheelValues(
      frontLeft: _doubleOrNull(map['frontLeft']),
      frontRight: _doubleOrNull(map['frontRight']),
      rearLeft: _doubleOrNull(map['rearLeft']),
      rearRight: _doubleOrNull(map['rearRight']),
    );
  }
}

/// 랩 끝의 차량 스냅샷(docs/15 §3.2·§4.2 `car`). 모든 필드는 각각 null일 수 있다.
/// 컴파운드는 게임 원래 번호(F1: 보이는 16 Soft·17 Medium·18 Hard·7 Inter·8 Wet)다.
class CarSnapshot {
  const CarSnapshot({
    this.visualTyreCompound,
    this.actualTyreCompound,
    this.tyreAgeLaps,
    this.tyreWearStart,
    this.tyreWearEnd,
    this.tyreDamage,
    this.brakeDamage,
    this.frontLeftWingDamage,
    this.frontRightWingDamage,
    this.rearWingDamage,
    this.floorDamage,
    this.diffuserDamage,
    this.sidepodDamage,
    this.gearboxDamage,
    this.engineDamage,
    this.fuelStartKg,
    this.fuelEndKg,
    this.fuelRemainingLaps,
    this.ersStoreStartJ,
    this.ersStoreEndJ,
    this.ersDeployedJ,
    this.ersHarvestedJ,
    this.setup,
  });

  final int? visualTyreCompound;
  final int? actualTyreCompound;
  final int? tyreAgeLaps;

  /// 타이어 마모(%) — 랩 시작 값(없으면 null)과 끝 값.
  final WheelValues? tyreWearStart;
  final WheelValues? tyreWearEnd;

  /// 타이어·브레이크 손상(%).
  final WheelValues? tyreDamage;
  final WheelValues? brakeDamage;

  /// 차체 손상(%).
  final double? frontLeftWingDamage;
  final double? frontRightWingDamage;
  final double? rearWingDamage;
  final double? floorDamage;
  final double? diffuserDamage;
  final double? sidepodDamage;
  final double? gearboxDamage;
  final double? engineDamage;

  /// 연료(kg)와 남은 랩 수.
  final double? fuelStartKg;
  final double? fuelEndKg;
  final double? fuelRemainingLaps;

  /// ERS 저장량(J) 시작·끝과 이 랩의 배포·회수량(J).
  final double? ersStoreStartJ;
  final double? ersStoreEndJ;
  final double? ersDeployedJ;
  final double? ersHarvestedJ;

  /// 랩 끝 차량 셋업(`details.setup`, 키는 세션 셋업과 같다). 없으면 null.
  final Map<String, Object?>? setup;

  static CarSnapshot? fromJsonOrNull(Object? json) {
    final map = _mapOrNull(json);
    if (map == null) {
      return null;
    }
    return CarSnapshot(
      visualTyreCompound: _intOrNull(map['visualTyreCompound']),
      actualTyreCompound: _intOrNull(map['actualTyreCompound']),
      tyreAgeLaps: _intOrNull(map['tyreAgeLaps']),
      tyreWearStart: WheelValues.fromJsonOrNull(map['tyreWearStart']),
      tyreWearEnd: WheelValues.fromJsonOrNull(map['tyreWearEnd']),
      tyreDamage: WheelValues.fromJsonOrNull(map['tyreDamage']),
      brakeDamage: WheelValues.fromJsonOrNull(map['brakeDamage']),
      frontLeftWingDamage: _doubleOrNull(map['frontLeftWingDamage']),
      frontRightWingDamage: _doubleOrNull(map['frontRightWingDamage']),
      rearWingDamage: _doubleOrNull(map['rearWingDamage']),
      floorDamage: _doubleOrNull(map['floorDamage']),
      diffuserDamage: _doubleOrNull(map['diffuserDamage']),
      sidepodDamage: _doubleOrNull(map['sidepodDamage']),
      gearboxDamage: _doubleOrNull(map['gearboxDamage']),
      engineDamage: _doubleOrNull(map['engineDamage']),
      fuelStartKg: _doubleOrNull(map['fuelStartKg']),
      fuelEndKg: _doubleOrNull(map['fuelEndKg']),
      fuelRemainingLaps: _doubleOrNull(map['fuelRemainingLaps']),
      ersStoreStartJ: _doubleOrNull(map['ersStoreStartJ']),
      ersStoreEndJ: _doubleOrNull(map['ersStoreEndJ']),
      ersDeployedJ: _doubleOrNull(map['ersDeployedJ']),
      ersHarvestedJ: _doubleOrNull(map['ersHarvestedJ']),
      setup: _mapOrNull(_mapOrNull(map['details'])?['setup']),
    );
  }
}

/// 랩 끝의 날씨·기온(docs/15 §4.2 `conditions`).
class LapConditions {
  const LapConditions({this.weather, this.airTempC, this.trackTempC, this.rainForecastPercent});

  final String? weather;
  final double? airTempC;
  final double? trackTempC;
  final int? rainForecastPercent;

  static LapConditions? fromJsonOrNull(Object? json) {
    final map = _mapOrNull(json);
    if (map == null) {
      return null;
    }
    return LapConditions(
      weather: _stringOrNull(map['weather']),
      airTempC: _doubleOrNull(map['airTempC']),
      trackTempC: _doubleOrNull(map['trackTempC']),
      rainForecastPercent: _intOrNull(map['rainForecastPercent']),
    );
  }
}

/// 드라이버 어시스트(docs/15 §10, D-51 `assists`). 값은 서버 이름(`Off`·`Medium`·`On`·`Manual`·`CornersOnly` …), 모르면 null.
class LapAssists {
  const LapAssists({
    this.tractionControl,
    this.antiLockBrakes,
    this.steeringAssist,
    this.brakingAssist,
    this.gearbox,
    this.racingLine,
  });

  final String? tractionControl;
  final String? antiLockBrakes;
  final String? steeringAssist;
  final String? brakingAssist;
  final String? gearbox;
  final String? racingLine;

  /// 값이 하나도 없으면 null(영역을 숨긴다).
  static LapAssists? fromJsonOrNull(Object? json) {
    final map = _mapOrNull(json);
    if (map == null) {
      return null;
    }
    final assists = LapAssists(
      tractionControl: _stringOrNull(map['tractionControl']),
      antiLockBrakes: _stringOrNull(map['antiLockBrakes']),
      steeringAssist: _stringOrNull(map['steeringAssist']),
      brakingAssist: _stringOrNull(map['brakingAssist']),
      gearbox: _stringOrNull(map['gearbox']),
      racingLine: _stringOrNull(map['racingLine']),
    );
    final values = [
      assists.tractionControl,
      assists.antiLockBrakes,
      assists.steeringAssist,
      assists.brakingAssist,
      assists.gearbox,
      assists.racingLine,
    ];
    return values.every((v) => v == null) ? null : assists;
  }
}

/// 비교 대상이 없는 까닭(`comparisonUnavailable`, D-51).
enum ComparisonUnavailable {
  /// 고른 랩 ID가 없거나 남의 비공개 랩.
  notFound,

  /// 조건(필터 포함)에 맞는 최고 랩이 없음.
  noMatch;

  static ComparisonUnavailable? parse(Object? value) => values.where((v) => v.name == value).firstOrNull;
}

/// 비교 대상 랩(docs/15 §10, D-51). 기본은 같은 트랙·게임의 내 최고 유효 랩이며 이 랩 자신일 수도 있다.
/// 남의 랩이면 [isMine] = false, [displayName]은 랭킹과 같은 이름 규칙(이름 비공개 = 익명 드라이버).
class ComparisonLap {
  const ComparisonLap({
    required this.lapId,
    required this.lapTimeMs,
    required this.sectors,
    required this.setAt,
    required this.hasTrace,
    this.kind = LapCompareKind.best,
    this.isMine = true,
    this.displayName,
    this.team,
    this.sessionType,
    this.appliedFilters = const {},
    this.visualTyreCompound,
    this.tyreWearPercent,
  });

  final String lapId;
  final int lapTimeMs;
  final List<LapSector> sectors;
  final DateTime setAt;
  final bool hasTrace;
  final LapCompareKind kind;
  final bool isMine;
  final String? displayName;
  final LapTeam? team;
  final String? sessionType;

  /// 비교 랩이 끝날 때 끼고 있던 보이는 컴파운드(게임 원래 번호, [CarSnapshot.visualTyreCompound]와 같다). 모르면 null.
  final int? visualTyreCompound;

  /// 비교 랩이 끝날 때 네 바퀴 평균 타이어 마모(%). 모르면 null.
  final double? tyreWearPercent;

  /// 서버가 실제로 적용한 필터(이 랩의 값을 모르면 빠진다).
  final Set<LapCompareFilter> appliedFilters;

  /// 비교 대상은 덤이라, 필수 값(Id·랩타임·시각)이 빠지거나 형식이 틀리면 null(비교 없음)로 보고 랩 상세는 그대로 보인다.
  static ComparisonLap? fromJsonOrNull(Object? json) {
    final map = _mapOrNull(json);
    final lapId = map?['lapId'];
    final lapTimeMs = _intOrNull(map?['lapTimeMs']);
    final setAt = DateTime.tryParse(_stringOrNull(map?['setAt']) ?? '');
    if (map == null || lapId is! String || lapTimeMs == null || setAt == null) {
      return null;
    }
    final rawSectors = map['sectors'];
    final rawFilters = map['appliedFilters'];
    return ComparisonLap(
      lapId: lapId,
      lapTimeMs: lapTimeMs,
      sectors: [
        if (rawSectors is List)
          for (final sector in rawSectors) ?_sectorOrNull(sector),
      ],
      setAt: setAt,
      hasTrace: map['hasTrace'] == true,
      kind: LapCompareKind.parse(_stringOrNull(map['kind'])),
      // 모르면 내 랩으로 본다(옛 서버 = 내 최고 랩만 비교).
      isMine: map['isMine'] != false,
      displayName: _stringOrNull(map['displayName']),
      team: LapTeam.fromJsonOrNull(map['team']),
      sessionType: _stringOrNull(map['sessionType']),
      visualTyreCompound: _intOrNull(map['visualTyreCompound']),
      tyreWearPercent: _doubleOrNull(map['tyreWearPercent']),
      appliedFilters: {
        if (rawFilters is List)
          for (final filter in rawFilters) ?LapCompareFilter.parse(filter),
      },
    );
  }

  static LapSector? _sectorOrNull(Object? json) {
    final map = _mapOrNull(json);
    final number = _intOrNull(map?['sectorNumber']);
    final time = _intOrNull(map?['sectorTimeMs']);
    return number == null || time == null ? null : LapSector(sectorNumber: number, sectorTimeMs: time);
  }
}

/// `GET /me/laps/{lapId}` 응답(docs/15 §4.2 LapDetailResponse).
class LapDetail {
  const LapDetail({
    required this.lap,
    required this.trackId,
    this.countryCode,
    this.sessionId,
    this.car,
    this.conditions,
    this.assists,
    this.comparison,
    this.comparisonUnavailable,
  });

  final Lap lap;
  final String trackId;
  final String? countryCode;

  /// 같은 SessionKey의 내 세션. 없으면 null.
  final String? sessionId;

  /// 차량 스냅샷. 옛 Agent로 기록한 랩이면 null.
  final CarSnapshot? car;
  final LapConditions? conditions;

  /// 드라이버 어시스트. 모르면 null(D-51).
  final LapAssists? assists;

  /// 고른 비교 대상. 없으면 null — 까닭은 [comparisonUnavailable](비교 안 함이면 둘 다 null).
  final ComparisonLap? comparison;
  final ComparisonUnavailable? comparisonUnavailable;

  /// 비교 대상이 곧 이 랩인지(내 최고 랩·리더보드 최고 랩이 이 랩일 때).
  bool get comparesWithItself => comparison?.lapId == lap.lapId;

  factory LapDetail.fromJson(Map<String, dynamic> json) => LapDetail(
        lap: Lap.fromJson(json['lap'] as Map<String, dynamic>),
        trackId: json['trackId'] as String,
        countryCode: json['countryCode'] as String?,
        sessionId: json['sessionId'] as String?,
        car: CarSnapshot.fromJsonOrNull(json['car']),
        conditions: LapConditions.fromJsonOrNull(json['conditions']),
        assists: LapAssists.fromJsonOrNull(json['assists']),
        comparison: ComparisonLap.fromJsonOrNull(json['comparison']),
        comparisonUnavailable: ComparisonUnavailable.parse(json['comparisonUnavailable']),
      );
}

/// 트레이스 extra 채널(D-49) 중 플레이어 차 월드 위치(m, 소수 첫째 자리). 이름은 `shared/telemetry/f1_25_udp_spec.md` §6 카탈로그.
const String kWorldPosXChannel = 'worldPosX';
const String kWorldPosZChannel = 'worldPosZ';

/// extra 채널: 플레이어 차 월드 높이(m) — 3D 시점의 높낮이.
const String kWorldPosYChannel = 'worldPosY';

/// extra 채널: ERS 배터리 잔량(J)·이번 랩 누적 배포량(J).
const String kErsStoreChannel = 'ersStoreEnergy';
const String kErsDeployedChannel = 'ersDeployedThisLap';

/// extra 채널: 게임 ERS 배포 모드(0 None·1 Medium(Normal)·2 Hotlap·3 Overtake).
const String kErsDeployModeChannel = 'ersDeployMode';

/// extra 채널: 바퀴별 노면 종류(FL·FR·RL·RR). 값 1 = 연석(Rumble) — `shared/telemetry/f1_25_udp_spec.md`.
const List<String> kSurfaceTypeChannels = ['surfaceTypeFL', 'surfaceTypeFR', 'surfaceTypeRL', 'surfaceTypeRR'];

/// extra 채널: DRS가 켜져 있는지(0/1) — `shared/telemetry/f1_25_udp_spec.md` §6. 이 값 이상이면 열린 것으로 본다.
const String kDrsChannel = 'drs';
const double _drsOnThreshold = 0.5;
const int kSurfaceRumble = 1;

/// 랩 시간 순서를 깨는 표본 번호(오름차순): 마지막 정상 표본보다 시간이 줄었거나(예: 0으로 떨어짐),
/// 다음 표본보다 시간이 커서 혼자 튀어 오른 표본. 게임이 가끔 다른 순간의 값이 섞인 표본을 보내는데,
/// 그대로 그리면 Delta·속도 그래프에 가짜 급락이 생긴다(순수 함수).
List<int> brokenSampleIndices(List<int> timeMs) {
  final broken = <int>[];
  int? lastGood;
  for (var i = 0; i < timeMs.length; i++) {
    final time = timeMs[i];
    final wentBackwards = lastGood != null && time < timeMs[lastGood];
    final jumpedAhead = i + 1 < timeMs.length &&
        time > timeMs[i + 1] &&
        (lastGood == null || timeMs[lastGood] <= timeMs[i + 1]);
    if (wentBackwards || jumpedAhead) {
      broken.add(i);
    } else {
      lastGood = i;
    }
  }
  return broken;
}

/// 1랩 텔레메트리 트레이스(docs/15 §3.3·§4.2, D-45). 표본 i의 랩 거리 = i × [resolutionM].
/// 채널 길이가 다르면 가장 짧은 길이로 자르고, 빠진 채널이 있으면 빈 트레이스로 본다.
/// 월드 위치([worldPosX]·[worldPosZ])는 extra 채널에서 읽고, 없거나 길이가 7채널과 다르면 둘 다 빈 목록이다(트랙 모양을 그리지 않는다).
/// 랩 시간 순서를 깨는 표본([brokenSampleIndices])은 모든 채널을 앞뒤 정상 표본으로 메운다.
class LapTrace {
  const LapTrace({
    required this.lapId,
    required this.resolutionM,
    required this.timeMs,
    required this.speedKph,
    required this.throttle,
    required this.brake,
    required this.steer,
    required this.gear,
    required this.rpm,
    this.worldPosX = const [],
    this.worldPosZ = const [],
    this.worldPosY = const [],
    this.ersStoreJ = const [],
    this.ersDeployedJ = const [],
    this.ersDeployMode = const [],
    this.kerbContact = const [],
    this.kerbContactLeft = const [],
    this.kerbContactRight = const [],
    this.drsOpen = const [],
  });

  final String lapId;
  final int resolutionM;

  /// 랩 시작부터 ms.
  final List<int> timeMs;
  final List<int> speedKph;

  /// 0~100.
  final List<int> throttle;

  /// 0~100.
  final List<int> brake;

  /// −100~100.
  final List<int> steer;

  /// −1(R)~8, 0 = N.
  final List<int> gear;
  final List<int> rpm;

  /// 표본마다 플레이어 차 월드 X(m). 없으면 빈 목록.
  final List<double> worldPosX;

  /// 표본마다 플레이어 차 월드 Z(m). 없으면 빈 목록.
  final List<double> worldPosZ;

  /// 표본마다 플레이어 차 월드 높이(m). 없거나 길이가 다르면 빈 목록.
  final List<double> worldPosY;

  int get length => timeMs.length;

  /// 표본마다 월드 위치가 있는지(트랙 모양을 그릴 수 있는지).
  bool get hasPositions => length > 0 && worldPosX.length == length && worldPosZ.length == length;

  /// 표본마다 높이가 있는지(3D 시점의 높낮이).
  bool get hasElevation => hasPositions && worldPosY.length == length;

  /// ERS 배터리 잔량(J)·이번 랩 누적 배포량(J) — extra 채널, 없거나 길이가 다르면 빈 목록.
  final List<double> ersStoreJ;
  final List<double> ersDeployedJ;

  /// ERS 두 채널이 모두 있는지(고스트 재생 HUD의 배터리 표시).
  bool get hasErs => length > 0 && ersStoreJ.length == length && ersDeployedJ.length == length;

  /// 표본마다 ERS 배포 모드([kErsDeployModeChannel] 값) — 없거나 길이가 다르면 빈 목록.
  final List<int> ersDeployMode;

  bool get hasErsDeployMode => length > 0 && ersDeployMode.length == length;

  /// 표본마다 바퀴 하나라도 연석 위에 있었는지(노면 채널). 채널이 없거나 길이가 다르면 빈 목록.
  final List<bool> kerbContact;

  bool get hasKerbContact => length > 0 && kerbContact.length == length;

  /// 표본마다 운전자 기준 왼쪽 바퀴(FL·RL)·오른쪽 바퀴(FR·RR)가 연석 위에 있었는지. 채널이 없거나 길이가 다르면 빈 목록.
  final List<bool> kerbContactLeft;
  final List<bool> kerbContactRight;

  /// 연석을 어느 쪽 바퀴로 밟았는지까지 아는지(다시보기가 연석을 그 쪽 도로 끝에 그린다).
  bool get hasKerbSides => length > 0 && kerbContactLeft.length == length && kerbContactRight.length == length;

  /// 표본마다 DRS(뒷날개 플랩)가 열려 있었는지(extra `drs` 채널). 기록이 없으면 비어 있다.
  final List<bool> drsOpen;

  bool get hasDrs => length > 0 && drsOpen.length == length;

  bool get isEmpty => length == 0;

  /// 표본 [index]의 랩 거리(m).
  double distanceAt(int index) => (index * resolutionM).toDouble();

  /// 마지막 표본의 거리(m). 빈 트레이스면 0.
  double get lengthM => isEmpty ? 0 : distanceAt(length - 1);

  factory LapTrace.fromJson(Map<String, dynamic> json) {
    const channels = ['timeMs', 'speedKph', 'throttle', 'brake', 'steer', 'gear', 'rpm'];
    final raw = [for (final name in channels) json[name]];
    // 빠진 채널이나 숫자가 아닌 표본이 하나라도 있으면 그 채널을 빈 것으로 본다 → 트레이스 전체가 빈 것이 된다
    // (0으로 채우면 속도·Delta에 가짜 급락이 그려진다).
    final lists = [
      for (final value in raw)
        if (value is List && value.every((e) => e is num)) [for (final e in value) (e as num).toInt()] else <int>[],
    ];
    final length = lists.map((l) => l.length).reduce(math.min);
    // 랩 시간 순서를 깨는 표본(다른 순간의 값이 섞여 들어온 표본)은 모든 채널을 앞뒤 정상 표본으로 메운다.
    final broken = brokenSampleIndices(lists[0].take(length).toList()).toSet();
    List<int> channel(int i, {bool discrete = false}) => List.unmodifiable(
          _repairSamples([for (final v in lists[i].take(length)) v.toDouble()], broken, discrete: discrete)
              .map((v) => v.round()),
        );
    final extra = _mapOrNull(json['extra']);
    List<double> extraChannel(String name, {bool discrete = false}) =>
        List.unmodifiable(_repairSamples(_positionChannel(extra?[name], length), broken, discrete: discrete));
    final posX = extraChannel(kWorldPosXChannel);
    final posZ = extraChannel(kWorldPosZChannel);
    final hasBoth = posX.isNotEmpty && posZ.isNotEmpty;
    final wheels = [for (final name in kSurfaceTypeChannels) extraChannel(name, discrete: true)];
    return LapTrace(
      lapId: json['lapId'] as String,
      resolutionM: math.max(_minResolutionM, _intOrNull(json['resolutionM']) ?? _minResolutionM),
      timeMs: channel(0),
      speedKph: channel(1),
      throttle: channel(2),
      brake: channel(3),
      steer: channel(4),
      gear: channel(5, discrete: true),
      rpm: channel(6),
      worldPosX: hasBoth ? posX : const [],
      worldPosZ: hasBoth ? posZ : const [],
      worldPosY: hasBoth ? extraChannel(kWorldPosYChannel) : const [],
      ersStoreJ: extraChannel(kErsStoreChannel),
      ersDeployedJ: extraChannel(kErsDeployedChannel),
      ersDeployMode: List.unmodifiable(extraChannel(kErsDeployModeChannel, discrete: true).map((v) => v.round())),
      kerbContact: _kerbContact(wheels, length),
      kerbContactLeft: _kerbContact(wheels, length, only: _leftWheels),
      kerbContactRight: _kerbContact(wheels, length, only: _rightWheels),
      drsOpen: List.unmodifiable(extraChannel(kDrsChannel, discrete: true).map((v) => v >= _drsOnThreshold)),
    );
  }

  /// [broken] 표본을 앞뒤 정상 표본 사이의 거리 비율로 메운다. [discrete](기어·모드·노면)면 앞 정상 표본 값을 쓴다.
  /// 한쪽에만 정상 표본이 있으면 그 값을, 빈 채널은 그대로 둔다(순수 함수).
  static List<double> _repairSamples(List<double> values, Set<int> broken, {bool discrete = false}) {
    if (broken.isEmpty || values.isEmpty) {
      return values;
    }
    final repaired = [...values];
    for (final i in broken) {
      var before = i - 1;
      while (before >= 0 && broken.contains(before)) {
        before--;
      }
      var after = i + 1;
      while (after < values.length && broken.contains(after)) {
        after++;
      }
      final hasBefore = before >= 0;
      final hasAfter = after < values.length;
      if (!hasBefore && !hasAfter) {
        continue;
      }
      if (discrete || !hasBefore || !hasAfter) {
        repaired[i] = values[hasBefore ? before : after];
        continue;
      }
      final fraction = (i - before) / (after - before);
      repaired[i] = values[before] + (values[after] - values[before]) * fraction;
    }
    return repaired;
  }

  /// [kSurfaceTypeChannels] 순서(FL·FR·RL·RR)에서 왼쪽·오른쪽 바퀴 자리.
  static const List<int> _leftWheels = [0, 2];
  static const List<int> _rightWheels = [1, 3];

  /// 네 바퀴 노면 채널 → 표본마다 연석을 밟았는지([only]를 주면 그 자리 바퀴만 본다). 채널 하나라도 없거나 길이가 다르면 빈 목록.
  static List<bool> _kerbContact(List<List<double>> wheels, int length, {List<int>? only}) {
    if (length == 0 || wheels.any((w) => w.isEmpty)) {
      return const [];
    }
    final watched = only == null ? wheels : [for (final w in only) wheels[w]];
    return List.unmodifiable([
      for (var i = 0; i < length; i++) watched.any((w) => w[i].round() == kSurfaceRumble),
    ]);
  }

  /// extra 위치 채널 → 실수 목록. 숫자가 아닌 표본이 있거나 길이가 [length]와 다르면 빈 목록.
  static List<double> _positionChannel(Object? raw, int length) {
    if (raw is! List || raw.length != length || !raw.every((e) => e is num)) {
      return const [];
    }
    return List.unmodifiable([for (final e in raw) (e as num).toDouble()]);
  }
}
