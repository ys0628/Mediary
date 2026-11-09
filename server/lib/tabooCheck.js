/**
 * 두 의약품 사이의 병용금기 판정 (순수 함수, API 호출 없음)
 *
 * 입력 의약품: { itemSeq, taboo: { rows, complete }, ingredients, ingredientTexts }
 *   rows            : 이 품목의 병용금기 행 (DUR 품목정보 getUsjntTabooInfoList03, 정규화)
 *   complete        : 이 품목의 병용금기 목록을 빠짐없이 받았는지
 *   ingredients     : 허가·DUR 품목정보에서 뽑은 성분명 (extractIngredientNames)
 *   ingredientTexts : 성분 원문 ("[M040534]아세트아미노펜|…" 의 원료 성분코드를 쓰기 위함)
 *
 * 품목 단위 금기 목록에는 모든 제품이 들어 있지 않다. (예: 콜민콜드연질캡슐은 0행)
 * DUR 금기의 기준은 "성분 조합"이므로 DUR 성분정보의 성분 병용금기 목록(durIngredient.js)과도 대조한다.
 *
 * 판정 순서: 품목 일치 → 성분코드 일치 → 성분 병용금기 목록 → 성분명 일치
 * 금기 없음은 성분 금기 목록 전체를 받았고 두 약의 성분을 모두 알 때만 낸다.
 */
const str = (v) => (v == null || v === '' ? null : String(v));
// 금기 내용 등 원문 끝의 줄바꿈·공백 정리
const clean = (v) => (v == null ? null : String(v).replace(/\s+/g, ' ').trim() || null);

/* ---------- 성분명 ---------- */

// 염 표기: 신표기는 뒤(슈도에페드린염산염), 구표기는 앞(염산슈도에페드린)에 붙는다.
const SALTS = [
  '브롬화수소산', '요오드화수소산', '염산', '황산', '질산', '인산', '말레산', '메실산', '베실산', '토실산',
  '타르타르산', '주석산', '시트르산', '구연산', '푸마르산', '숙신산', '호박산', '아세트산', '초산', '락트산',
  '글루콘산', '살리실산', '옥살산', '파모산', '나파디실산', '브롬화', '염화', '아스파르트산',
];
const ACID_SALT_SUFFIX = [...SALTS.map((s) => `${s}염`), '수화물', '일수화물', '이수화물', '삼수화물', '오수화물', '무수물']
  .sort((a, b) => b.length - a.length); // 긴 것부터 (일수화물 → 수화물)
// 금속 양이온은 그것 자체가 유효성분인 경우가 많아(탄산칼슘, 글루콘산아연 등) 앞부분이 "~산"이 아닐 때만 뗀다.
const CATIONS = ['나트륨', '칼륨', '칼슘', '마그네슘', '아연', '리튬', '알루미늄'];

// 비교용 키: 공백·괄호·기호 제거
const norm = (s) => String(s ?? '').replace(/\([^)]*\)|\[[^\]]*\]/g, '').replace(/[^0-9a-zA-Z가-힣]/g, '').toLowerCase();

// 염·수화물 표기를 떼어낸 기본 성분명 (같은 성분의 다른 염끼리 같은 키가 되도록)
//   슈도에페드린염산염 / 염산슈도에페드린 → 슈도에페드린, 나프록센나트륨 → 나프록센
//   남는 부분이 3자 미만이거나 금속 이름만 남으면 떼지 않는다 (염화나트륨·염화칼륨이 같아지는 것 방지)
function baseName(s) {
  let x = norm(s);
  const ok = (rest) => rest.length >= 3 && !CATIONS.includes(rest);
  for (let changed = true; changed;) {
    changed = false;
    for (const suf of ACID_SALT_SUFFIX) {
      if (x.endsWith(suf) && ok(x.slice(0, -suf.length))) { x = x.slice(0, -suf.length); changed = true; }
    }
    for (const suf of CATIONS) {
      const rest = x.slice(0, -suf.length);
      if (x.endsWith(suf) && ok(rest) && !rest.endsWith('산')) { x = rest; changed = true; }
    }
    for (const pre of SALTS) {
      if (x.startsWith(pre) && ok(x.slice(pre.length))) { x = x.slice(pre.length); changed = true; }
    }
  }
  return x;
}

const ingredientKeys = (name) => {
  const n = norm(name);
  const b = baseName(name);
  return [n, b].filter((k) => k.length >= 2);
};

/**
 * 허가정보·DUR 품목정보 텍스트에서 한글 성분명만 뽑는다.
 *   "아세트아미노펜,,200.00,밀리그램,KP,/슈도에페드린염산염,,14.00,밀리그램,USP,"  (성분별 "/" 구분, 첫 칸이 성분명)
 *   "총량 : 1캡슐 중|성분명 : 슈도에페드린염산염|분량 : 30|단위 : 밀리그램|…;총량 : …"
 *   "[M040534]아세트아미노펜|[M223125]슈도에페드린염산염"
 */
const NOT_INGREDIENT = new Set(['밀리그램', '그램', '마이크로그램', '밀리리터', '리터', '킬로그램', '단위', '국제단위', '별규',
  '일수화물', '이수화물', '삼수화물', '수화물', '무수물', '정', '캡슐', '중']);

function extractIngredientNames(texts) {
  const names = new Set();
  for (const t of texts) {
    if (typeof t !== 'string' || !t.trim()) continue;
    const parts = /성분명\s*:/.test(t)
      ? [...t.matchAll(/성분명\s*:\s*([^|;]+)/g)].map((m) => m[1])
      : t.replace(/\[[A-Za-z]?\d+\]/g, '|').split(/[|;/+\n]/).map((seg) => seg.split(',')[0]);
    for (const p of parts) {
      const name = p.replace(/\([^)]*\)/g, '').replace(/\s+/g, '').trim();
      if (name.length < 2 || !/[가-힣]/.test(name)) continue;
      if (/^(총량|분량|단위|규격|비고|성분정보)/.test(name) || /^\d/.test(name) || NOT_INGREDIENT.has(name)) continue;
      names.add(name);
    }
  }
  return [...names];
}

// 통합 문서(toUnified 결과)에서 성분 관련 텍스트를 모은다
function ingredientTextsFromDoc(doc) {
  const texts = [doc?.basic?.ingredients, doc?.basic?.mainIngredient];
  for (const [k, v] of Object.entries(doc?.extra ?? {})) {
    if (typeof v === 'string' && /ingr|material/i.test(k)) texts.push(v);
  }
  return texts;
}

/* ---------- 판정 ---------- */

// 판정 근거 행 → 응답 형태. 항상 "A 쪽 성분 / B 쪽 성분" 방향으로 맞춘다.
function toReason(row, flipped) {
  const own = { name: row.ingrKorName ?? null, code: str(row.ingrCode) };
  const mix = { name: row.mixIngrKorName ?? null, code: str(row.mixtureIngrCode) };
  const [a, b] = flipped ? [mix, own] : [own, mix];
  return {
    ingredientA: a.name,
    ingredientCodeA: a.code,
    ingredientB: b.name,
    ingredientCodeB: b.code,
    prohibitContent: clean(row.prohibitContent),
    remark: clean(row.remark),
  };
}

function dedupeReasons(reasons) {
  const seen = new Set();
  return reasons.filter((r) => {
    const key = `${r.ingredientCodeA ?? baseName(r.ingredientA)}|${r.ingredientCodeB ?? baseName(r.ingredientB)}|${r.prohibitContent}`;
    if (seen.has(key)) return false;
    seen.add(key);
    return true;
  });
}

const mixName = (t) => t.mixIngrKorName ?? null;

// 이 약의 성분 키 집합 (허가정보 성분명 + 금기 행의 자기 성분명)
function ingredientKeySet(drug) {
  const set = new Set();
  for (const n of drug.ingredients ?? []) ingredientKeys(n).forEach((k) => set.add(k));
  for (const t of drug.taboo?.rows ?? []) ingredientKeys(t.ingrKorName).forEach((k) => set.add(k));
  return set;
}

/* ---------- 성분 병용금기 목록(DUR 성분정보) 대조 ---------- */

// "[I005603]트리아졸람/[M088380]트리아졸람" → [{ code: 'I005603', name: '트리아졸람' }, ...]
function parseIngrList(text) {
  if (typeof text !== 'string' || !text.trim()) return [];
  return text.split(/[/|,+;]/).map((part) => {
    const m = part.match(/\[([A-Za-z]?\d+)\]/);
    const name = part.replace(/\[[^\]]*\]/g, '').replace(/\([^)]*\)/g, '').replace(/\s+/g, '');
    return { code: m ? m[1].toUpperCase() : null, name: name || null };
  }).filter((x) => x.code || x.name);
}

/**
 * 약 1개의 성분 프로필
 *   codes  : DUR 성분코드(D000…) - 품목 금기 행의 ingrCode
 *   ocodes : 원료 성분코드(M…, I…) - 허가정보 "[M040534]아세트아미노펜" 형식에서
 *   names  : 성분명 키 (정규화 + 염 제거)
 */
function buildProfile(drug) {
  const codes = new Set();
  const ocodes = new Set();
  const names = new Set();
  for (const t of drug.taboo?.rows ?? []) {
    if (t.ingrCode) codes.add(String(t.ingrCode).toUpperCase());
    ingredientKeys(t.ingrKorName).forEach((k) => names.add(k));
  }
  for (const n of drug.ingredients ?? []) ingredientKeys(n).forEach((k) => names.add(k));
  for (const t of drug.ingredientTexts ?? []) {
    if (typeof t !== 'string') continue;
    for (const m of t.matchAll(/\[([A-Za-z]\d{4,})\]/g)) ocodes.add(m[1].toUpperCase());
  }
  return { codes, ocodes, names, empty: codes.size + ocodes.size + names.size === 0 };
}

// 성분 금기 행의 한쪽(자기 성분 / 상대 성분)
function rowSide(t, mixture) {
  const f = (own, mix) => (mixture ? mix : own);
  // 필드명은 normalize.js 기준: mixType(단일/복합), mixIngr(복합 구성 성분), oriIngr(원료 성분 "[M…]이름/…"),
  // 상대 성분은 mixture* (성분명만 mixIngrKorName)
  return {
    code: str(f(t.ingrCode, t.mixtureIngrCode))?.toUpperCase() ?? null,
    name: f(t.ingrKorName, t.mixIngrKorName) ?? null,
    ori: parseIngrList(f(t.oriIngr, t.mixtureOriIngr)),
    mixType: f(t.mixType, t.mixtureMixType) ?? null,
    comps: parseIngrList(f(t.mixIngr, t.mixtureMixIngr)),
  };
}

const entryIn = (e, prof) =>
  (e.code && (prof.codes.has(e.code) || prof.ocodes.has(e.code))) ||
  ingredientKeys(e.name).some((k) => prof.names.has(k));

// 이 약이 성분 금기 행의 한쪽에 해당하는가
//   복합 성분(구성 성분 2개 이상)은 구성 성분이 모두 들어 있어야 해당
function sideIn(side, prof) {
  if (side.code && prof.codes.has(side.code)) return true;
  if (String(side.mixType ?? '').includes('복합')) {
    // 구성 성분 목록: MIX_INGR, 없으면 ORI_INGR (같은 성분의 다른 표기는 하나로 묶어 셈)
    const distinct = (list) => [...new Map(list.map((e) => [baseName(e.name) || e.code, e])).values()];
    const comps = side.comps.length >= 2 ? distinct(side.comps) : distinct(side.ori);
    if (comps.length >= 2) return comps.every((c) => entryIn(c, prof));
  }
  if (side.ori.some((e) => entryIn(e, prof))) return true;
  return ingredientKeys(side.name).some((k) => prof.names.has(k));
}

function tableReason(t, flipped) {
  const own = rowSide(t, false);
  const mix = rowSide(t, true);
  const [a, b] = flipped ? [mix, own] : [own, mix];
  return {
    ingredientA: a.name, ingredientCodeA: a.code, ingredientB: b.name, ingredientCodeB: b.code,
    prohibitContent: clean(t.prohibitContent), remark: clean(t.remark),
  };
}

function matchTable(table, pa, pb) {
  const hits = [];
  for (const t of table?.rows ?? []) {
    const own = rowSide(t, false);
    const mix = rowSide(t, true);
    if (sideIn(own, pa) && sideIn(mix, pb)) hits.push(tableReason(t, false));
    else if (sideIn(own, pb) && sideIn(mix, pa)) hits.push(tableReason(t, true));
  }
  return hits;
}

/* ---------- 쌍 판정 ----------
 * a, b  : { itemSeq, taboo: { rows, complete }, ingredients, ingredientTexts }
 * table : DUR 성분정보 병용금기 전체 { rows, complete } (조회 실패 시 null)
 */
function checkPair(a, b, table = null) {
  const aRows = a.taboo?.rows ?? [];
  const bRows = b.taboo?.rows ?? [];
  const tryMatch = (fa, fb) => {
    const hits = [];
    for (const t of aRows) if (fa(t)) hits.push(toReason(t, false));
    for (const t of bRows) if (fb(t)) hits.push(toReason(t, true));
    return hits;
  };
  const pa = buildProfile(a);
  const pb = buildProfile(b);

  // 1) 품목 금기 목록 - 품목 일치
  let matchedBy = 'item';
  let hits = tryMatch((t) => str(t.mixtureItemSeq) === b.itemSeq, (t) => str(t.mixtureItemSeq) === a.itemSeq);

  // 2) 품목 금기 목록 - 성분코드 일치
  if (!hits.length) {
    matchedBy = 'ingredient';
    hits = tryMatch((t) => pb.codes.has(String(t.mixtureIngrCode ?? '').toUpperCase()),
                    (t) => pa.codes.has(String(t.mixtureIngrCode ?? '').toUpperCase()));
  }

  // 3) 성분 병용금기 목록 (DUR 성분정보)
  if (!hits.length && table) {
    matchedBy = 'ingredient_table';
    hits = matchTable(table, pa, pb);
  }

  // 4) 품목 금기 목록 - 상대 성분명과 이 약의 성분명 일치
  if (!hits.length) {
    const inSet = (prof) => (t) => ingredientKeys(mixName(t)).some((k) => prof.names.has(k));
    matchedBy = 'ingredient_name';
    hits = tryMatch(inSet(pb), inSet(pa));
  }

  if (hits.length) return { result: 'taboo', matchedBy, reasons: dedupeReasons(hits) };

  // 금기 없음은 성분 금기 목록 전체를 받았고 두 약의 성분을 모두 알 때만 확정한다.
  // (품목 금기 목록은 빠진 제품이 있어 그것만으로는 '없음'을 판단하지 않음)
  if (table?.complete && !pa.empty && !pb.empty) return { result: 'none', basis: 'ingredient_table' };
  return { result: 'unknown' };
}

module.exports = { checkPair, extractIngredientNames, ingredientTextsFromDoc, baseName, buildProfile, parseIngrList };
