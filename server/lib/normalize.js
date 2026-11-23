/**
 * 세 API(dur / permit / easydrug)의 필드명·검색 파라미터를 한 곳에서 통일한다.
 *
 * 응답 필드 통일 규칙
 *   1) 모든 키를 camelCase 로 변환      ITEM_SEQ → itemSeq, ENTP_NAME → entpName
 *   2) 서비스마다 이름이 다른 필드는 ALIASES 로 대표 이름에 맞춤
 *      같은 원본 이름이 서비스마다 다른 뜻이면 SERVICE_ALIASES 로 서비스별로 맞춤 (예: MIX)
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
  // 낱알식별 (MdcinGrnIdntfcInfoService03) - 앞면/뒷면 쌍은 printFront/printBack 처럼 Front/Back 으로 맞춤
  drugShape: 'shape',
  colorClass1: 'color',          // 앞면 색상 (여러 색이면 "빨강, 투명"처럼 한 값)
  colorClass2: 'colorBack',      // 뒷면 색상
  markCodeFront: 'markFront',    // 앞면 마크 코드
  markCodeBack: 'markBack',
  markCodeFrontAnal: 'markFrontDescription', // 마크 설명
  markCodeBackAnal: 'markBackDescription',
  markCodeFrontImg: 'markFrontImage',        // 마크 이미지 URL
  markCodeBackImg: 'markBackImage',
  lengLong: 'lengthLong',        // 장축 크기 (mm)
  lengShort: 'lengthShort',      // 단축 크기 (mm)
  thick: 'thickness',            // 두께 (mm)
  imgRegistTs: 'imageRegistDate', // 사진 등록일
  formCodeName: 'formName',      // 제형 (DUR 품목정보의 FORM_NAME 과 같은 이름)
  classNo: 'classCode',          // 분류번호 (DUR 품목정보의 CLASS_CODE 와 같은 이름)
  stdCd: 'stdCode',              // 표준코드 (13자리 바코드)
  // 병용금기
  prohbtContent: 'prohibitContent',
  mixtureIngrKorName: 'mixIngrKorName',
  // 병용금기 - 원료 성분 / 분류 (DUR 성분정보는 ORI·CLASS, 다른 오퍼레이션은 ORI_INGR·CLASS_NAME)
  ori: 'oriIngr',
  mixtureOri: 'mixtureOriIngr',
  class: 'className',
  mixtureClass: 'mixtureClassName',
};

// 같은 원본 필드명이 서비스마다 다른 뜻인 경우 (ALIASES 보다 먼저 적용)
//   MIX : DUR 품목정보에서는 단일/복합 구분, DUR 성분정보에서는 복합 구성 성분 목록
//   → 단일/복합 구분은 mixType / mixtureMixType, 복합 구성 성분은 mixIngr / mixtureMixIngr 로 통일
const SERVICE_ALIASES = {
  dur: { mix: 'mixType', mixtureMix: 'mixtureMixType' },
  irdnt: { mix: 'mixIngr', mixtureMix: 'mixtureMixIngr' },
};

function normalizeItem(item, { keepRaw = false, service = null } = {}) {
  const serviceAliases = SERVICE_ALIASES[service] ?? {};
  const out = {};
  for (const [k, v] of Object.entries(item ?? {})) {
    const camel = toCamel(k);
    const key = serviceAliases[camel] ?? ALIASES[camel] ?? camel;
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
  irdnt: {},
  grain: { itemName: 'item_name', entpName: 'entp_name', itemSeq: 'item_seq' },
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