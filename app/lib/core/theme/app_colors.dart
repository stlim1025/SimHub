import 'package:flutter/painting.dart';

/// 앱 전체 색 토큰(docs/11 §7.1, 밝은 테마·팀 색은 docs/14 §7). Cockpit HUD: 거의 검은 차체 배경 + 앰버 강조색(SF1000 핸들 화면).
/// 위젯은 색 리터럴을 직접 쓰지 않고 이 토큰만 참조한다. 배경·표면·테두리·글자처럼 테마마다 다른 색은
/// 위젯이 [AppPalette](`context.palette`)로 읽는다 — 아래 이름 없는 토큰은 어두운 테마 값, `light*`는 밝은 테마 값이다.
class AppColors {
  const AppColors._();

  static const Color background = Color(0xFF0B0C0E);
  static const Color surface = Color(0xFF15171B);
  static const Color border = Color(0xFF26292F);
  static const Color accent = Color(0xFFFFB400);
  static const Color textPrimary = Color(0xFFECEDEF);
  static const Color textMuted = Color(0xFF8C929C);

  /// 입력칸·선택 상자·체크 버튼처럼 테두리로 알아보는 컨트롤의 테두리. 표면 대비 3:1 이상(`border`는 구분선용이라 더 옅다).
  static const Color controlBorder = Color(0xFF6B7280);
  static const Color lightControlBorder = Color(0xFF7C7E76);

  /// 밝은 테마의 배경·표면·테두리·글자(docs/14 §7). 강조색은 두 테마가 같다.
  static const Color lightBackground = Color(0xFFEDEDEA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFD7D8D3);
  static const Color lightTextPrimary = Color(0xFF121316);
  static const Color lightTextMuted = Color(0xFF4F545C);

  /// 밝은 표면 위 상태·시상대 글자색. 흰 표면 대비 약 4.5:1 이상(어두운 테마는 아래 `danger`·`success`·`podium*`을 그대로 쓴다).
  static const Color lightDanger = Color(0xFFB91C1C);
  static const Color lightSuccess = Color(0xFF0F6E33);
  static const Color lightPodiumGold = Color(0xFF8A6500);
  static const Color lightPodiumSilver = Color(0xFF5B6472);
  static const Color lightPodiumBronze = Color(0xFF8C4A12);

  /// 강조색(앰버) 위에 올리는 글자색.
  static const Color onAccent = Color(0xFF0B0C0E);

  /// 정상·실시간 연결 표시.
  static const Color success = Color(0xFF22E06B);

  /// 오류·무효 표시.
  static const Color danger = Color(0xFFFF5A4F);

  /// 시상대 1·2·3위(docs/12 §8.5).
  static const Color podiumGold = Color(0xFFF5C542);
  static const Color podiumSilver = Color(0xFFC0C7D1);
  static const Color podiumBronze = Color(0xFFCD7F32);

  /// 결과·순위 표에서 내 행의 배경(`accent`를 약 14% 투명도로).
  static const Color playerRow = Color(0x24FFB400);

  /// 고른 칸의 배경(`accent` 약 14%): 버튼 묶음·체크 버튼·분할 버튼 공통.
  static const Color selectedFill = Color(0x24FFB400);

  /// 세션 최고 랩. 중계 화면의 보라(전체 최고) — `accent` 앰버와 뚜렷이 구분된다. 밝은 표면에서는 대비 4.5:1 이상인 진한 보라.
  static const Color fastestLap = Color(0xFFB26BFF);
  static const Color lightFastestLap = Color(0xFF8A3FE0);

  /// 타이어 컴파운드(visualCompound).
  static const Color tyreSoft = Color(0xFFEF4444);
  static const Color tyreMedium = Color(0xFFFACC15);
  static const Color tyreHard = Color(0xFFF3F4F6);
  static const Color tyreIntermediate = Color(0xFF22C55E);
  static const Color tyreWet = Color(0xFF3B82F6);

  /// 프로필 사진 팀 원(docs/14 §4). 값은 백엔드 `TeamCatalog`(D-33)의 팀 색과 같다. 실제 팀 로고는 쓰지 않는다.
  static const Color teamMercedes = Color(0xFF27F4D2);
  static const Color teamFerrari = Color(0xFFE8002D);
  static const Color teamRedBull = Color(0xFF3671C6);
  static const Color teamMcLaren = Color(0xFFFF8000);
  static const Color teamAstonMartin = Color(0xFF229971);
  static const Color teamAlpine = Color(0xFFFF87BC);
  static const Color teamWilliams = Color(0xFF64C4FF);
  static const Color teamRacingBulls = Color(0xFF6692FF);
  static const Color teamSauber = Color(0xFF52E252);
  static const Color teamAudi = Color(0xFFBB0A30);
  static const Color teamCadillac = Color(0xFF1F1F1F);
  static const Color teamHaas = Color(0xFFB6BABD);

  /// 밝은 팀 색 원 위의 코드 글자색(대비 확보용 진한 남색).
  static const Color onTeamLight = Color(0xFF111827);

  /// 촘촘한 표(F1Laps 배치, docs/15 §2)의 머리줄 배경 — 표면보다 살짝 어둡다.
  static const Color tableHeader = Color(0xFF1B1E23);
  static const Color lightTableHeader = Color(0xFFF2F2EF);

  /// 눌러서 여는 값(랩타임)의 글자. `accent` 앰버 계열로 표면 대비 4.5:1 이상(어두운 표면은 앰버 그대로, 흰 표면은 진한 호박색).
  static const Color link = Color(0xFFFFB400);
  static const Color lightLink = Color(0xFF8A5A00);

  /// 표 행에 마우스를 올렸을 때의 배경(`accent` 약 8%).
  static const Color rowHover = Color(0x14FFB400);

  /// 실시간으로 막 들어온 랩 행의 강조 시작색(`accent` 약 30%, D-50). 몇 초에 걸쳐 투명해진다.
  static const Color freshRow = Color(0x4DFFB400);

  /// 텔레메트리 비교 랩(내 최고 랩) 선 — 시안. 이 랩은 `accent`(앰버).
  static const Color comparisonLap = Color(0xFF27C3F2);
  static const Color lightComparisonLap = Color(0xFF0A7FA6);

  /// 타이어 마모 단계(docs/15 §2.3: 25% 미만 · 50% 미만 · 75% 미만 · 그 이상). 차 그림의 바퀴·앞날개를 칠한다(두 테마 공통).
  static const Color wearLow = Color(0xFF22C55E);
  static const Color wearMedium = Color(0xFFFACC15);
  static const Color wearHigh = Color(0xFFF97316);
  static const Color wearCritical = Color(0xFFEF4444);

  /// 트랙 지도 섹터 색(F1 공식 트랙 지도처럼 S1 빨강 · S2 노랑 · S3 파랑, 두 테마 공통).
  static const Color trackSector1 = Color(0xFFEF3B5C);
  static const Color trackSector2 = Color(0xFFFACC15);
  static const Color trackSector3 = Color(0xFF3B9BEF);

  /// 트랙 지도 바깥 테두리(굵은 어두운 선, 두 테마 공통).
  static const Color trackOutline = Color(0xFF0B0D12);

  /// 트랙 지도 위치 점: 검은 고리 + 흰 가운데(두 테마 공통).
  static const Color trackDotRing = Color(0xFF000000);
  static const Color trackDotCenter = Color(0xFFFFFFFF);

  /// 고스트 재생 화면(두 테마 공통, 늘 어두운 서킷): 바깥 잔디·런오프, 아스팔트, 흰 가장자리 선.
  static const Color replayGrass = Color(0xFF16231B);
  static const Color replayAsphalt = Color(0xFF3A3D45);
  static const Color replayRoadEdge = Color(0xFFF3F4F6);

  /// 고스트 재생 차 그림의 바퀴·조종석·서스펜션(팀 색 몸체 위에서 또렷하게).
  static const Color replayCarDark = Color(0xFF0B0D12);

  /// 고스트 재생 계기판 글자.
  static const Color replayHudText = Color(0xFFF3F4F6);
  static const Color replayHudMuted = Color(0xFFB4BAC6);

  /// 고스트 재생 서킷의 코너 바깥 그래블(자갈)·연석 빨강(흰 칸은 [replayRoadEdge]).
  static const Color replayGravel = Color(0xFF8C7B5A);
  static const Color replayKerbRed = Color(0xFFD62828);

  /// 고스트 재생 HUD의 ERS 배터리 잔량 막대(노랑)·사용 출력 막대(파랑, 충전은 [replayThrottle] 초록).
  static const Color replayBattery = Color(0xFFFACC15);
  static const Color replayDeploy = Color(0xFF60A5FA);


  /// 구간 비교 색(중계 화면처럼 앞서면 초록, 뒤지면 노랑)·스로틀(초록)·브레이크(빨강).
  static const Color replayFaster = Color(0xFF2BD66B);
  static const Color replaySlower = Color(0xFFFFD12E);
  static const Color replayThrottle = Color(0xFF2BD66B);
  static const Color replayBrake = Color(0xFFFF3B3B);

  /// 텔레메트리 그래프의 재생 위치 막대(자홍 — 이 랩 앰버·비교 랩 시안 선과 헷갈리지 않게, 두 테마 공통).
  static const Color telemetryPlayhead = Color(0xFFFF3D9A);

  /// 고스트 재생 3D 시점: 하늘(위·지평선 — 먼 곳 안개 색), 잔디, 낮은 방호벽.
  static const Color replaySkyTop = Color(0xFF3D6FA8);
  static const Color replaySkyHorizon = Color(0xFFB9CCDD);
  static const Color replayGrass3d = Color(0xFF3F7A3A);
  static const Color replayWall = Color(0xFFC9CDD4);

  /// 고스트 재생 3D 시가지 서킷의 도로 밖 바닥(보도·건물 바닥 회색).
  static const Color replayStreetGround = Color(0xFF55595F);

  /// 고스트 재생 3D 차: 타이어 고무·휠·헬멧(타이어 옆 띠는 컴파운드 색).
  static const Color replayCarTyre = Color(0xFF17181B);
  static const Color replayCarRim = Color(0xFF3B3F47);
  static const Color replayCarHelmet = Color(0xFFE9EBEF);

  /// 고스트 재생 계기판: 판, 빈 고리·막대, 경과 시간(초록), 속도 고리(파랑), 스로틀 고리(초록). 브레이크는 [replayBrake].
  static const Color replayDashPanel = Color(0xFF1F232B);
  static const Color replayDashTrack = Color(0xFF363B47);
  static const Color replayDashTime = Color(0xFF3DDC5A);
  static const Color replayDashSpeed = Color(0xFF2563EB);
  static const Color replayDashThrottle = Color(0xFF2DBE4E);

  /// 하이라이트 깃발 배너: 세이프티카·버추얼(노랑, 글자 어둡게)·적기(빨강).
  static const Color replayFlagYellow = Color(0xFFFACC15);
  static const Color replayFlagYellowText = Color(0xFF1A1A1A);
  static const Color replayFlagRed = Color(0xFFDC2626);

  /// 하이라이트 중계 그래픽: 판(검정에 가까운 남색)·포인트 빨강.
  static const Color replayBroadcastPanel = Color(0xFF15151E);
  static const Color replayBroadcastRed = Color(0xFFE10600);

  /// 하이라이트 순위표(방송 타워): 몸통·테두리, 랩 띠 위·아래(그러데이션), 순위 칸 구분선·순위 숫자, 피트 칸.
  static const Color replayTowerBody = Color(0xFF121418);
  static const Color replayTowerBorder = Color(0xFF4F4F4F);
  static const Color replayTowerLapTop = Color(0xFF3A3C42);
  static const Color replayTowerLapBottom = Color(0xFF1C1E23);
  static const Color replayTowerDivider = Color(0xFF34363C);
  static const Color replayTowerPosition = Color(0xFFC2C2C4);
  static const Color replayTowerPitBadge = Color(0xFFC8C8CC);

  /// 순위표 깃발 배너: 노랑(세이프티카·버추얼·옐로 플래그)·초록(그린 플래그)·빨강(적기) 바탕과 그 위 어두운 사선 줄무늬, 섹터 글자(금색)·TRACK CLEAR(연두).
  static const Color replayTowerFlagYellow = Color(0xFFFFD400);
  static const Color replayTowerFlagYellowStripe = Color(0xFF776600);
  static const Color replayTowerFlagGreen = Color(0xFF18E62A);
  static const Color replayTowerFlagGreenStripe = Color(0xFF0B7A14);
  static const Color replayTowerFlagRed = Color(0xFF9E2200);
  static const Color replayTowerFlagRedStripe = Color(0xFF5A1200);
  static const Color replayTowerSectorText = Color(0xFFFFD700);
  static const Color replayTowerTrackClear = Color(0xFF00FF00);

  /// 순위표 바깥 테두리(둥근 틀 그러데이션 위·아래), 깃발 아래 칸 바탕과 그 위 + 무늬, 세션 이름(회색).
  static const Color replayTowerBezelTop = Color(0xFF30323A);
  static const Color replayTowerBezelBottom = Color(0xFF1C1E24);
  static const Color replayTowerBandBody = Color(0xFF0F0E13);
  static const Color replayTowerBandGrid = Color(0xFF2A292F);
  static const Color replayTowerSession = Color(0xFFC0C0C0);

  /// 순위표에서 카메라가 따라가는 차 줄: 밝은 회색 바탕·사선 줄무늬, 검은 글자. 몸통 밖 피트 P·체커 칸(흰 그러데이션).
  static const Color replayTowerFocus = Color(0xFFECECEE);
  static const Color replayTowerFocusStripe = Color(0xFFD6D6DA);
  static const Color replayTowerFocusInk = Color(0xFF000000);
  static const Color replayTowerBadgeTop = Color(0x00FFFFFF);
  static const Color replayTowerBadgeBottom = Color(0x73FFFFFF);

  /// 하이라이트 중계 속도계(F1TV 모양): 검은 원판, 빈 고리, 속도 고리(파랑), 스로틀(라임), 브레이크(빨강),
  /// DRS·오버테이크 표시 칸(꺼짐 바탕·글자, DRS 초록, 오버테이크 청록), 배터리 게이지(파랑).
  static const Color replayF1tvDisc = Color(0xFF060609);
  static const Color replayF1tvRing = Color(0xFF000000);
  static const Color replayF1tvSpeed = Color(0xFF0D48BE);
  static const Color replayF1tvThrottle = Color(0xFF00FF00);
  static const Color replayF1tvBrake = Color(0xFFED1B24);
  static const Color replayF1tvIndicator = Color(0xFF18191D);
  static const Color replayF1tvIndicatorOff = Color(0xFF808080);
  static const Color replayF1tvDrs = Color(0xFF00C800);
  static const Color replayF1tvOvertake = Color(0xFF0EACE6);
  static const Color replayF1tvBattery = Color(0xFF3B9BFF);

  /// 중계 드라이버 이름 자막(F1TV 모양): 판, 칸 구분선, 순위·라벨(은색), 이름(밝은 회색), 팀 이름(회색), 레이스 스토리 제목(빨강).
  static const Color replayF1tvPanel = Color(0xFF12141A);
  static const Color replayF1tvDivider = Color(0xFF242326);
  static const Color replayF1tvSilver = Color(0xFFC0C0C0);
  static const Color replayF1tvName = Color(0xFFF5F5F5);
  static const Color replayF1tvTeam = Color(0xFFCCCCCC);
  static const Color replayF1tvStory = Color(0xFFFF0000);

  /// 레이스 컨트롤 메시지 상자(F1TV 스튜어드 메시지 모양): 남색 판, 흰 이름판과 그 위 글자(남색).
  static const Color replayF1tvNavy = Color(0xFF082343);
  static const Color replayF1tvPlate = Color(0xFFFFFFFF);
}
