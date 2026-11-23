require('dotenv').config();
const express = require('express');
const { callApi, toArray } = require('./lib/dataGo');
const { normalizeItems, toServiceParams, mergeBySeq } = require('./lib/normalize');
const { toUnified } = require('./lib/unify');
const { validateBarcode, barcodeMatches, namesConsistent } = require('./lib/barcode');
const stdCode = require('./lib/stdCode');
const { checkPair, extractIngredientNames, ingredientTextsFromDoc } = require('./lib/tabooCheck');
const { getIngredientTaboo } = require('./lib/durIngredient');
const { getEasyText, peekEasyText } = require('./lib/easyGuide');
 
const app = express();
const PORT = process.env.PORT || 3000;

app.use(express.json({ limit: '100kb' }));

// ----- Swagger UI -----
const path = require('path');
const fs = require('fs');
const YAML = require('yaml');
const swaggerUi = require('swagger-ui-express');

const spec = YAML.parse(
  fs.readFileSync(path.join(__dirname, 'openapi.yaml'), 'utf8')
);
app.use('/docs', swaggerUi.serve, swaggerUi.setup(spec));
// ----------------------
 
const { OPS } = require('./lib/ops');

// 공통: 에러 처리 래퍼
const wrap = (handler) => async (req, res) => {
  try {
    await handler(req, res);
  } catch (err) {
    console.error(err);
    res.status(500).json({ message: err.message });
  }
};
 
const paging = (q) => ({
  pageNo: String(q.page ?? 1),
  numOfRows: String(q.rows ?? 10),
});
 
// 처리 결과를 { status, body } 로 돌려주는 함수에서 사용
const reply = (status, body) => ({ status, body });
const pickParams = (q, keys) => Object.fromEntries(keys.map((k) => [k, q[k]]));
const isRaw = (q) => q.raw === '1'; // ?raw=1 → 원본 필드도 _raw 로 포함
 
// 호출 + 정규화를 한 번에. 모든 라우트가 같은 응답 형태를 갖게 된다.
//   { totalCount: number, items: [ {itemSeq, itemName, entpName, ...} ] }
async function fetchList(service, operation, params, { raw = false } = {}) {
  const body = await callApi(service, operation, toServiceParams(service, params));
  return {
    totalCount: Number(body.totalCount ?? 0),
    items: normalizeItems(toArray(body.items), { keepRaw: raw, service }),
  };
}
 
/* ---------- 병용금기 정보 ---------- */
app.get('/api/dur/usjnttaboo', wrap(async (req, res) => {
  const params = {
    ...paging(req.query),
    ...pickParams(req.query, [
      'typeName', 'ingrCode', 'itemName', 'start_change_date', 'end_change_date', 'itemSeq', 'bizrno',
    ]),
  };
  res.json(await fetchList('dur', OPS.durTaboo, params, { raw: isRaw(req.query) }));
}));
 
/* ---------- DUR 품목정보 ---------- */
app.get('/api/dur/durprdlist', wrap(async (req, res) => {
  const params = {
    ...paging(req.query),
    ...pickParams(req.query, [
      'itemName', 'entpName', 'start_change_date', 'end_change_date', 'itemSeq', 'bizrno',
    ]),
  };
  res.json(await fetchList('dur', OPS.durList, params, { raw: isRaw(req.query) }));
}));
 
/* ---------- 의약품 제품 허가정보 ---------- */
app.get('/api/permits', wrap(async (req, res) => {
  const params = { ...paging(req.query), ...pickParams(req.query, ['itemName', 'entpName', 'itemSeq']) };
  res.json(await fetchList('permit', OPS.permitList, params, { raw: isRaw(req.query) }));
}));
 
app.get('/api/permits/detail', wrap(async (req, res) => {
  const params = { ...paging(req.query), ...pickParams(req.query, ['itemSeq']) };
  res.json(await fetchList('permit', OPS.permitDetail, params, { raw: isRaw(req.query) }));
}));
 
/* ---------- e약은요 (의약품개요정보) ---------- */
app.get('/api/easydrug', wrap(async (req, res) => {
  const params = {
    ...paging(req.query),
    ...pickParams(req.query, ['itemName', 'entpName', 'itemSeq', 'efcyQesitm']),
  };
  res.json(await fetchList('easydrug', OPS.easyList, params, { raw: isRaw(req.query) }));
}));
 
/* ---------- 통합 조회: 품목명 하나로 세 API 호출 후 itemSeq 기준 병합 ---------- */
// GET /api/drug-overview?itemName=타이레놀
app.get('/api/drug-overview', wrap(async (req, res) => {
  const { itemName } = req.query;
  if (!itemName) return res.status(400).json({ message: 'itemName 필요' });
 
  const common = { itemName, numOfRows: '5' };
  const raw = isRaw(req.query);
 
  const [dur, permit, easydrug] = await Promise.allSettled([
    fetchList('dur', OPS.durList, common, { raw }),
    fetchList('permit', OPS.permitList, common, { raw }),
    fetchList('easydrug', OPS.easyList, common, { raw }),
  ]);
 
  const results = { dur, permit, easydrug };
  const items = mergeBySeq(
    Object.fromEntries(
      Object.entries(results).map(([k, r]) => [k, r.status === 'fulfilled' ? r.value.items : []])
    )
  );
 
  // 하나가 실패해도 나머지는 정상 반환, 실패 사유만 따로 전달
  const errors = Object.fromEntries(
    Object.entries(results)
      .filter(([, r]) => r.status === 'rejected')
      .map(([k, r]) => [k, r.reason.message])
  );
 
  res.json({ count: items.length, items, errors });
}));
 
/* ---------- 바코드(13자리) 조회: 하나의 통합 JSON 으로 반환 ---------- */

// 품목기준코드 하나로 5개 조회(DUR 품목 / 허가 / e약은요 / 낱알식별 / 병용금기)를 합쳐 { status, body } 반환
async function buildDrugDocument(itemSeq) {
  const common = { itemSeq, numOfRows: '10' };
  const calls = {
    dur: fetchList('dur', OPS.durList, common),
    permit: fetchList('permit', OPS.permitList, common),
    easydrug: fetchList('easydrug', OPS.easyList, common),
    grain: fetchList('grain', OPS.grainList, common),
    taboo: fetchList('dur', OPS.durTaboo, { itemSeq, numOfRows: '100' }),
  };
  const keys = Object.keys(calls);
  const settled = await Promise.allSettled(Object.values(calls));
  const byKey = Object.fromEntries(keys.map((k, i) => [k, settled[i]]));

  const items = (k) => (byKey[k].status === 'fulfilled' ? byKey[k].value.items : []);
  const errors = Object.fromEntries(
    keys.filter((k) => byKey[k].status === 'rejected').map((k) => [k, byKey[k].reason.message])
  );

  if (Object.keys(errors).length === keys.length) {
    return { status: 500, body: { message: '모든 API 호출 실패', errors } };
  }

  // 요청한 품목기준코드와 "정확히 같은" 항목만 사용한다.
  const wanted = String(itemSeq);
  const own = (list) => list.filter((it) => it.itemSeq === wanted);

  // 병합 순서 = 같은 필드가 겹칠 때의 우선순위. 낱알식별은 마지막이라 image 는 e약은요 사진이 없을 때만 채운다.
  const merged = mergeBySeq({
    dur: own(items('dur')), permit: own(items('permit')), easydrug: own(items('easydrug')), grain: own(items('grain')),
  });
  const base = merged.find((m) => m.itemSeq === wanted);
  if (!base) {
    return { status: 404, body: { message: `식약처 API에서 itemSeq ${itemSeq} 의 정보를 찾지 못했습니다.`, errors } };
  }

  // 병용금기 행도 다른 품목의 것이 섞이지 않게 거른다. (이 품목이 어느 쪽에든 등장하는 행만 유지, 품목기준코드 필드가 아예 없는 행은 판단할 수 없어 유지)
  const isRelatedTaboo = (t) =>
    (t.itemSeq == null && t.mixtureItemSeq == null) ||
    String(t.itemSeq) === wanted ||
    String(t.mixtureItemSeq) === wanted;
  const taboo = byKey.taboo.status === 'fulfilled' ? items('taboo').filter(isRelatedTaboo) : null;
  return { status: 200, body: { ...toUnified(base, { taboo }), errors } };
}

/* ---------- 조회 결과 캐시 (품목기준코드 기준) ----------
 * 바코드 1건 조회 = 포털 호출 5회(DUR 품목 / 허가 / e약은요 / 낱알식별 / 병용금기)라서, 같은 약을 반복 조회하면
 * 일일 트래픽을 빠르게 소모한다. 의약품 정보는 자주 바뀌지 않으므로 결과를 메모리에 보관한다.
 *  - 동시에 같은 약을 조회하면 진행 중인 요청 하나를 공유한다.
 *  - 정상(200)과 "식약처에 정보 없음(404)"만 보관한다. 부분 실패(errors)·오류는 다음 요청에서 재시도한다.
 *  - 보관 시간: 정상 24시간(DOC_CACHE_TTL_MS), 정보 없음 1시간(DOC_MISS_TTL_MS)
 *  - 서버를 재시작하면 비워진다.
 */
const DOC_TTL_MS = Number(process.env.DOC_CACHE_TTL_MS ?? 24 * 60 * 60 * 1000);
const DOC_MISS_TTL_MS = Number(process.env.DOC_MISS_TTL_MS ?? 60 * 60 * 1000);
const DOC_CACHE_MAX = 5000;
const docCache = new Map(); // itemSeq -> { at, ttl, promise }

function getDrugDocument(itemSeq) {
  const hit = docCache.get(itemSeq);
  if (hit && Date.now() - hit.at < hit.ttl) {
    console.log(`[cache] hit ${itemSeq}`);
    return hit.promise;
  }

  console.log(`[cache] miss ${itemSeq}`);
  const entry = { at: Date.now(), ttl: DOC_TTL_MS, promise: null };
  const drop = () => { if (docCache.get(itemSeq) === entry) docCache.delete(itemSeq); };

  entry.promise = buildDrugDocument(itemSeq).then(
    (result) => {
      const partial = Object.keys(result.body?.errors ?? {}).length > 0;
      if (partial || (result.status !== 200 && result.status !== 404)) drop();
      else if (result.status === 404) entry.ttl = DOC_MISS_TTL_MS;
      return result;
    },
    (err) => {
      drop();
      throw err;
    }
  );

  if (docCache.size >= DOC_CACHE_MAX) docCache.delete(docCache.keys().next().value); // 가장 오래된 항목 제거
  docCache.set(itemSeq, entry);
  return entry.promise;
}

/* ---------- 바코드 → 품목기준코드 ----------
 * 건강보험심사평가원 의약품표준코드(odcloud)
 *          - 로컬 조회표(data/stdcode-index.json)가 있으면 그것만 사용 (호출 0회)
 *          - 없으면 odcloud 에 1건 직접 조회 (조건 검색이 적용되지 않으면 'filter_unsupported')
 */
async function resolveBarcode(barcode) {
  const tried = [];

  const hiraSource = stdCode.isIndexLoaded() ? 'hira-index' : 'hira-live';
  try {
    const r = hiraSource === 'hira-index'
      ? (() => { const records = stdCode.lookupIndex(barcode); return { status: records.length ? 'found' : 'not_found', records }; })()
      : await stdCode.lookupLive(barcode);
    tried.push({ source: hiraSource, status: r.status });
    if (r.records.length) return { matchedBy: hiraSource, records: r.records, tried };
  } catch (err) {
    tried.push({ source: hiraSource, status: 'error', error: err.message });
  }

  return { matchedBy: null, records: [], tried };
}

// 표준코드 레코드 중 클라이언트에 보여줄 포장 정보 (바코드는 "특정 포장단위"를 가리킨다)
const toPackage = (rec) => rec?.productName === undefined ? null : ({
  productName: rec.productName ?? null,
  entpName: rec.entpName ?? null,
  spec: rec.spec ?? null,
  dosageForm: rec.dosageForm ?? null,
  packType: rec.packType ?? null,
  totalQuantity: rec.totalQuantity ?? null,
  rxOtc: rec.rxOtc ?? null,
  representativeCode: rec.representativeCode ?? null,
  cancelDate: rec.cancelDate ?? null,
});

// 잘못된 약이 매칭된 사고를 막는 재검증: 1) 응답의 바코드 필드 일치 → 2) 상품명 일치(느슨)
function verifyLookup(body, barcode, productName) {
  if (barcodeMatches({ barCode: body.basic.barCode }, barcode)) return { verified: true, verifiedBy: 'barCode' };
  if (productName && namesConsistent(productName, body.itemName)) return { verified: true, verifiedBy: 'name' };
  return { verified: false, verifiedBy: null };
}

const DETAIL_NOTICES = {
  not_found: '약가마스터 의약품표준코드에서 확인된 정보만 제공합니다. 식약처 API에서 해당 품목의 상세 정보를 찾지 못했습니다.',
  excluded_mismatch: '식약처 API의 조회 결과가 이 바코드·상품명과 일치하는지 확인되지 않아 상세 정보를 제외했습니다. 약가마스터에서 확인된 정보만 제공합니다.',
};

const TABOO_CHECK_USAGE =
  'POST /api/barcode/taboo-check 에 JSON 본문 { "barcodes": ["8806...", "8806..."] } 으로 보내거나, ' +
  'GET /api/barcode/taboo-check?barcodes=8806...,8806... 형식으로 요청하세요.';

// GET /api/barcode/taboo-check?barcodes=... (아래 :barcode 라우트보다 먼저 등록해야 함)
app.get('/api/barcode/taboo-check', wrap(tabooCheckFromQuery));

// GET /api/barcode/8806411123459
// 바코드 1개 → 통합 의약품 문서 { status, body } (GET /api/barcode/:barcode 와 easy-guide 가 함께 사용)
async function lookupBarcodeDocument(input) {
  const check = validateBarcode(input);
  if (!check.ok) return reply(400, { message: check.message });

  const found = await resolveBarcode(check.barcode);
  const { tried } = found;

  if (found.records.length === 0) {
    if (tried.some((t) => t.status === 'filter_unsupported')) {
      return reply(503, {
        message: '표준코드 직접 조회 조건이 적용되지 않았습니다. `node scripts/build-stdcode-index.js` 로 조회표를 만든 뒤 다시 시도하세요.',
        barcode: check.barcode, tried,
      });
    }
    const attempted = tried.filter((t) => t.status !== 'skipped');
    if (attempted.length > 0 && attempted.every((t) => t.status === 'error')) {
      return reply(500, { message: '표준코드 조회에 모두 실패했습니다.', barcode: check.barcode, tried });
    }
    return reply(404, {
      message: check.isKoreanDrugCode
        ? '일치하는 의약품을 찾지 못했습니다.'
        : '국내 의약품 표준코드(880으로 시작)가 아닙니다. 일반 상품 바코드는 조회할 수 없습니다.',
      barcode: check.barcode, tried,
    });
  }

  const withSeq = found.records.filter((r) => r.itemSeq);
  if (withSeq.length === 0) {
    return reply(404, {
      message: '표준코드는 확인되었으나 품목기준코드가 없어 의약품 정보를 연결할 수 없습니다.',
      barcode: check.barcode, package: toPackage(found.records[0]), tried,
    });
  }

  // 같은 바코드가 여러 품목에 매칭되는 경우는 드물지만, 첫 번째를 통합하고 후보 전체를 함께 제공
  const itemSeqs = [...new Set(withSeq.map((r) => r.itemSeq))];
  const { status, body } = await getDrugDocument(itemSeqs[0]);
  if (status !== 200 && status !== 404) return reply(status, { ...body, barcode: check.barcode, tried });

  const primary = withSeq.find((r) => r.itemSeq === itemSeqs[0]);

  // 식약처 상세 정보는 "이 바코드의 약과 관련 있다고 확인된 경우에만" 출력한다.
  //  - included          : 식약처 정보가 있고, 바코드 필드 또는 상품명으로 같은 약임이 확인됨
  //  - not_found         : 식약처 API 에 해당 품목이 없음
  //  - excluded_mismatch : 식약처 정보는 있으나 같은 약인지 확인되지 않아 제외
  // included 가 아니면 약가마스터에서 확인된 정보(품목명·업체명·포장 정보)만 반환한다.
  let detail = 'included';
  let v = { verified: false, verifiedBy: null };
  if (status === 404) {
    detail = 'not_found';
  } else {
    v = verifyLookup(body, check.barcode, primary.productName);
    if (!v.verified) detail = 'excluded_mismatch';
  }

  const doc = detail === 'included'
    ? body
    : {
        ...toUnified({
          itemSeq: primary.itemSeq,
          itemName: primary.productName ?? null,
          entpName: primary.entpName ?? null,
          sources: ['hira'],
        }),
        errors: body.errors ?? {},
      };

  // 쉬운 복약 안내: 여기서는 만들지 않고(Gemini 호출 없음), easy-guide 엔드포인트로 이미 만들어 둔 결과만 넣는다.
  // 캐시된 문서 객체를 바꾸지 않도록 복사해서 넣는다.
  const easy = detail === 'included' ? peekEasyText(doc.itemSeq, doc.guide) : null;
  const out = easy ? { ...doc, guide: { ...doc.guide, easyText: easy.easyText } } : doc;

  return reply(200, {
    ...out,
    ...(detail !== 'included' && { notice: DETAIL_NOTICES[detail] }),
    lookup: {
      barcode: check.barcode,
      matchedBy: found.matchedBy,
      verified: v.verified,
      verifiedBy: v.verifiedBy,
      detail,
      candidates: itemSeqs.map((seq) => ({ itemSeq: seq, itemName: seq === doc.itemSeq ? doc.itemName : null })),
      package: toPackage(primary),
    },
  });
}

app.get('/api/barcode/:barcode', wrap(async (req, res) => {
  // "taboo-check{...}" 처럼 병용금기 확인 요청이 경로에 잘못 붙어 온 경우 사용법 안내
  if (req.params.barcode.startsWith('taboo-check')) {
    return res.status(400).json({ message: `병용금기 확인 요청 형식이 올바르지 않습니다. ${TABOO_CHECK_USAGE}` });
  }
  const { status, body } = await lookupBarcodeDocument(req.params.barcode);
  res.status(status).json(body);
}));

/* ---------- 쉬운 복약 안내 (Gemini) ----------
 * GET /api/barcode/8806411123459/easy-guide
 * e약은요 복약 정보(효능·복용법·경고·주의사항·상호작용·부작용)를 Gemini 로 쉽게 다시 쓴 글을 돌려준다. (lib/easyGuide.js)
 *  - 식약처 상세 정보가 이 바코드의 약으로 확인된 경우(lookup.detail = included)에만 만든다.
 *  - 처음 요청한 약은 몇 초 걸릴 수 있다. 결과는 7일간 보관하고, 이후 바코드 조회의 guide.easyText 에도 들어간다.
 */
const EASY_GUIDE_MESSAGES = {
  no_source: 'e약은요 복약 정보가 없는 의약품이라 쉬운 안내를 만들 수 없습니다.',
  not_available: '식약처 복약 정보가 이 바코드의 의약품으로 확인되지 않아 쉬운 안내를 만들지 않았습니다.',
  not_configured: 'Gemini API 키가 설정되지 않았습니다. 서버 .env 에 GEMINI_API_KEY 를 추가하세요.',
  rejected: '요약 결과가 원문과 달라(숫자·항목 등) 제외했습니다. 원문 복약 정보를 확인하세요.',
  error: '쉬운 안내를 만들지 못했습니다. 잠시 후 다시 시도하세요.',
};
const EASY_GUIDE_HTTP = { ok: 200, no_source: 200, not_available: 200, rejected: 200, not_configured: 503, error: 502 };

app.get('/api/barcode/:barcode/easy-guide', wrap(async (req, res) => {
  const { status, body } = await lookupBarcodeDocument(req.params.barcode);
  if (status !== 200) return res.status(status).json(body); // 바코드 오류·의약품 없음 등은 바코드 조회와 같은 응답

  const base = { barcode: body.lookup?.barcode ?? null, itemSeq: body.itemSeq, itemName: body.itemName };
  const e = body.lookup?.detail === 'included'
    ? await getEasyText(body.itemSeq, body.guide)
    : { easyText: null, status: 'not_available' };

  res.status(EASY_GUIDE_HTTP[e.status] ?? 502).json({
    ...base,
    status: e.status,
    guide: { easyText: e.easyText },
    ...(e.status !== 'ok' && { message: EASY_GUIDE_MESSAGES[e.status] ?? e.status }),
    ...(e.problems?.length && { problems: e.problems }),
    ...(e.error && { error: e.error }),
  });
}));

/* ----------  여러 의약품(바코드) 간 병용금기 확인 ---------- */

// 동시 실행 개수를 제한한 map (포털 동시 호출이 몰리지 않도록)
async function mapLimit(list, limit, fn) {
  const out = new Array(list.length);
  let next = 0;
  const worker = async () => {
    while (next < list.length) {
      const i = next++;
      out[i] = await fn(list[i], i);
    }
  };
  await Promise.all(Array.from({ length: Math.min(limit, list.length) }, worker));
  return out;
}

/* 품목별 병용금기 "전체" 목록
 * buildDrugDocument 의 dur.taboo 는 100건까지만 받으므로, 판정에는 모든 페이지를 받아서 쓴다.
 *  - 품목기준코드별로 24시간 메모리 캐시 (실패는 보관하지 않음)
 *  - 전체 페이지가 TABOO_MAX_PAGES 를 넘으면 첫 페이지만 쓰고 complete=false
 *    (itemSeq 조건이 무시되어 전체 목록이 오는 경우도 이 경로로 안전하게 빠진다)
 *  - 행은 있는데 이 품목의 행이 하나도 없으면(필드명 변경·조건 무시 등) 판단할 수 없으므로 complete=false
 */
const TABOO_PAGE_SIZE = 100;
const TABOO_MAX_PAGES = Number(process.env.TABOO_MAX_PAGES ?? 30);
const tabooCache = new Map(); // itemSeq -> { at, promise }

async function fetchAllTaboo(itemSeq) {
  const page = (n) => fetchList('dur', OPS.durTaboo, { itemSeq, pageNo: String(n), numOfRows: String(TABOO_PAGE_SIZE) });
  const first = await page(1);
  const pages = Math.max(1, Math.ceil(first.totalCount / TABOO_PAGE_SIZE));
  let items = first.items;
  let complete = pages <= TABOO_MAX_PAGES;
  if (complete && pages > 1) {
    const rest = await mapLimit(Array.from({ length: pages - 1 }, (_, i) => i + 2), 3, page);
    items = items.concat(...rest.map((r) => r.items));
  }
  const wanted = String(itemSeq);
  const rows = items.filter((t) => String(t.itemSeq) === wanted);
  if (items.length > 0 && rows.length === 0) complete = false;
  return { rows, complete, totalCount: first.totalCount };
}

function getAllTaboo(itemSeq) {
  const hit = tabooCache.get(itemSeq);
  if (hit && Date.now() - hit.at < DOC_TTL_MS) return hit.promise;
  const entry = { at: Date.now(), promise: null };
  entry.promise = fetchAllTaboo(itemSeq).catch((err) => {
    if (tabooCache.get(itemSeq) === entry) tabooCache.delete(itemSeq);
    throw err;
  });
  if (tabooCache.size >= DOC_CACHE_MAX) tabooCache.delete(tabooCache.keys().next().value);
  tabooCache.set(itemSeq, entry);
  return entry.promise;
}

// 병용금기를 확인할 수 없는 사유 → 안내 문구 (모두 "수동 확인 필요")
const MANUAL_CHECK_MESSAGES = {
  invalid_barcode: '바코드 형식이 올바르지 않아 병용금기를 확인할 수 없습니다. 입력을 확인하거나 의사·약사에게 직접 확인하세요.',
  not_drug_barcode: '국내 의약품 표준코드(880으로 시작)가 아니어서 병용금기를 확인할 수 없습니다. 수동 확인이 필요합니다.',
  barcode_not_found: '바코드에 해당하는 의약품을 찾지 못해 병용금기를 확인할 수 없습니다. 수동 확인이 필요합니다.',
  lookup_error: '표준코드 조회에 실패해 병용금기를 확인하지 못했습니다. 잠시 후 다시 시도하거나 수동으로 확인하세요.',
  no_item_seq: '품목기준코드가 없어 식약처 정보와 연결할 수 없습니다. 병용금기는 수동 확인이 필요합니다.',
  mfds_not_found: '식약처 API에 이 의약품 정보가 없어 병용금기를 확인할 수 없습니다. 의사·약사를 통해 수동으로 확인해야 합니다.',
  mfds_mismatch: '식약처 정보가 이 바코드의 의약품과 같은 약인지 확인되지 않아 판정에서 제외했습니다. 수동 확인이 필요합니다.',
  mfds_error: '식약처 API 호출에 실패해 병용금기를 확인하지 못했습니다. 잠시 후 다시 시도하거나 수동으로 확인하세요.',
  taboo_error: '병용금기 정보 조회에 실패했습니다. 잠시 후 다시 시도하거나 수동으로 확인하세요.',
  taboo_incomplete: '이 의약품의 병용금기 목록을 모두 확인하지 못했습니다. 발견된 금기 외에도 금기가 있을 수 있어 수동 확인이 필요합니다.',
};

// 바코드 1개 → 판정에 쓸 의약품 정보. 확인할 수 없으면 checkable=false + reason
async function identifyForTaboo(input) {
  const check = validateBarcode(input);
  const base = { input: input == null ? null : String(input), barcode: check.ok ? check.barcode : null, itemSeq: null, itemName: null, entpName: null };
  const manual = (reason, extra = {}) => ({ ...base, ...extra, checkable: false, reason });

  if (!check.ok) return manual('invalid_barcode');

  const found = await resolveBarcode(check.barcode);
  if (found.records.length === 0) {
    if (found.tried.some((t) => t.status === 'error' || t.status === 'filter_unsupported')) return manual('lookup_error');
    return manual(check.isKoreanDrugCode ? 'barcode_not_found' : 'not_drug_barcode');
  }

  const primary = found.records.find((r) => r.itemSeq);
  if (!primary) {
    return manual('no_item_seq', { itemName: found.records[0].productName ?? null, entpName: found.records[0].entpName ?? null });
  }
  const info = { itemSeq: primary.itemSeq, itemName: primary.productName ?? null, entpName: primary.entpName ?? null };

  let doc;
  try {
    doc = await getDrugDocument(primary.itemSeq);
  } catch {
    return manual('mfds_error', info);
  }
  if (doc.status === 404) return manual('mfds_not_found', info);
  if (doc.status !== 200) return manual('mfds_error', info);
  if (!verifyLookup(doc.body, check.barcode, primary.productName).verified) return manual('mfds_mismatch', info);
  info.itemName = doc.body.itemName ?? info.itemName;
  info.entpName = doc.body.entpName ?? info.entpName;

  let taboo;
  try {
    taboo = await getAllTaboo(primary.itemSeq);
  } catch {
    return manual('taboo_error', info);
  }
  // 품목 단위 금기 목록에 없는 제품도 있어, 성분명으로도 대조할 수 있게 성분을 함께 넘긴다
  const ingredientTexts = ingredientTextsFromDoc(doc.body).filter((t) => typeof t === 'string');
  const ingredients = extractIngredientNames(ingredientTexts);
  return { ...base, ...info, checkable: true, reason: taboo.complete ? null : 'taboo_incomplete', taboo, ingredients, ingredientTexts };
}

const TABOO_CHECK_MAX = 20;

// POST /api/barcode/taboo-check   { "barcodes": ["8806723002343", "8806723002602"] }
app.post('/api/barcode/taboo-check', wrap(async (req, res) => {
  const list = req.body?.barcodes;
  if (!Array.isArray(list)) return res.status(400).json({ message: `barcodes 배열이 필요합니다. ${TABOO_CHECK_USAGE}` });
  await runTabooCheck(list, res);
}));

// 같은 판정을 GET 으로도 제공 (브라우저 주소창·간단한 테스트용)
//   ?barcodes=a,b,c  또는  ?barcodes=a&barcodes=b
function tabooCheckFromQuery(req, res) {
  const raw = [req.query.barcodes ?? []].flat();
  const list = raw.flatMap((v) => String(v).split(',')).map((v) => v.trim()).filter(Boolean);
  return runTabooCheck(list, res);
}

// 바코드 목록 → 병용금기 판정 { status, body } (taboo-check GET/POST 가 함께 사용)
async function computeTabooCheck(list) {
  if (list.length < 2) {
    return reply(400, { message: `바코드를 2개 이상 보내야 합니다. ${TABOO_CHECK_USAGE}` });
  }
  if (list.length > TABOO_CHECK_MAX) {
    return reply(400, { message: `한 번에 최대 ${TABOO_CHECK_MAX}개까지 확인할 수 있습니다.` });
  }

  // DUR 성분정보 병용금기 전체 목록 (실패해도 품목 목록만으로 판정을 계속하고, 확정할 수 없는 쌍은 unknown)
  const tablePromise = getIngredientTaboo().catch((err) => {
    console.error(`[irdnt] 성분 병용금기 조회 실패: ${err.message}`);
    return { error: err.message };
  });

  const found = await mapLimit(list, 4, (b) => identifyForTaboo(b).catch((err) => {
    console.error(err);
    return { input: String(b), barcode: null, itemSeq: null, itemName: null, entpName: null, checkable: false, reason: 'mfds_error' };
  }));

  const tableResult = await tablePromise;
  const table = tableResult.error ? null : tableResult;
  // 성분 금기 목록을 모두 받았으면 품목 금기 목록이 일부만 수신된 것은 판정에 영향이 없다
  if (table?.complete) for (const d of found) if (d.reason === 'taboo_incomplete') d.reason = null;

  // 같은 품목이 여러 번 입력되면 처음 것만 판정에 쓰고 나머지는 duplicateOf 로 표시
  const firstIndexBySeq = new Map();
  const drugs = found.map((d, index) => {
    let duplicateOf = null;
    if (d.itemSeq) {
      if (firstIndexBySeq.has(d.itemSeq)) duplicateOf = firstIndexBySeq.get(d.itemSeq);
      else firstIndexBySeq.set(d.itemSeq, index);
    }
    const status = !d.checkable ? 'manual_check' : d.reason ? 'partial' : 'checked';
    return {
      index,
      input: d.input,
      barcode: d.barcode,
      itemSeq: d.itemSeq,
      itemName: d.itemName,
      entpName: d.entpName,
      ingredients: d.ingredients ?? null,
      status,
      reason: d.reason,
      message: d.reason ? MANUAL_CHECK_MESSAGES[d.reason] : null,
      duplicateOf,
    };
  });

  const brief = (d) => ({ index: d.index, barcode: d.barcode, itemSeq: d.itemSeq, itemName: d.itemName });
  const pairs = [];
  for (let i = 0; i < drugs.length; i++) {
    for (let j = i + 1; j < drugs.length; j++) {
      const a = drugs[i];
      const b = drugs[j];
      if (a.duplicateOf != null || b.duplicateOf != null) continue; // 중복 입력은 원본 쪽에서 판정
      const r = found[i].checkable && found[j].checkable ? checkPair(found[i], found[j], table) : { result: 'unknown' };
      pairs.push({ a: brief(a), b: brief(b), ...r });
    }
  }

  const conflicts = pairs.filter((p) => p.result === 'taboo');
  const manualCheck = drugs.filter((d) => d.status !== 'checked' && d.duplicateOf == null).map((d) => ({
    index: d.index, barcode: d.barcode ?? d.input, itemName: d.itemName, reason: d.reason, message: d.message,
  }));

  // 두 약 모두 식별됐는데도 판정하지 못한 쌍 (성분 정보 부족, 성분 금기 목록 조회 실패 등)
  const manualIdx = new Set(manualCheck.map((m) => m.index));
  const uncheckedPairs = pairs
    .filter((p) => p.result === 'unknown' && !manualIdx.has(p.a.index) && !manualIdx.has(p.b.index))
    .map((p) => ({
      a: p.a, b: p.b,
      message: `${p.a.itemName ?? p.a.barcode} 와 ${p.b.itemName ?? p.b.barcode} 의 병용금기 여부를 확인하지 못했습니다. 수동 확인이 필요합니다.`,
    }));

  const drugText = `${manualCheck.length}개 의약품은 식약처 정보로 병용금기를 확인할 수 없`;
  const pairText = `${uncheckedPairs.length}개 조합은 병용금기 여부를 판정하지 못해`;
  const pendingHead = manualCheck.length && uncheckedPairs.length ? `${drugText}고, ${pairText}`
    : manualCheck.length ? `${drugText}어` : uncheckedPairs.length ? pairText : '';
  const pendingText = pendingHead ? `${pendingHead} 의사·약사를 통한 수동 확인이 필요합니다.` : '';

  let status;
  let message;
  if (conflicts.length) {
    status = 'taboo';
    message = `병용금기에 해당하는 조합이 ${conflicts.length}건 있습니다. 함께 복용하지 말고 의사·약사와 상의하세요.`;
    if (pendingText) message += ` 또한 ${pendingText}`;
  } else if (pendingText) {
    status = 'manual_check';
    message = `확인된 병용금기는 없지만, ${pendingText}`;
  } else {
    status = 'no_taboo';
    message = '입력한 의약품 사이에 식약처 DUR 병용금기 정보가 없습니다.';
  }

  return reply(200, {
    status,
    message,
    notice: '식약처 DUR 병용금기 기준의 참고 정보입니다. 효능군 중복·연령·임부 금기 등은 포함하지 않으며, 복용 판단은 의사·약사와 상의하세요.',
    ingredientTable: table
      ? { status: table.complete ? 'ok' : 'incomplete', rows: table.rows.length, loadedAt: table.loadedAt }
      : { status: 'error', message: `DUR 성분정보 조회 실패: ${tableResult.error}` },
    summary: { total: drugs.length, checked: drugs.filter((d) => d.status === 'checked').length, conflicts: conflicts.length, manualCheck: manualCheck.length, uncheckedPairs: uncheckedPairs.length },
    drugs,
    conflicts,
    manualCheck,
    uncheckedPairs,
    pairs,
  });
}

async function runTabooCheck(list, res) {
  const { status, body } = await computeTabooCheck(list);
  res.status(status).json(body);
}

// JSON 본문 오류를 HTML 대신 JSON 으로 응답
app.use((err, req, res, next) => {
  if (err.type === 'entity.parse.failed') return res.status(400).json({ message: '요청 본문이 올바른 JSON이 아닙니다.' });
  if (err.type === 'entity.too.large') return res.status(413).json({ message: '요청 본문이 너무 큽니다.' });
  next(err);
});

app.listen(PORT, () => console.log(`http://localhost:${PORT}`));
 