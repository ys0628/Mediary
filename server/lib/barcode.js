/**
 * 의약품 바코드(표준코드, GTIN-13) 검증/보조 함수
 *   국가식별코드(3, 한국=880) + 업체코드(4) + 품목코드(5) + 검증번호(1) = 13자리
 */

// GTIN-13 검증번호: 앞 12자리에 가중치 1,3,1,3... 을 곱해 합산 → (10 - 합 % 10) % 10
function hasValidCheckDigit(code) {
  const d = code.split('').map(Number);
  const sum = d.slice(0, 12).reduce((acc, n, i) => acc + n * (i % 2 === 0 ? 1 : 3), 0);
  return (10 - (sum % 10)) % 10 === d[12];
}

/**
 * 스캐너·사용자 입력에서 바코드 숫자열을 뽑아낸다.
 *   - 전각 숫자(８８０…) → 반각, 공백·하이픈·제어문자(GS/FNC1)·보이지 않는 문자(ZWSP, BOM) 제거
 *   - AIM 심볼 식별자(]C1, ]d2, ]Q3, ]E0 …) 제거
 *   - GS1 요소 문자열: 의약품 포장의 DataMatrix 는 "(01)GTIN-14(17)유효기간(10)로트(21)일련번호" 형태로 읽힌다.
 *     괄호 유무와 관계없이 맨 앞의 AI 01 뒤 14자리(GTIN-14)만 사용한다.
 *   - GTIN-14 의 첫 자리(포장 지시자)가 0 이면 나머지 13자리가 표준코드(GTIN-13)와 같다.
 */
function extractDigits(input) {
  let s = String(input ?? '').normalize('NFKC');
  s = s.replace(/[\s\u0000-\u001F\u007F​-‍⁠﻿]/g, '');
  s = s.replace(/^\][A-Za-z][0-9A-Za-z]/, '');
  s = s.replace(/-/g, '');

  const gs1 = s.match(/^\(01\)(\d{14})/) ?? (s.length > 14 ? s.match(/^01(\d{14})/) : null);
  return gs1 ? { digits: gs1[1], gs1: true } : { digits: s, gs1: false };
}

function validateBarcode(input) {
  const { digits, gs1 } = extractDigits(input);
  let barcode = digits;

  if (/^\d{14}$/.test(barcode)) {
    if (!hasValidCheckDigit14(barcode)) {
      return { ok: false, message: '바코드 검증번호(마지막 자리)가 올바르지 않습니다. 입력을 확인해 주세요.' };
    }
    if (barcode[0] !== '0') {
      return { ok: false, message: '박스 등 묶음 포장용 바코드(GTIN-14)입니다. 낱개 포장의 바코드를 입력해 주세요.' };
    }
    barcode = barcode.slice(1);
  }

  if (!/^\d{13}$/.test(barcode)) {
    const shown = String(input ?? '').slice(0, 40);
    return {
      ok: false,
      message: `바코드는 숫자 13자리여야 합니다. (받은 값: "${shown}"${gs1 ? '' : `, 정리 후 ${digits.length}자`})`,
    };
  }
  if (!hasValidCheckDigit(barcode)) {
    return { ok: false, message: '바코드 검증번호(마지막 자리)가 올바르지 않습니다. 입력을 확인해 주세요.' };
  }
  return { ok: true, barcode, isKoreanDrugCode: barcode.startsWith('880') };
}

// GTIN-14 검증번호: 오른쪽(검증번호 바로 앞)부터 가중치 3,1,3,1...
function hasValidCheckDigit14(code) {
  const d = code.split('').map(Number);
  const sum = d.slice(0, 13).reduce((acc, n, i) => acc + n * (i % 2 === 0 ? 3 : 1), 0);
  return (10 - (sum % 10)) % 10 === d[13];
}

// 응답의 barCode 필드에는 포장단위별 바코드가 구분자와 함께 여러 개 들어 있을 수 있다.
// 구분자에 상관없이 13자리 숫자를 모두 뽑아 정확히 일치하는지 확인한다.
function barcodeMatches(item, barcode) {
  const codes = String(item?.barCode ?? '').match(/\d{13}/g) ?? [];
  return codes.includes(barcode);
}

/**
 * ※ 재구성본: 원래 파일이 덮어써져 원본 내용을 알 수 없어, server.js 의 사용처
 *   (verifyLookup: 상품명 일치(느슨))에 맞춰 새로 작성했다. 원본과 동작이 다를 수 있으니 백업과 대조할 것.
 * 두 상품명이 같은 약을 가리키는지 느슨하게 판단한다.
 *   - 공백·괄호 안 내용·특수문자 제거, 소문자화 후
 *   - 한쪽이 다른 쪽을 포함하거나, 앞 4글자(짧으면 전체)가 같으면 일치로 본다.
 * 엉뚱한 약이 매칭된 사고를 거르는 용도이며, 표기 차이(밀리그램/mg 등)까지 맞추지는 않는다.
 */
function namesConsistent(a, b) {
  const norm = (s) =>
    String(s ?? '')
      .toLowerCase()
      .replace(/\([^)]*\)/g, '')
      .replace(/[^0-9a-z가-힣]/g, '');
  const x = norm(a);
  const y = norm(b);
  if (!x || !y) return false;
  if (x.includes(y) || y.includes(x)) return true;
  const n = Math.min(4, x.length, y.length);
  return x.slice(0, n) === y.slice(0, n);
}

module.exports = { validateBarcode, extractDigits, barcodeMatches, namesConsistent, hasValidCheckDigit };
