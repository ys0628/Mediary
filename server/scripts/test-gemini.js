/**
 * Gemini API 연동·응답 시간 확인용
 *   node scripts/test-gemini.js
 * 1) GEMINI_API_KEY 확인
 * 2) 모델 목록 조회 시간 → 네트워크(방화벽·프록시) 문제인지 확인
 * 3) 짧은 질문을 사고 단계(thinking level)별로 호출해 걸린 시간·토큰 수 비교
 * (키는 출력하지 않음)
 */
require('dotenv').config();
const gemini = require('../lib/gemini');

const sec = (ms) => `${(ms / 1000).toFixed(1)}초`;

async function timed(label, fn) {
  const t0 = Date.now();
  try {
    const r = await fn();
    return { ok: true, ms: Date.now() - t0, r };
  } catch (e) {
    console.log(`  ${label}: 실패 (${sec(Date.now() - t0)}) ${e.code ?? ''} ${e.message}`);
    return { ok: false, ms: Date.now() - t0, e };
  }
}

async function main() {
  const cfg = gemini.config();
  if (!gemini.isConfigured()) {
    console.log('GEMINI_API_KEY 가 없습니다. server 폴더의 .env 에 다음 줄을 추가하세요:\n  GEMINI_API_KEY=발급받은키');
    process.exit(1);
  }
  console.log(`모델 ${cfg.model}, 사고 단계 ${cfg.thinkingLevel || '(모델 기본값)'}, 제한 시간 ${sec(cfg.timeoutMs)}, 최대 출력 ${cfg.maxOutputTokens} 토큰`);

  console.log('\n[1] 네트워크: 모델 목록 조회');
  const list = await timed('모델 목록', () => gemini.listModels());
  if (list.ok) {
    const usable = list.r.filter((m) => m.methods.includes('generateContent')).map((m) => m.name);
    console.log(`  ${sec(list.ms)} 걸림, generateContent 가능 모델 ${usable.length}개`);
    console.log(usable.includes(cfg.model) ? `  → ${cfg.model} 사용 가능` : `  → ${cfg.model} 이 목록에 없습니다: ${usable.filter((n) => n.startsWith('gemini')).join(', ')}`);
    if (list.ms > 5000) console.log('  → 목록 조회만으로 5초 이상 걸립니다. 네트워크(방화벽·프록시·VPN)를 먼저 확인하세요.');
  } else {
    console.log('  → 생성 이전 단계에서 실패했습니다. 키·네트워크(방화벽·프록시·VPN)를 확인하세요.');
    process.exit(1);
  }

  const ask = (opts) => gemini.generate({
    systemInstruction: '한국어로 한 문장으로 답하세요.',
    contents: [{ role: 'user', text: '타이레놀의 주성분은 무엇인가요?' }],
    ...opts,
  });
  const show = (label, res) => {
    if (!res.ok) return;
    const { r } = res;
    const retried = r.attempts.length ? ` (실패 후 재시도 ${r.attempts.length}번: ${r.attempts.map((a) => a.model).join(', ')})` : '';
    console.log(`  ${label}: ${sec(res.ms)}, 응답 모델 ${r.model}${retried}, finishReason=${r.finishReason}, 토큰 ${JSON.stringify(r.usage)}`);
    console.log(`    답변: ${r.text || '(빈 답변)'}`);
  };

  console.log('\n[2] 모델별 짧은 질문 1회 (대체 모델 없이, 혼잡하면 재시도)');
  for (const model of [cfg.model, ...cfg.fallbackModels]) {
    show(model, await timed(model, () => ask({ models: [model] })));
  }

  console.log('\n[3] 서버와 같은 방식 (기본 모델 → 안 되면 대체 모델)');
  show('실제 동작', await timed('실제 동작', () => ask({})));

  console.log('\n503(혼잡)이 계속되면 .env 의 GEMINI_MODEL 을 [2]에서 성공한 모델로 바꾸거나 GEMINI_FALLBACK_MODELS 에 추가하세요.');
}

main();
