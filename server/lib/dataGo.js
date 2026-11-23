const SERVICES = {
  dur: 'https://apis.data.go.kr/1471000/DURPrdlstInfoService03',
  permit: 'https://apis.data.go.kr/1471000/DrugPrdtPrmsnInfoService08',
  easydrug: 'https://apis.data.go.kr/1471000/DrbEasyDrugInfoService',
  irdnt: 'https://apis.data.go.kr/1471000/DURIrdntInfoService03', // DUR 성분정보
  grain: 'https://apis.data.go.kr/1471000/MdcinGrnIdntfcInfoService03', // 의약품 낱알식별
};

async function callApi(service, operation, params = {}) {
  const base = SERVICES[service];
  if (!base) throw new Error(`알 수 없는 서비스: ${service}`);

  // undefined/빈 값 제거
  const cleaned = Object.fromEntries(
    Object.entries(params).filter(([, v]) => v !== undefined && v !== '')
  );

  const query = new URLSearchParams({
    serviceKey: process.env.SERVICE_KEY, // Decoding 키
    pageNo: '1',
    numOfRows: '10',
    type: 'json',
    ...cleaned,
  });

  const response = await fetch(`${base}/${operation}?${query}`);
  if (!response.ok) {
    throw new Error(`API 요청 실패: ${response.status} ${response.statusText}`);
  }

  // 오류 시 JSON이 아니라 XML이 올 수 있으므로 text로 먼저 받음
  const text = await response.text();
  let data;
  try {
    data = JSON.parse(text);
  } catch {
    throw new Error(`JSON이 아닌 응답: ${text.slice(0, 200)}`);
  }

  // 서비스마다 header 위치가 다를 수 있어 둘 다 확인
  const header = data.header ?? data.response?.header;
  if (header && header.resultCode !== '00') {
    throw new Error(`API 오류 [${header.resultCode}] ${header.resultMsg}`);
  }

  return data.body ?? data.response?.body ?? data;
}

// items가 배열 / { item: [...] } / 단일 객체 / undefined 어느 쪽이든 배열로 통일
// DUR 성분정보처럼 배열 원소가 { item: {...} } 로 한 번 더 감싸져 오는 경우도 풀어준다.
function toArray(items) {
  if (!items) return [];
  let list;
  if (Array.isArray(items)) list = items;
  else if (Array.isArray(items.item)) list = items.item;
  else if (items.item) list = [items.item];
  else list = [items];
  return list.map((x) => {
    const keys = x && typeof x === 'object' ? Object.keys(x) : [];
    return keys.length === 1 && keys[0] === 'item' && x.item && typeof x.item === 'object' ? x.item : x;
  });
}

module.exports = { callApi, toArray };