/**
 * 병용금기 판정 진단용
 *   node scripts/debug-taboo.js 8800540009103 8806439037301
 * 각 바코드의 품목기준코드, 병용금기 API 응답 형태(필드명·건수·itemSeq 조건 적용 여부),
 * 서로를 가리키는 행이 있는지를 출력한다. (인증키는 출력하지 않음)
 */
require('dotenv').config();
const { callApi, toArray } = require('../lib/dataGo');
const { normalizeItems } = require('../lib/normalize');
const { OPS } = require('../lib/ops');
const { validateBarcode } = require('../lib/barcode');
const stdCode = require('../lib/stdCode');
const { normalizeItems: norm2, toServiceParams, mergeBySeq } = require('../lib/normalize');
const { toUnified } = require('../lib/unify');
const { checkPair, extractIngredientNames, ingredientTextsFromDoc } = require('../lib/tabooCheck');
const { getIngredientTaboo } = require('../lib/durIngredient');

// 서버와 같은 방식으로 허가·DUR 품목정보에서 성분명을 뽑는다
async function ingredientsOf(itemSeq) {
  const get = async (svc, op) => {
    try {
      const body = await callApi(svc, op, toServiceParams(svc, { itemSeq, numOfRows: '10' }));
      return norm2(toArray(body.items), { service: svc }).filter((t) => t.itemSeq === itemSeq);
    } catch (e) { console.log(`  ${svc} 조회 실패: ${e.message}`); return []; }
  };
  const merged = mergeBySeq({ dur: await get('dur', OPS.durList), permit: await get('permit', OPS.permitList) });
  const base = merged.find((m) => m.itemSeq === itemSeq);
  if (!base) return { texts: [], names: [] };
  const texts = ingredientTextsFromDoc(toUnified(base)).filter((t) => typeof t === 'string');
  return { texts, names: extractIngredientNames(texts) };
}

const MAX_PAGES = Number(process.env.DEBUG_MAX_PAGES ?? 60);
const pick = (t) => ({
  itemSeq: t.itemSeq, itemName: t.itemName, ingrCode: t.ingrCode, ingrKorName: t.ingrKorName,
  mixtureItemSeq: t.mixtureItemSeq, mixtureItemName: t.mixtureItemName,
  mixtureIngrCode: t.mixtureIngrCode, mixIngrKorName: t.mixIngrKorName, prohibitContent: t.prohibitContent,
});

async function taboo(params) {
  const body = await callApi('dur', OPS.durTaboo, params);
  const raw = toArray(body.items);
  return { totalCount: Number(body.totalCount ?? 0), raw, items: normalizeItems(raw, { service: 'dur' }) };
}

async function main() {
  const drugs = [];
  for (const input of process.argv.slice(2)) {
    const v = validateBarcode(input);
    console.log(`\n=== ${input}`, v.ok ? '' : v.message);
    if (!v.ok) continue;
    const r = stdCode.isIndexLoaded()
      ? { status: 'index', records: stdCode.lookupIndex(v.barcode) }
      : await stdCode.lookupLive(v.barcode);
    const rec = r.records.find((x) => x.itemSeq);
    console.log('표준코드 조회:', r.status, rec ? `itemSeq=${rec.itemSeq} ${rec.productName}` : '(품목기준코드 없음)');
    if (!rec) continue;
    drugs.push({ barcode: v.barcode, itemSeq: rec.itemSeq, name: rec.productName });
  }

  for (const d of drugs) {
    console.log(`\n=== 병용금기 itemSeq=${d.itemSeq} (${d.name})`);
    const first = await taboo({ itemSeq: d.itemSeq, pageNo: '1', numOfRows: '100' });
    const own = first.items.filter((t) => String(t.itemSeq) === d.itemSeq);
    console.log(`totalCount=${first.totalCount}, 1페이지 ${first.items.length}행 중 이 품목 행 ${own.length}`);
    console.log('원본 필드명:', Object.keys(first.raw[0] ?? {}).join(', ') || '(행 없음)');
    console.log('예시 행:', JSON.stringify(first.items.slice(0, 2).map(pick), null, 1));
    d.firstPage = first;
  }

  if (drugs.length === 2) {
    const [a, b] = drugs;
    for (const [x, y] of [[a, b], [b, a]]) {
      console.log(`\n=== ${x.name} 의 병용금기 행 중 상대가 ${y.name}(${y.itemSeq}) 인 행 찾기 (최대 ${MAX_PAGES}페이지)`);
      const pages = Math.min(MAX_PAGES, Math.ceil(x.firstPage.totalCount / 100));
      let found = [];
      let ownRows = 0;
      const ingr = new Set();
      for (let p = 1; p <= pages; p++) {
        const pg = p === 1 ? x.firstPage : await taboo({ itemSeq: x.itemSeq, pageNo: String(p), numOfRows: '100' });
        for (const t of pg.items) {
          if (String(t.itemSeq) === x.itemSeq) { ownRows++; ingr.add(`${t.ingrCode}:${t.ingrKorName}`); }
          if (String(t.mixtureItemSeq) === y.itemSeq) found.push(t);
        }
      }
      console.log(`확인한 페이지 ${pages} / 전체 ${Math.ceil(x.firstPage.totalCount / 100)}, 이 품목 행 ${ownRows}`);
      console.log('이 품목 성분:', [...ingr].join(', ') || '(없음)');
      console.log(`상대 품목 행 ${found.length}건`, JSON.stringify(found.slice(0, 3).map(pick), null, 1));
    }
  }

  // 성분 추출 + 새 판정 로직 결과
  for (const d of drugs) {
    const pages = Math.ceil(d.firstPage.totalCount / 100);
    let rows = d.firstPage.items;
    for (let p = 2; p <= Math.min(pages, 30); p++) rows = rows.concat((await taboo({ itemSeq: d.itemSeq, pageNo: String(p), numOfRows: '100' })).items);
    d.taboo = { rows: rows.filter((t) => String(t.itemSeq) === d.itemSeq), complete: pages <= 30 };
    const ing = await ingredientsOf(d.itemSeq);
    d.ingredients = ing.names;
    d.ingredientTexts = ing.texts;
    console.log(`\n=== 성분 ${d.name}`);
    console.log('원문:', JSON.stringify(ing.texts.map((t) => String(t).slice(0, 300))));
    console.log('추출된 성분명:', ing.names.join(', ') || '(없음)');
    const mix = [...new Set(d.taboo.rows.map((t) => t.mixIngrKorName))];
    if (mix.length) console.log(`금기 상대 성분 ${mix.length}종:`, mix.join(', '));
  }
  // DUR 성분정보 병용금기
  console.log(`\n=== DUR 성분정보 (오퍼레이션 ${OPS.irdntTaboo})`);
  let table = null;
  try {
    const first = await callApi('irdnt', OPS.irdntTaboo, { pageNo: '1', numOfRows: '3' });
    const raw = toArray(first.items);
    console.log(`totalCount=${first.totalCount}`);
    console.log('원본 필드명:', Object.keys(raw[0] ?? {}).join(', ') || '(행 없음)');
    console.log('예시 행:', JSON.stringify(raw.slice(0, 2), null, 1));
    table = await getIngredientTaboo();
    console.log(`전체 ${table.rows.length}행 수신, complete=${table.complete}`);
    const kw = drugs.flatMap((d) => d.ingredients ?? []).map((n) => n.replace(/(염산염|메실산염|말레산염|브롬화수소산염|황산염)$/, '').slice(0, 5));
    const related = table.rows.filter((t) => kw.some((k) => k && JSON.stringify(t).includes(k)));
    console.log(`입력 약 성분이 들어간 성분 금기 행 ${related.length}건:`, JSON.stringify(related.slice(0, 5), null, 1));
  } catch (e) {
    console.log('성분정보 조회 실패:', e.message);
    console.log('→ 포털 상세기능의 병용금기 오퍼레이션명을 확인해 IRDNT_TABOO_OP 환경변수로 지정하세요. (예: getUsjntTabooInfoList03)');
  }
  if (drugs.length === 2) console.log('\n=== 판정 결과', JSON.stringify(checkPair(drugs[0], drugs[1], table), null, 1));

  // itemSeq 조건 없이 품목명으로 조회했을 때와 비교
  for (const d of drugs) {
    const nm = String(d.name ?? '').replace(/\(.*$/, '').replace(/\s/g, '').slice(0, 6);
    if (!nm) continue;
    const r = await taboo({ itemName: nm, pageNo: '1', numOfRows: '5' });
    console.log(`\n=== itemName="${nm}" 조회: totalCount=${r.totalCount}`, JSON.stringify(r.items.slice(0, 2).map(pick), null, 1));
  }
}

main().catch((e) => { console.error('실패:', e.message); process.exit(1); });
