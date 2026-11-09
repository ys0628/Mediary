/**
 * 건강보험심사평가원_약가마스터_의약품표준코드 (공공데이터포털 15067462, odcloud API)
 *   표준코드(13자리 바코드) ↔ 품목기준코드 매핑 + 포장 정보(약품규격·포장형태·제품총수량 등)
 *
 * 이 API 는 data.go.kr 의 일반 서비스(apis.data.go.kr)와 달리
 *   - Base URL  : https://api.odcloud.kr/api
 *   - 분기(스냅샷)마다 엔드포인트가 새로 생김 : /15067462/v1/uddi:<uuid>   (swagger 에서 자동 탐색)
 *   - 파라미터  : page, perPage, returnType, serviceKey  (+ odcloud 공통 조건검색 cond[필드::EQ])
 *   - 응답      : { page, perPage, totalCount, currentCount, matchCount, data: [ {한글필드: 값} ] }
 *
 * 조회 방법 두 가지
 *   1) lookupLive  : cond[표준코드::EQ]=바코드 로 1건 직접 조회 (swagger 에 명시되지 않은 odcloud 공통 기능이라
 *                    적용 여부를 결과로 판별한다. 무시되면 status 'filter_unsupported')
 *   2) lookupIndex : scripts/build-stdcode-index.js 로 전체를 내려받아 만든 로컬 조회표 (호출 0회)
 */
const fs = require('fs');
const path = require('path');

const API_BASE = 'https://api.odcloud.kr/api';
const SWAGGER_URL = 'https://infuser.odcloud.kr/oas/docs?namespace=15067462/v1';
// 자동 탐색에 실패했을 때 쓰는 값 (2026-08-31 스냅샷). STDCODE_ENDPOINT 환경변수로 고정할 수도 있다.
const FALLBACK_PATH = '/15067462/v1/uddi:8116acc9-2f07-4a1f-bec0-ddc8047bec3e';
const DAY_MS = 24 * 60 * 60 * 1000;

const INDEX_FILE = process.env.STDCODE_INDEX_FILE || path.join(__dirname, '..', 'data', 'stdcode-index.json');

const serviceKey = () => process.env.ODCLOUD_SERVICE_KEY || process.env.SERVICE_KEY;
const toArr = (v) => (Array.isArray(v) ? v : []);

/* ---------- HTTP ---------- */

async function getJson(url) {
  const res = await fetch(url);
  const text = await res.text();
  if (!res.ok) throw new Error(`odcloud ${res.status}: ${text.slice(0, 200)}`);
  let json;
  try {
    json = JSON.parse(text);
  } catch {
    throw new Error(`JSON이 아닌 응답: ${text.slice(0, 200)}`);
  }
  // odcloud 오류 형식: { code: -4, msg: "등록되지 않은 인증키 입니다." }
  if (typeof json.code === 'number' && json.code < 0) throw new Error(`odcloud 오류 [${json.code}] ${json.msg}`);
  return json;
}

/* ---------- 최신 스냅샷 엔드포인트 ---------- */

// "…_10/01/2021" (MM/DD/YYYY) 또는 "…_20260831" (YYYYMMDD) → YYYYMMDD
function summaryDate(summary = '') {
  const m1 = summary.match(/(\d{2})\/(\d{2})\/(\d{4})\s*$/);
  if (m1) return `${m1[3]}${m1[1]}${m1[2]}`;
  const m2 = summary.match(/(\d{8})\s*$/);
  return m2 ? m2[1] : '';
}

let endpointCache = null;

async function resolveEndpoint() {
  if (process.env.STDCODE_ENDPOINT) return process.env.STDCODE_ENDPOINT;
  if (endpointCache && Date.now() - endpointCache.at < DAY_MS) return endpointCache.path;
  try {
    const spec = await getJson(SWAGGER_URL); // 인증키 불필요
    const latest = Object.entries(spec.paths ?? {})
      .map(([p, v]) => ({ p, date: summaryDate(v?.get?.summary) }))
      .filter((e) => e.date)
      .sort((a, b) => (a.date < b.date ? 1 : -1))[0];
    if (latest) {
      endpointCache = { at: Date.now(), path: latest.p, date: latest.date };
      return latest.p;
    }
  } catch (err) {
    console.warn(`[stdcode] 최신 엔드포인트 탐색 실패 → 기본값 사용: ${err.message}`);
  }
  return FALLBACK_PATH;
}

/* ---------- 레코드 정규화 ---------- */

// 스냅샷마다 컬럼명이 조금씩 다르다 (전문일반 / 전문_일반 / 전문일반구분 등)
const pick = (row, ...keys) => {
  for (const k of keys) if (row[k] != null && row[k] !== '') return row[k];
  return null;
};

function toRecord(row) {
  const seq = row['품목기준코드'];
  return {
    barcode: String(row['표준코드']),
    itemSeq: seq ? String(seq) : null, // 품목기준코드가 없는 행은 의약품 정보와 연결할 수 없다
    productName: pick(row, '한글상품명'),
    entpName: pick(row, '업체명'),
    spec: pick(row, '약품규격'),
    dosageForm: pick(row, '제형구분'),
    packType: pick(row, '포장형태'),
    totalQuantity: row['제품총수량'] ?? null,
    rxOtc: pick(row, '전문일반구분', '전문_일반', '전문일반'),
    representativeCode: row['대표코드'] != null ? String(row['대표코드']) : null,
    cancelDate: pick(row, '취소일자'),
  };
}

const RECORD_FIELDS = ['itemSeq', 'productName', 'entpName', 'spec', 'dosageForm', 'packType',
  'totalQuantity', 'rxOtc', 'representativeCode', 'cancelDate'];

/* ---------- 1) 직접 조회 ---------- */

const liveCache = new Map(); // barcode -> { at, value }

async function fetchPage(endpoint, page, perPage, extra = {}) {
  const params = new URLSearchParams({
    serviceKey: serviceKey(), page: String(page), perPage: String(perPage), returnType: 'JSON', ...extra,
  });
  return getJson(`${API_BASE}${endpoint}?${params}`);
}

async function lookupLive(barcode) {
  const hit = liveCache.get(barcode);
  if (hit && Date.now() - hit.at < DAY_MS) return hit.value;

  const endpoint = await resolveEndpoint();
  const json = await fetchPage(endpoint, 1, 20, { 'cond[표준코드::EQ]': barcode });

  // 일치하는 행만 채택한다. (조건이 무시되면 엉뚱한 첫 페이지가 오므로 반드시 다시 확인)
  const records = toArr(json.data).filter((r) => String(r['표준코드']) === barcode).map(toRecord);
  const matchCount = Number(json.matchCount ?? json.totalCount ?? 0);

  let value;
  if (records.length) value = { status: 'found', records };
  // 일치 건수는 있다고 하는데 받은 행에 해당 코드가 없다 = cond 조건이 적용되지 않았다
  else if (matchCount > 0) value = { status: 'filter_unsupported', records: [] };
  else value = { status: 'not_found', records: [] };

  if (value.status !== 'filter_unsupported') liveCache.set(barcode, { at: Date.now(), value });
  return value;
}

/* ---------- 2) 로컬 조회표 ---------- */

let index = null;
let meta = null;

function loadIndex() {
  try {
    const json = JSON.parse(fs.readFileSync(INDEX_FILE, 'utf8'));
    index = new Map(Object.entries(json.map ?? {}));
    meta = { builtAt: json.builtAt ?? null, endpoint: json.endpoint ?? null, count: index.size };
    console.log(`[stdcode] 조회표 로드: ${index.size}건 (${meta.builtAt ?? '시각 미상'})`);
  } catch (err) {
    index = null;
    meta = null;
    console.warn(`[stdcode] 조회표 없음 (${INDEX_FILE}): ${err.code ?? err.message}`);
  }
}

loadIndex();

function lookupIndex(barcode) {
  return (index?.get(barcode) ?? []).map((r) => ({ barcode, ...Object.fromEntries(RECORD_FIELDS.map((k) => [k, null])), ...r }));
}

module.exports = {
  lookupLive, lookupIndex, isIndexLoaded: () => index !== null, indexInfo: () => meta, reloadIndex: loadIndex,
  // 조회표 생성 스크립트용
  resolveEndpoint, fetchPage, toRecord, RECORD_FIELDS, INDEX_FILE,
};
