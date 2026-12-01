import 'dart:math' as math;

import 'package:flutter/material.dart';

// 앱 공용 모양·크기 토큰. 버튼·탭·메뉴의 깎은 모서리는 `AppTheme`이 정하고, 그 밖의 상자와 패널은 여기 값을 쓴다.
// `app_palette.dart`가 다시 내보내므로 팔레트를 쓰는 파일은 이 파일을 따로 import하지 않는다.

/// 깎지 않는 상자(입력칸·선택 상자·버튼 묶음·태그·알림 줄·그래프 설명 상자·화면 틀)의 둥근 모서리 반지름.
const double kCornerRadius = 2;

/// 패널(카드·대화상자)의 오른쪽 위를 깎는 크기.
const double kPanelChamfer = 16;

/// 키보드 포커스가 온 컨트롤에 두르는 테두리 굵기.
const double kFocusRingWidth = 2;

/// 터치 화면에서 누르는 영역의 최소 높이.
const double kMinTouchTarget = 44;

/// 오른쪽 위만 깎은 패널 모양(카드·대화상자 공통). [side]를 주면 테두리를 그린다.
OutlinedBorder chamferedPanel({BorderSide side = BorderSide.none}) => BeveledRectangleBorder(
      borderRadius: const BorderRadius.only(topRight: Radius.circular(kPanelChamfer)),
      side: side,
    );

/// 촘촘한 컨트롤 높이 [dense]를, 누르는 영역을 넓혀 주는 플랫폼(터치 기기)에서는 [kMinTouchTarget] 이상으로 키운다.
double controlHeightOf(BuildContext context, double dense) =>
    Theme.of(context).materialTapTargetSize == MaterialTapTargetSize.padded ? math.max(dense, kMinTouchTarget) : dense;
