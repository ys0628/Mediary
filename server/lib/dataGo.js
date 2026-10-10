const SERVICES = {
  dur: 'https://apis.data.go.kr/1471000/DURPrdlstInfoService03',
  permit: 'https://apis.data.go.kr/1471000/DrugPrdtPrmsnInfoService08',
  easydrug: 'https://apis.data.go.kr/1471000/DrbEasyDrugInfoService',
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
function toArray(items) {
  if (!items) return [];
  if (Array.isArray(items)) return items;
  if (Array.isArray(items.item)) return items.item;
  if (items.item) return [items.item];
  return [items];
}

module.exports = { callApi, toArray };