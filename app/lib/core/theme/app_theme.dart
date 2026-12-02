import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
import 'app_palette.dart';

/// 앱 테마(Material3) — Cockpit HUD: 거의 검은 배경 + 앰버 강조색, 좁은 폭의 굵은 글꼴(Barlow Condensed),
/// 오른쪽 위 모서리를 깎은 패널·양끝이 비스듬한 버튼과 탭(SF1000 핸들 화면 느낌). 같은 구성의 밝은 테마도 있다(docs/14 §7).
/// 색은 [AppColors] 토큰과 [AppPalette]만, 패널 모양·상자 모서리는 `app_shapes.dart` 토큰만 쓴다.
/// 어느 테마를 쓸지는 사용자 설정(`themeModeProvider`)이 정한다.
class AppTheme {
  const AppTheme._();

  /// 한글 글꼴 패밀리(pubspec의 `fonts`, Noto Sans KR에서 자주 쓰는 글자만 추린 파일).
  /// Barlow Condensed에 없는 한글을 이 글꼴로 그린다 — 앱에 들어 있어 첫 화면부터 글자가 보인다.
  static const String koreanFontFamily = 'NotoSansKR';

  /// 글자 모양마다 붙이는 대체 글꼴 목록. 테마의 글자 모양을 물려받지 않고 통째로 갈아 끼우는 곳(버튼·탭·메뉴 글자)에도 넣는다.
  static const List<String> _fontFallback = [koreanFontFamily];

  /// 버튼·탭 양끝을 비스듬히 깎는 크기.
  static const double _controlChamfer = 9;

  // 웹 대시보드 느낌(F1Laps 참고)의 촘촘한 컨트롤 치수 — Material 3 기본(알약·48px·가로 꽉 채움)을 쓰지 않는다.
  static const double _menuChamfer = 10;

  /// 툴팁(마우스를 올렸을 때 뜨는 설명) 오른쪽 위를 깎는 크기.
  static const double _tooltipChamfer = 6;
  static const double _buttonHeight = 36;
  static const double _buttonMinWidth = 64;
  static const double _buttonPaddingX = 14;
  static const double _textButtonHeight = 32;
  static const double _textButtonPaddingX = 8;
  static const double _controlFontSize = 15;
  static const double _controlLetterSpacing = 0.6;
  static const double _tabLetterSpacing = 0.8;

  /// 좁은 폭 글꼴은 같은 크기에서 작아 보여 본문 전체를 한 단계 키운다.
  static const double _fontSizeDelta = 1;
  static const double _menuElevation = 8;
  static const double _menuPaddingY = 4;
  static const double _inputPaddingX = 12;
  static const double _inputPaddingY = 10;
  static const double _disabledAlpha = 0.4;

  /// 어두운 테마(P6부터의 기본 화면).
  static ThemeData get dark => _build(Brightness.dark, AppPalette.dark);

  /// 밝은 테마.
  static ThemeData get light => _build(Brightness.light, AppPalette.light);

  static ThemeData _build(Brightness brightness, AppPalette palette) {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.accent,
      brightness: brightness,
    ).copyWith(
      primary: AppColors.accent,
      onPrimary: AppColors.onAccent,
      surface: palette.surface,
      onSurface: palette.textPrimary,
      onSurfaceVariant: palette.textMuted,
      outline: palette.border,
      outlineVariant: palette.border,
      error: palette.danger,
    );

    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    const controlShape = BeveledRectangleBorder(
      borderRadius: BorderRadius.only(
        topRight: Radius.circular(_controlChamfer),
        bottomLeft: Radius.circular(_controlChamfer),
      ),
    );

    // 글자 크기를 키우려면 크기가 있어야 해서, 기본 글자 모양(크기 포함)에 테마 글자색 설정을 덮어 시작한다.
    final textTheme = GoogleFonts.barlowCondensedTextTheme(base.typography.englishLike.merge(base.textTheme)).apply(
      fontFamilyFallback: _fontFallback,
      bodyColor: palette.textPrimary,
      displayColor: palette.textPrimary,
      fontSizeDelta: _fontSizeDelta,
    );

    // 버튼·탭·메뉴 글자는 테마의 글자 모양을 물려받지 않고 통째로 갈아 끼워진다. 앱 글꼴을 직접 싣지 않으면
    // 브라우저 기본 글꼴(Roboto)로 그려져 다른 글자와 어긋난다. 굵은 글자라 Medium 굵기 파일(labelLarge의 글꼴)을 쓴다.
    final controlTextStyle = TextStyle(
      fontFamily: textTheme.labelLarge?.fontFamily,
      fontFamilyFallback: _fontFallback,
      fontSize: _controlFontSize,
      fontWeight: FontWeight.w700,
      letterSpacing: _controlLetterSpacing,
    );

    return base.copyWith(
      extensions: [palette],
      textTheme: textTheme,
      // 툴팁: Material 3 기본(어두운 테마에서 흰 바탕)을 쓰지 않고 메뉴처럼 표면 색 + 테두리 + 본문 글자색.
      tooltipTheme: TooltipThemeData(
        decoration: ShapeDecoration(
          color: palette.surface,
          shape: BeveledRectangleBorder(
            borderRadius: const BorderRadius.only(topRight: Radius.circular(_tooltipChamfer)),
            side: BorderSide(color: palette.border),
          ),
        ),
        textStyle: textTheme.bodySmall?.copyWith(color: palette.textPrimary),
      ),
      // 탭의 키보드 포커스는 탭 글자 둘레의 테두리(`FocusRingTab`)로 보인다 — 겹침 색은 고른 탭의 앰버 바탕에 가려진다.
      tabBarTheme: TabBarThemeData(
        indicator: const ShapeDecoration(color: AppColors.accent, shape: controlShape),
        indicatorSize: TabBarIndicatorSize.tab,
        labelColor: AppColors.onAccent,
        unselectedLabelColor: palette.textMuted,
        labelStyle: controlTextStyle.copyWith(letterSpacing: _tabLetterSpacing),
        unselectedLabelStyle: controlTextStyle.copyWith(fontWeight: FontWeight.w600, letterSpacing: _tabLetterSpacing),
        dividerColor: palette.border,
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        splashFactory: NoSplash.splashFactory,
      ),
      scaffoldBackgroundColor: palette.background,
      canvasColor: palette.surface,
      // 웹 화면처럼: 누를 때 번지는 물결·회색 누름 덩어리(모바일 터치 효과)는 없애고, 마우스를 올렸을 때의 옅은 색만 남긴다.
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      dividerColor: palette.border,
      dividerTheme: DividerThemeData(color: palette.border, space: 1, thickness: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: palette.surface,
        foregroundColor: palette.textPrimary,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        elevation: 0,
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: _cardTheme(palette),
      // Material 기본 대화상자(둥근 28)를 쓰는 곳도 카드와 같은 깎은 패널로 그린다.
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: chamferedPanel(side: BorderSide(color: palette.border)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: AppColors.onAccent,
          minimumSize: const Size(_buttonMinWidth, _buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: _buttonPaddingX),
          textStyle: controlTextStyle,
          shape: controlShape,
        ).copyWith(side: _focusRing(palette)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.textPrimary,
          disabledForegroundColor: palette.textMuted.withValues(alpha: _disabledAlpha),
          minimumSize: const Size(_buttonMinWidth, _buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: _buttonPaddingX),
          textStyle: controlTextStyle,
          shape: controlShape,
        ).copyWith(side: _focusRing(palette, rest: BorderSide(color: palette.border))),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.link,
          minimumSize: const Size(0, _textButtonHeight),
          padding: const EdgeInsets.symmetric(horizontal: _textButtonPaddingX),
          textStyle: controlTextStyle,
          shape: controlShape,
        ).copyWith(side: _focusRing(palette)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: palette.surface,
          foregroundColor: palette.textPrimary,
          selectedBackgroundColor: AppColors.selectedFill,
          selectedForegroundColor: palette.link,
          side: BorderSide(color: palette.border),
          textStyle: controlTextStyle,
          minimumSize: const Size(0, _buttonHeight),
          shape: controlShape,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: _menuElevation,
        position: PopupMenuPosition.under,
        menuPadding: const EdgeInsets.symmetric(vertical: _menuPaddingY),
        // 메뉴 항목은 굵지 않은 글자라 본문과 같은 Regular 굵기 파일을 쓴다.
        textStyle: TextStyle(
          fontFamily: textTheme.bodyMedium?.fontFamily,
          fontFamilyFallback: _fontFallback,
          fontSize: _controlFontSize,
          color: palette.textPrimary,
        ),
        shape: BeveledRectangleBorder(
          borderRadius: const BorderRadius.only(topRight: Radius.circular(_menuChamfer)),
          side: BorderSide(color: palette.border),
        ),
      ),
      menuTheme: MenuThemeData(style: _menuStyle(palette)),
      dropdownMenuTheme: DropdownMenuThemeData(menuStyle: _menuStyle(palette)),
      inputDecorationTheme: _inputTheme(palette),
    );
  }

  /// 앱에 넣은 Barlow Condensed(테마가 쓰는 Regular·Medium)를 미리 읽는다. 첫 화면을 그리기 전에 기다리면
  /// 기본 글꼴로 보였다가 바뀌는 일이 없다. 읽지 못해도 앱은 떠야 하므로 오류는 기록만 한다
  /// (그때는 `google_fonts`가 예전처럼 실행 중에 내려받는다).
  static Future<void> preloadFonts() async {
    try {
      // 테마와 같은 굵기의 글자 모양을 한 번 만들어 글꼴 읽기를 시작시킨다.
      GoogleFonts.barlowCondensedTextTheme();
      await GoogleFonts.pendingFonts();
    } catch (error) {
      debugPrint('App font preload failed (continuing with the default font): $error');
    }
  }

  /// 키보드 포커스가 온 버튼에 본문 글자색 테두리를 두른다(평소 테두리는 [rest]).
  /// 포커스 때 바탕이 살짝 어두워지는 Material 기본 표시만으로는 앰버 버튼에서 구분되지 않는다.
  static WidgetStateProperty<BorderSide?> _focusRing(AppPalette palette, {BorderSide? rest}) =>
      WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? BorderSide(color: palette.textPrimary, width: kFocusRingWidth)
            : rest,
      );

  static MenuStyle _menuStyle(AppPalette palette) => MenuStyle(
        backgroundColor: WidgetStatePropertyAll(palette.surface),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(_menuElevation),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(vertical: _menuPaddingY)),
        shape: WidgetStatePropertyAll(BeveledRectangleBorder(
          borderRadius: const BorderRadius.only(topRight: Radius.circular(_menuChamfer)),
          side: BorderSide(color: palette.border),
        )),
      );

  static CardThemeData _cardTheme(AppPalette palette) => CardThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        // 어두운 테마는 표면 색만으로 배경과 갈리고, 밝은 테마는 흰 표면이라 얇은 테두리를 둔다.
        shape: chamferedPanel(
          side: palette.background == AppColors.background ? BorderSide.none : BorderSide(color: palette.border),
        ),
      );

  static InputDecorationTheme _inputTheme(AppPalette palette) {
    OutlineInputBorder outline(Color color, {double width = 1}) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(kCornerRadius),
          borderSide: BorderSide(color: color, width: width),
        );

    return InputDecorationTheme(
      filled: true,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: _inputPaddingX, vertical: _inputPaddingY),
      fillColor: palette.surface,
      border: outline(palette.controlBorder),
      enabledBorder: outline(palette.controlBorder),
      // 포커스: 링크 색(어두운 테마는 앰버, 밝은 테마는 흰 표면에서도 보이는 진한 호박색)으로 굵게.
      focusedBorder: outline(palette.link, width: kFocusRingWidth),
    );
  }
}
