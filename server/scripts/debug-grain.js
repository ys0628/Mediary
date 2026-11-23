/**
 * 의약품 낱알식별 연동 진단용
 *   node scripts/debug-grain.js 8806439037301 [다른 바코드 또는 품목기준코드 ...]
 * 낱알식별 API 응답 형태(필드명·건수·item_seq 조건 적용 여부), 통합 응답에 들어갈 appearance·image,
 * 그리고 사진 URL 이 실제로 열리는지(HTTP 상태·형식·크기)를 출력한다. (인증키는 출력하지 않음)
 */
require('dotenv').config();
const { callApi, toArray } = require('../lib/dataGo');
const { normalizeItems, toServiceParams, mergeBySeq } = require('../lib/normalize');
const { toUnified } = require('../lib/unify');
const { OPS } = require('../lib/ops');
const { validateBarcode } = require('../lib/barcode');
const stdCode = require('../lib/stdCode');

async function list(service, op, itemSeq) {
  const body = await callApi(service, op, toServiceParams(service, { itemSeq, numOfRows: '10' }));
  const raw = toArray(body.items);
  return { totalCount: Number(body.totalCount ?? 0), raw, items: normalizeItems(raw, { service }) };
}

// 사진 URL 이 실제로 열리는지 확인 (본문은 받지 않음)
async function checkImage(url) {
  if (!url) return '(URL 없음)';
  try {
    const res = await fetch(url, { method: 'GET', redirect: 'follow' });
    const type = res.headers.get('content-type');
    const size = res.headers.get('content-length');
    res.body?.cancel?.();
    return `HTTP ${res.status}, ${type ?? '형식 미상'}${size ? `, ${size} bytes` : ''}${res.redirected ? `, 리다이렉트 → ${res.url}` : ''}`;
  } catch (e) {
    return `열기 실패: ${e.message}`;
  }
}

async function toItemSeq(input) {
  const v = validateBarcode(input);
  if (!v.ok) return /^\d{9}$/.test(String(input)) ? { itemSeq: String(input), name: '(품목기준코드 입력)' } : null;
  const r = stdCode.isIndexLoaded() ? { records: stdCode.lookupIndex(v.barcode) } : await stdCode.lookupLive(v.barcode);
  const rec = r.records.find((x) => x.itemSeq);
  return rec ? { itemSeq: rec.itemSeq, name: rec.productName } : null;
}

async function main() {
  const inputs = process.argv.slice(2);
  if (!inputs.length) return console.log('사용법: node scripts/debug-grain.js <바코드 또는 품목기준코드> ...');

  for (const input of inputs) {
    console.log(`\n=== ${input}`);
    const id = await toItemSeq(input);
    if (!id) { console.log('품목기준코드를 찾지 못했습니다.'); continue; }
    console.log(`itemSeq=${id.itemSeq} ${id.name}`);

    let grain;
    try {
      grain = await list('grain', OPS.grainList, id.itemSeq);
    } catch (e) {
      console.log(`낱알식별 조회 실패 (오퍼레이션 ${OPS.grainList}): ${e.message}`);
      console.log('→ 활용신청 승인 여부와 포털 상세기능의 오퍼레이션명을 확인해 GRAIN_OP 환경변수로 지정하세요.');
      continue;
    }
    const own = grain.items.filter((t) => t.itemSeq === id.itemSeq);
    console.log(`낱알식별: totalCount=${grain.totalCount}, ${grain.items.length}행 중 이 품목 ${own.length}행` +
      (grain.items.length && !own.length ? '  ← item_seq 조건이 적용되지 않았을 수 있음' : ''));
    console.log('원본 필드명:', Object.keys(grain.raw[0] ?? {}).join(', ') || '(행 없음)');

    // 서버와 같은 방식으로 병합 → 통합 응답의 image / appearance
    const easy = await list('easydrug', OPS.easyList, id.itemSeq).catch(() => ({ items: [] }));
    const merged = mergeBySeq({ easydrug: easy.items.filter((t) => t.itemSeq === id.itemSeq), grain: own });
    const base = merged.find((m) => m.itemSeq === id.itemSeq);
    const doc = base ? toUnified(base) : null;
    console.log('appearance:', JSON.stringify(doc?.appearance ?? null));
    const x = doc?.extra ?? {};
    console.log('extra (낱알식별):', JSON.stringify({
      printBack: x.printBack, colorBack: x.colorBack, lineFront: x.lineFront, lineBack: x.lineBack,
      lengthLong: x.lengthLong, lengthShort: x.lengthShort, thickness: x.thickness,
      markFront: x.markFront, markFrontDescription: x.markFrontDescription, markFrontImage: x.markFrontImage,
      formName: x.formName, classCode: x.classCode, stdCode: x.stdCode, imageRegistDate: x.imageRegistDate,
    }));
    const left = Object.keys(own[0] ?? {}).filter((k) => /[A-Z]{2}|_/.test(k) || /(Cd|Ts|No|Anal|Img)$/.test(k));
    if (left.length) console.log('통일되지 않은 필드:', left.join(', '));
    const easyImg = easy.items.find((t) => t.itemSeq === id.itemSeq)?.image ?? null;
    const grainImg = own[0]?.image ?? null;
    console.log(`basic.image: ${doc?.basic?.image ?? null}  (출처: ${easyImg ? 'e약은요' : grainImg ? '낱알식별' : '없음'})`);
    if (easyImg) console.log(`  e약은요 사진 확인: ${await checkImage(easyImg)}`);
    if (grainImg) console.log(`  낱알식별 사진 확인: ${await checkImage(grainImg)}  ${grainImg}`);
  }
}

main().catch((e) => { console.error('실패:', e.message); process.exit(1); });
