// 오퍼레이션명은 한 곳에서 관리 (포털 상세기능 목록과 대조해서 수정)
const OPS = {
  durList: 'getDurPrdlstInfoList03',
  durTaboo: 'getUsjntTabooInfoList03',
  permitList: 'getDrugPrdtPrmsnInq08',
  permitDetail: 'getDrugPrdtPrmsnDtlInq06',
  easyList: 'getDrbEasyDrugList',
  // DUR 성분정보 병용금기. 포털 상세기능 목록과 다르면 IRDNT_TABOO_OP 환경변수로 바꿀 수 있다.
  irdntTaboo: process.env.IRDNT_TABOO_OP || 'getUsjntTabooInfoList02',
  // 의약품 낱알식별 목록. 포털 상세기능 목록과 다르면 GRAIN_OP 환경변수로 바꿀 수 있다.
  grainList: process.env.GRAIN_OP || 'getMdcinGrnIdntfcInfoList03',
};

module.exports = { OPS };
