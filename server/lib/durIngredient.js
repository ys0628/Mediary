/**
 * DUR 성분정보 - 성분 병용금기 전체 목록 (DURIrdntInfoService03)
 *
 * 품목 단위 병용금기 목록(DURPrdlstInfoService03)에는 모든 제품이 들어 있지 않다.
 * 금기의 기준인 "성분 조합" 목록은 크지 않으므로 전체를 받아 메모리에 두고 대조한다.
 *  - 24시간마다 새로 받는다 (IRDNT_TTL_MS). 실패하면 보관하지 않고 다음 요청에서 다시 시도한다.
 *  - 페이지가 IRDNT_MAX_PAGES 를 넘으면 complete=false (판정에서 '금기 없음'을 확정하지 않음)
 *  - 삭제된 항목(DEL_YN)은 제외한다.
 */
const { callApi, toArray } = require('./dataGo');
const { normalizeItems } = require('./normalize');
const { OPS } = require('./ops');

const PAGE_SIZE = 100;
const MAX_PAGES = Number(process.env.IRDNT_MAX_PAGES ?? 100);
const TTL_MS = Number(process.env.IRDNT_TTL_MS ?? 24 * 60 * 60 * 1000);

let cache = null; // { at, promise }

async function fetchPage(pageNo) {
  const body = await callApi('irdnt', OPS.irdntTaboo, { pageNo: String(pageNo), numOfRows: String(PAGE_SIZE) });
  return { totalCount: Number(body.totalCount ?? 0), items: normalizeItems(toArray(body.items), { service: 'irdnt' }) };
}

const isDeleted = (t) => {
  const v = String(t.delYn ?? '').trim();
  return v === '삭제' || v.toUpperCase() === 'Y';
};

async function fetchAll() {
  const first = await fetchPage(1);
  const pages = Math.max(1, Math.ceil(first.totalCount / PAGE_SIZE));
  const complete = pages <= MAX_PAGES;
  let items = first.items;
  for (let p = 2; p <= Math.min(pages, MAX_PAGES); p += 3) {
    const batch = await Promise.all([p, p + 1, p + 2].filter((n) => n <= Math.min(pages, MAX_PAGES)).map(fetchPage));
    for (const b of batch) items = items.concat(b.items);
  }
  const rows = items.filter((t) => !isDeleted(t));
  console.log(`[irdnt] 성분 병용금기 ${rows.length}건 로드 (전체 ${first.totalCount}건${complete ? '' : ', 일부만 수신'})`);
  return { rows, complete: complete && items.length >= first.totalCount, totalCount: first.totalCount, loadedAt: new Date().toISOString() };
}

function getIngredientTaboo() {
  if (cache && Date.now() - cache.at < TTL_MS) return cache.promise;
  const entry = { at: Date.now(), promise: null };
  entry.promise = fetchAll().catch((err) => {
    if (cache === entry) cache = null;
    throw err;
  });
  cache = entry;
  return entry.promise;
}

module.exports = { getIngredientTaboo, fetchPage };
