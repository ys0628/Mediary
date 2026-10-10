require('dotenv').config();
const express = require('express');
const { callApi, toArray } = require('./lib/dataGo');
const { normalizeItems, toServiceParams, mergeBySeq } = require('./lib/normalize');
 
const app = express();
const PORT = process.env.PORT || 3000;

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
 
// 오퍼레이션명은 한 곳에서 관리 (포털 상세기능 목록과 대조해서 수정)
const OPS = {
  durList: 'getDurPrdlstInfoList03',
  durTaboo: 'getUsjntTabooInfoList03',
  permitList: 'getDrugPrdtPrmsnInq08',
  permitDetail: 'getDrugPrdtPrmsnDtlInq06',
  easyList: 'getDrbEasyDrugList',
};
 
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
 
const pickParams = (q, keys) => Object.fromEntries(keys.map((k) => [k, q[k]]));
const isRaw = (q) => q.raw === '1'; // ?raw=1 → 원본 필드도 _raw 로 포함
 
// 호출 + 정규화를 한 번에. 모든 라우트가 같은 응답 형태를 갖게 된다.
//   { totalCount: number, items: [ {itemSeq, itemName, entpName, ...} ] }
async function fetchList(service, operation, params, { raw = false } = {}) {
  const body = await callApi(service, operation, toServiceParams(service, params));
  return {
    totalCount: Number(body.totalCount ?? 0),
    items: normalizeItems(toArray(body.items), { keepRaw: raw }),
  };
}
 
/* ---------- 1-1) 병용금기 정보 ---------- */
app.get('/api/dur/usjnttaboo', wrap(async (req, res) => {
  const params = {
    ...paging(req.query),
    ...pickParams(req.query, [
      'typeName', 'ingrCode', 'itemName', 'start_change_date', 'end_change_date', 'itemSeq', 'bizrno',
    ]),
  };
  res.json(await fetchList('dur', OPS.durTaboo, params, { raw: isRaw(req.query) }));
}));
 
/* ---------- 1-2) DUR 품목정보 ---------- */
app.get('/api/dur/durprdlist', wrap(async (req, res) => {
  const params = {
    ...paging(req.query),
    ...pickParams(req.query, [
      'itemName', 'entpName', 'start_change_date', 'end_change_date', 'itemSeq', 'bizrno',
    ]),
  };
  res.json(await fetchList('dur', OPS.durList, params, { raw: isRaw(req.query) }));
}));
 
/* ---------- 2) 의약품 제품 허가정보 ---------- */
app.get('/api/permits', wrap(async (req, res) => {
  const params = { ...paging(req.query), ...pickParams(req.query, ['itemName', 'entpName', 'itemSeq']) };
  res.json(await fetchList('permit', OPS.permitList, params, { raw: isRaw(req.query) }));
}));
 
app.get('/api/permits/detail', wrap(async (req, res) => {
  const params = { ...paging(req.query), ...pickParams(req.query, ['itemSeq']) };
  res.json(await fetchList('permit', OPS.permitDetail, params, { raw: isRaw(req.query) }));
}));
 
/* ---------- 3) e약은요 (의약품개요정보) ---------- */
app.get('/api/easydrug', wrap(async (req, res) => {
  const params = {
    ...paging(req.query),
    ...pickParams(req.query, ['itemName', 'entpName', 'itemSeq', 'efcyQesitm']),
  };
  res.json(await fetchList('easydrug', OPS.easyList, params, { raw: isRaw(req.query) }));
}));
 
/* ---------- 4) 통합 조회: 품목명 하나로 세 API 호출 후 itemSeq 기준 병합 ---------- */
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
 
app.listen(PORT, () => console.log(`http://localhost:${PORT}`));
 