/**
 * 쉬운 복약 안내(guide.easyText) 확인용
 *   node scripts/test-easy-guide.js 8806...  [바코드 ...]
 * e약은요 원문, Gemini 가 만든 easyText, 검사 결과(원문에 없는 숫자·한글 수사·없는 항목)를 나란히 출력한다.
 * 캐시를 쓰지 않고 매번 새로 만든다. (인증키는 출력하지 않음)
 */
require('dotenv').config();
const { callApi, toArray } = require('../lib/dataGo');
const { normalizeItems, toServiceParams } = require('../lib/normalize');
const { OPS } = require('../lib/ops');
const { validateBarcode } = require('../lib/barcode');
const stdCode = require('../lib/stdCode');
const { generateEasyText, sourceSections, checkEasyText, numbersIn } = require('../lib/easyGuide');

async function main() {
  const inputs = process.argv.slice(2);
  if (!inputs.length) return console.log('사용법: node scripts/test-easy-guide.js <바코드> ...');
  for (const input of inputs) {
    console.log(`\n=== ${input}`);
    const v = validateBarcode(input);
    if (!v.ok) { console.log(v.message); continue; }
    const r = stdCode.isIndexLoaded() ? { records: stdCode.lookupIndex(v.barcode) } : await stdCode.lookupLive(v.barcode);
    const rec = r.records.find((x) => x.itemSeq);
    if (!rec) { console.log('품목기준코드를 찾지 못했습니다.'); continue; }
    console.log(`itemSeq=${rec.itemSeq} ${rec.productName}`);

    const body = await callApi('easydrug', OPS.easyList, toServiceParams('easydrug', { itemSeq: rec.itemSeq, numOfRows: '5' }));
    const guide = normalizeItems(toArray(body.items), { service: 'easydrug' }).find((t) => t.itemSeq === rec.itemSeq);
    const sections = sourceSections(guide);
    if (!sections.length) { console.log('e약은요 복약 정보가 없는 의약품입니다. (easyText 는 null)'); continue; }
    console.log('\n[원문]');
    for (const [label, text] of sections) console.log(`${label}: ${text}`);

    const t0 = Date.now();
    const out = await generateEasyText(guide);
    console.log(`\n[easyText] status=${out.status} (${Date.now() - t0}ms)`);
    console.log(out.easyText ?? '(없음)');
    if (out.problems?.length) console.log('검사에 걸린 내용:', out.problems.join(' / '));
    if (out.error) console.log('오류:', out.error);
    if (out.easyText) {
      const check = checkEasyText(sections, out.easyText);
      console.log(`\n숫자 원문 ${[...new Set(numbersIn(sections.map(([, s]) => s).join(' ')))].join(',')}`);
      console.log(`숫자 결과 ${[...new Set(numbersIn(out.easyText))].join(',')}  → 검사 ${check.ok ? '통과' : check.problems.join(' / ')}`);
    }
  }
}

main().catch((e) => { console.error('실패:', e.message); process.exit(1); });
