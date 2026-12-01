import 'dart:math' as math;

/// 페이지 표 하단 안내 문구. 예) `76개 중 1–15`, 항목이 없으면 `0개`(옆의 「이전·다음」 버튼과 같은 한국어).
/// [page]는 1부터 시작한다(순수 함수, 단위 테스트 대상).
String paginationLabel({required int page, required int pageSize, required int total}) {
  assert(page >= 1 && pageSize >= 1, 'page와 pageSize는 1 이상이어야 합니다.');
  if (total <= 0) {
    return '0개';
  }
  final to = math.min(page * pageSize, total);
  final from = math.min((page - 1) * pageSize + 1, to);
  return '$total개 중 $from–$to';
}
