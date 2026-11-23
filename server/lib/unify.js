/**
 * 병합된 평면 항목(mergeBySeq 결과)을 "의약품 1건 = JSON 1개" 형태로 재구성한다.
 *
 * - 항상 같은 키 구조를 가진다 (값이 없으면 null)
 * - 그룹에 속하지 않는 필드는 extra 에 보관 → 데이터 유실 없음
 * - dur.taboo : null = 조회하지 않았거나 실패, [] = 조회했으나 없음
 */
const TOP = ['itemSeq', 'itemName', 'itemEngName', 'entpName', 'bizrno'];

const GROUPS = {
  // 제품 기본 정보
  basic: [
    'etcOtcName', 'className', 'chart', 'packUnit', 'ingredients', 'mainIngredient',
    'storage', 'validTerm', 'barCode', 'ediCode', 'atcCode', 'image',
  ],
  // 낱알 외형 (의약품 낱알식별). color 는 앞면 색상(여러 색이면 "빨강, 투명"처럼 한 값).
  // 뒷면 색상(colorBack)·뒷면 각인(printBack)·크기(lengthLong 등)·마크 정보 등 나머지 외형 필드는 extra 에 있다.
  appearance: ['shape', 'color', 'printFront'],
  // 허가 이력
  permit: ['permitDate', 'cancelDate', 'changeDate'],
  // 복약 안내 (e약은요). easyText 는 위 6개 항목을 Gemini 로 쉽게 요약한 글 (lib/easyGuide.js, 바코드 조회에서 채움)
  guide: [
    'efficacy', 'useMethod', 'warning', 'precautions', 'interaction', 'sideEffect',
    'openDate', 'updateDate', 'easyText',
  ],
};

const RESERVED = new Set(['sources', '_raw', ...TOP, ...Object.values(GROUPS).flat()]);

function toUnified(flat, { taboo = null } = {}) {
  const doc = {};
  for (const k of TOP) doc[k] = flat[k] ?? null;
  for (const [group, keys] of Object.entries(GROUPS)) {
    doc[group] = Object.fromEntries(keys.map((k) => [k, flat[k] ?? null]));
  }
  doc.dur = { taboo };
  doc.extra = Object.fromEntries(Object.entries(flat).filter(([k]) => !RESERVED.has(k)));
  doc.sources = flat.sources ?? [];
  return doc;
}

module.exports = { toUnified, TOP, GROUPS };
