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
  // 허가 이력
  permit: ['permitDate', 'cancelDate', 'changeDate'],
  // 복약 안내 (e약은요)
  guide: [
    'efficacy', 'useMethod', 'warning', 'precautions', 'interaction', 'sideEffect',
    'openDate', 'updateDate',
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
