/**
 * 세 API(dur / permit / easydrug)의 필드명·검색 파라미터를 한 곳에서 통일한다.
 *
 * 응답 필드 통일 규칙
 *   1) 모든 키를 camelCase 로 변환      ITEM_SEQ → itemSeq, ENTP_NAME → entpName
 *   2) 서비스마다 이름이 다른 필드는 ALIASES 로 대표 이름에 맞춤
 *   3) 빈 문자열은 null 로 통일
 *   4) itemSeq 는 항상 문자열
 *
 * ※ ALIASES / PARAM_MAP 은 활용가이드 기준으로 작성한 값입니다.
 *    실제 응답과 다르면 이 파일의 표만 고치면 됩니다. (?raw=1 로 원본 확인 가능)
 */

/* ---------- 1) 응답 필드 ---------- */

// UPPER_SNAKE / snake_case → camelCase. 이미 camelCase 인 키는 그대로 둔다.
function toCamel(key) {
  if (!key.includes('_') && key !== key.toUpperCase()) return key;
  return key.toLowerCase().replace(/_([a-z0-9])/g, (_, c) => c.toUpperCase());
}

// camelCase 변환 "이후" 키 → 대표 키
const ALIASES = {
  // 허가일
  itemPermitDate: 'permitDate',
  // 성분
  materialName: 'ingredients',
  mainItemIngr: 'mainIngredient',
  // 보관
  storageMethod: 'storage',
  depositMethodQesitm: 'storage',
  // e약은요 본문
  efcyQesitm: 'efficacy',
  useMethodQesitm: 'useMethod',
  atpnWarnQesitm: 'warning',
  atpnQesitm: 'precautions',
  intrcQesitm: 'interaction',
  seQesitm: 'sideEffect',
  // 날짜 / 이미지
  openDe: 'openDate',
  updateDe: 'updateDate',
  itemImage: 'image',
  // 병용금기
  prohbtContent: 'prohibitContent',
  mixtureIngrKorName: 'mixIngrKorName',
};

function normalizeItem(item, { keepRaw = false } = {}) {
  const out = {};
  for (const [k, v] of Object.entries(item ?? {})) {
    const camel = toCamel(k);
    const key = ALIASES[camel] ?? camel;
    let value = v === '' ? null : v;
    if (key === 'itemSeq' && value != null) value = String(value);
    out[key] = value;
  }
  if (keepRaw) out._raw = item;
  return out;
}

function normalizeItems(items, opts) {
  return items.map((it) => normalizeItem(it, opts));
}

/* ---------- 2) 검색 파라미터 ---------- */

// 클라이언트는 항상 itemName / entpName / itemSeq 로 보낸다.
// 서비스가 다른 이름을 요구하면 여기에서 변환.
const PARAM_MAP = {
  dur: {},
  permit: { itemName: 'item_name', entpName: 'entp_name', itemSeq: 'item_seq' },
  easydrug: {},
};

function toServiceParams(service, params = {}) {
  const map = PARAM_MAP[service] ?? {};
  return Object.fromEntries(
    Object.entries(params).map(([k, v]) => [map[k] ?? k, v])
  );
}

/* ---------- 3) 품목기준코드(itemSeq)로 병합 ---------- */

// bySource: { dur: [...], permit: [...], easydrug: [...] }  (모두 정규화된 항목)
// 같은 필드가 겹치면 먼저 들어온 값(비어 있지 않은 값)을 유지한다.
function mergeBySeq(bySource) {
  const map = new Map();
  for (const [source, items] of Object.entries(bySource)) {
    for (const item of items) {
      const key = item.itemSeq ?? `${source}:${item.itemName}`;
      const cur = map.get(key) ?? { sources: [] };
      for (const [k, v] of Object.entries(item)) {
        if (k === '_raw') continue;
        if (cur[k] == null && v != null) cur[k] = v;
      }
      if (!cur.sources.includes(source)) cur.sources.push(source);
      map.set(key, cur);
    }
  }
  return [...map.values()];
}

module.exports = { normalizeItem, normalizeItems, toServiceParams, mergeBySeq };
