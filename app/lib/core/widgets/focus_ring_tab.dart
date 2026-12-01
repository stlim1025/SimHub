import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

const EdgeInsets _labelPadding = EdgeInsets.symmetric(horizontal: 6, vertical: 2);

/// [text]를 글자로 하는 탭. 키보드 포커스가 오면 글자 둘레에 글자색 테두리가 생긴다.
/// 탭 막대는 포커스를 겹침 색으로 알리는데, 그 색은 고른 탭의 앰버 바탕 아래에 깔려 보이지 않는다.
Tab focusRingTab(String text) => Tab(child: _FocusRingLabel(text));

class _FocusRingLabel extends StatelessWidget {
  const _FocusRingLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    // 탭 막대가 탭마다 두는 포커스 노드. 포커스가 바뀌면 이 위젯도 다시 그린다. 마우스·터치로 고를 때는 테두리를 그리지 않는다.
    final focused = (Focus.maybeOf(context)?.hasPrimaryFocus ?? false) &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    // 탭 막대가 고른 탭·나머지 탭마다 정해 주는 글자색이라, 어느 바탕 위에서도 테두리가 글자만큼 또렷하다.
    final color = DefaultTextStyle.of(context).style.color ?? context.palette.textPrimary;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: focused ? color : Colors.transparent, width: kFocusRingWidth),
        borderRadius: BorderRadius.circular(kCornerRadius),
      ),
      child: Padding(
        padding: _labelPadding,
        child: Text(text, softWrap: false, overflow: TextOverflow.fade),
      ),
    );
  }
}
