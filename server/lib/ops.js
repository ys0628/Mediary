// 오퍼레이션명은 한 곳에서 관리 (포털 상세기능 목록과 대조해서 수정)
const OPS = {
  durList: 'getDurPrdlstInfoList03',
  durTaboo: 'getUsjntTabooInfoList03',
  permitList: 'getDrugPrdtPrmsnInq08',
  permitDetail: 'getDrugPrdtPrmsnDtlInq06',
  easyList: 'getDrbEasyDrugList',
  // DUR 성분정보 병용금기. 포털 상세기능 목록과 다르면 IRDNT_TABOO_OP 환경변수로 바꿀 수 있다.
  irdntTaboo: process.env.IRDNT_TABOO_OP || 'getUsjntTabooInfoList02',
};

module.exports = { OPS };
