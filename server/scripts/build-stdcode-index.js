/**
 * 건강보험심사평가원 의약품표준코드(odcloud) 전체를 내려받아 로컬 조회표를 만든다.
 *   실행:  node scripts/build-stdcode-index.js
 *   결과:  data/stdcode-index.json   (바코드 → 품목기준코드 + 포장 정보)
 *
 * - 최신 스냅샷 엔드포인트를 swagger 에서 자동으로 찾는다.
 * - 한 번에 perPage(기본 1000)건씩 받으므로 호출 수는 전체 건수 / 1000 수준이다.
 *   서버가 perPage 상한을 더 낮게 적용해도 끝까지 순회한다.
 * - 새 스냅샷은 분기마다 올라오므로 분기에 한 번 다시 실행하면 충분하다.
 *   STDCODE_PER_PAGE 환경변수로 페이지 크기를 바꿀 수 있다.
 */
require('dotenv').config();
const fs = require('fs');
const path = require('path');
const { resolveEndpoint, fetchPage, toRecord, RECORD_FIELDS, INDEX_FILE } = require('../lib/stdCode');

const PER_PAGE = Number(process.env.STDCODE_PER_PAGE ?? 1000);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function getPage(endpoint, page) {
  for (let attempt = 1; attempt <= 3; attempt++) {
    try {
      return await fetchPage(endpoint, page, PER_PAGE);
    } catch (err) {
      console.warn(`  page ${page} 실패 (${attempt}/3): ${err.message}`);
      if (attempt === 3) throw err;
      await sleep(1000 * attempt);
    }
  }
}

async function main() {
  const endpoint = await resolveEndpoint();
  console.log(`엔드포인트: ${endpoint}`);

  const map = {};
  let scanned = 0;
  let noSeq = 0;
  let total = Infinity;

  for (let page = 1; scanned < total; page++) {
    const json = await getPage(endpoint, page);
    total = Number(json.totalCount ?? 0);
    const rows = Array.isArray(json.data) ? json.data : [];
    if (rows.length === 0) break;

    for (const row of rows) {
      scanned++;
      if (!row['표준코드']) continue;
      const { barcode, ...rec } = toRecord(row);
      if (!rec.itemSeq) noSeq++;
      // null 은 저장하지 않아 파일 크기를 줄인다 (조회 시 null 로 복원)
      const compact = Object.fromEntries(RECORD_FIELDS.filter((k) => rec[k] != null).map((k) => [k, rec[k]]));
      (map[barcode] ??= []).push(compact);
    }
    console.log(`  page ${page}: ${scanned}/${total}`);
    await sleep(100);
  }

  if (scanned < total) console.warn(`경고: 전체 ${total}건 중 ${scanned}건만 받았습니다.`);
  const count = Object.keys(map).length;
  if (count === 0) throw new Error('표준코드가 한 건도 없습니다. 인증키/활용신청 상태와 응답 형식을 확인하세요.');

  fs.mkdirSync(path.dirname(INDEX_FILE), { recursive: true });
  const tmp = `${INDEX_FILE}.tmp`;
  fs.writeFileSync(tmp, JSON.stringify({ builtAt: new Date().toISOString(), endpoint, totalRows: scanned, count, map }));
  fs.renameSync(tmp, INDEX_FILE);
  console.log(`저장 완료: 표준코드 ${count}건 (품목기준코드 없는 행 ${noSeq}건) → ${INDEX_FILE}`);
}

main().catch((err) => { console.error(err); process.exit(1); });
