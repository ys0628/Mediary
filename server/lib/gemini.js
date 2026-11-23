/**
 * Google AI Studio Gemini API (REST, generateContent)
 *   POST https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent
 *   인증: x-goog-api-key 헤더 (GEMINI_API_KEY)
 *
 * generateContent 는 대화 내용을 서버에 저장하지 않는 방식이다. (매 요청에 대화 이력을 함께 보낸다)
 * Google 은 새 프로젝트에 Interactions API 를 권장하지만 generateContent 도 계속 지원되며,
 * Interactions API 는 기본적으로 요청 내용을 Google 서버에 저장하므로 이쪽을 쓴다. (쉬운 복약 안내 lib/easyGuide.js 에서 사용)
 *
 * 환경변수
 *   GEMINI_API_KEY            (필수) Google AI Studio 에서 발급한 키
 *   GEMINI_MODEL              기본 gemini-3.8-flash  (더 저렴하게: gemini-3.5-flash-lite)
 *   GEMINI_MAX_OUTPUT_TOKENS  기본 2048
 *   GEMINI_THINKING_LEVEL     기본 low  (minimal / low / medium / high, 빈 값이면 모델 기본값)
 *                             Gemini 3 계열은 답하기 전에 사고(thinking) 단계를 거친다. 높을수록 첫 응답까지 오래 걸린다.
 *                             gemini-3.8-flash 기본 medium(minimal 미지원), gemini-3.5-flash-lite 기본 minimal.
 *   GEMINI_TIMEOUT_MS         기본 60000 (호출 1번의 제한 시간이자, 재시도를 포함한 전체 시도를 멈추는 기준)
 *   GEMINI_RETRIES            기본 2  (모델이 혼잡(503)·일시 오류(500)일 때 같은 모델로 다시 시도하는 횟수)
 *   GEMINI_FALLBACK_MODELS    기본 gemini-3.5-flash-lite  (쉼표로 여러 개, 빈 값이면 사용 안 함)
 *                             기본 모델이 계속 혼잡·한도 초과(429)·없음(404)이면 순서대로 바꿔 시도한다.
 *
 * temperature 는 보내지 않는다(기본 1.0). Google 은 Gemini 3 계열에서 1.0 유지를 강하게 권장하며,
 * 낮추면 같은 내용을 반복(looping)하다 응답이 길어질 수 있다고 안내한다.
 */
const API_BASE = 'https://generativelanguage.googleapis.com/v1beta';

const config = () => ({
  apiKey: process.env.GEMINI_API_KEY,
  model: process.env.GEMINI_MODEL || 'gemini-3.8-flash',
  maxOutputTokens: Number(process.env.GEMINI_MAX_OUTPUT_TOKENS ?? 2048),
  thinkingLevel: process.env.GEMINI_THINKING_LEVEL ?? 'low',
  timeoutMs: Number(process.env.GEMINI_TIMEOUT_MS ?? 60000),
  retries: Number(process.env.GEMINI_RETRIES ?? 2),
  fallbackModels: String(process.env.GEMINI_FALLBACK_MODELS ?? 'gemini-3.5-flash-lite')
    .split(',').map((m) => m.trim()).filter(Boolean),
});

class GeminiError extends Error {
  constructor(message, { status = 502, code = null, httpStatus = null } = {}) {
    super(message);
    this.status = status; // 클라이언트에 돌려줄 HTTP 상태
    this.code = code; // Gemini 오류 상태 (RESOURCE_EXHAUSTED, UNAVAILABLE 등)
    this.httpStatus = httpStatus; // Gemini 가 돌려준 HTTP 상태
  }

  // 같은 모델로 잠시 후 다시 시도하면 될 수 있는 오류 (혼잡·일시 오류)
  get retryable() { return [500, 502, 503].includes(this.httpStatus) || this.code === 'NETWORK'; }

  // 다른 모델로 바꾸면 될 수 있는 오류 (혼잡·한도 초과·모델 없음)
  get tryOtherModel() { return this.retryable || [404, 429].includes(this.httpStatus); }
}

const isConfigured = () => Boolean(process.env.GEMINI_API_KEY);

async function request(path, { method = 'GET', body } = {}) {
  const { apiKey, timeoutMs } = config();
  if (!apiKey) throw new GeminiError('GEMINI_API_KEY 가 설정되지 않았습니다. .env 에 추가하세요.', { status: 503, code: 'NO_API_KEY' });

  let res;
  try {
    res = await fetch(`${API_BASE}${path}`, {
      method,
      headers: { 'Content-Type': 'application/json', 'x-goog-api-key': apiKey },
      body: body ? JSON.stringify(body) : undefined,
      signal: AbortSignal.timeout(timeoutMs),
    });
  } catch (err) {
    const timeout = err.name === 'TimeoutError' || err.name === 'AbortError';
    throw new GeminiError(timeout ? `Gemini 응답 시간(${timeoutMs / 1000}초)이 초과되었습니다.` : `Gemini 호출 실패: ${err.message}`, {
      status: timeout ? 504 : 502, code: timeout ? 'TIMEOUT' : 'NETWORK',
    });
  }

  const text = await res.text();
  let json = null;
  try { json = text ? JSON.parse(text) : {}; } catch { /* 아래에서 처리 */ }

  if (!res.ok) {
    const code = json?.error?.status ?? null;
    const detail = json?.error?.message ?? text.slice(0, 200);
    const h = { code, httpStatus: res.status };
    if (res.status === 429) throw new GeminiError('Gemini 요청 한도를 초과했습니다. 잠시 후 다시 시도하세요.', { status: 429, ...h });
    if (res.status === 503) throw new GeminiError('Gemini 서버가 혼잡합니다. 잠시 후 다시 시도하세요.', { status: 503, ...h });
    if (res.status === 400 && /api key/i.test(detail)) throw new GeminiError('Gemini API 키가 올바르지 않습니다.', { status: 503, ...h });
    if (res.status === 403) throw new GeminiError(`Gemini API 권한 오류: ${detail}`, { status: 503, ...h });
    if (res.status === 404) throw new GeminiError(`Gemini 모델을 찾을 수 없습니다. GEMINI_MODEL 을 확인하세요. (${detail})`, { status: 503, ...h });
    throw new GeminiError(`Gemini 오류 ${res.status}: ${detail}`, { status: 502, ...h });
  }
  if (!json) throw new GeminiError(`Gemini 응답이 JSON 이 아닙니다: ${text.slice(0, 200)}`);
  return json;
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// 모델 1개로 1번 호출 → 결과 정리
async function callModel(model, { systemInstruction, contents, thinkingLevel, maxOutputTokens }) {
  const started = Date.now();
  const json = await request(`/models/${encodeURIComponent(model)}:generateContent`, {
    method: 'POST',
    body: {
      ...(systemInstruction && { systemInstruction: { parts: [{ text: systemInstruction }] } }),
      contents: contents.map((c) => ({ role: c.role, parts: [{ text: c.text }] })),
      generationConfig: {
        maxOutputTokens,
        ...(thinkingLevel && { thinkingConfig: { thinkingLevel } }),
      },
    },
  });

  const cand = json.candidates?.[0];
  const text = (cand?.content?.parts ?? [])
    .filter((p) => typeof p.text === 'string' && !p.thought) // 사고 과정(thought) 부분은 제외
    .map((p) => p.text)
    .join('')
    .trim();
  const blockReason = json.promptFeedback?.blockReason ?? null;
  const finishReason = cand?.finishReason ?? (blockReason ? 'BLOCKED' : null);
  const u = json.usageMetadata ?? {};
  return {
    elapsedMs: Date.now() - started,
    text,
    finishReason,
    blocked: Boolean(blockReason) || ['SAFETY', 'PROHIBITED_CONTENT', 'BLOCKLIST', 'SPII'].includes(finishReason),
    blockReason,
    usage: {
      promptTokens: u.promptTokenCount ?? null,
      outputTokens: u.candidatesTokenCount ?? null,
      thinkingTokens: u.thoughtsTokenCount ?? null,
      totalTokens: u.totalTokenCount ?? null,
    },
    model: json.modelVersion ?? model,
  };
}

/**
 * 텍스트 생성 (혼잡·일시 오류면 재시도, 계속 안 되면 대체 모델로)
 *   systemInstruction : 시스템 지시문 (문자열)
 *   contents          : [{ role: 'user' | 'model', text }]  (마지막은 user)
 *   thinkingLevel     : 이 호출만 사고 단계를 바꿀 때 (기본 GEMINI_THINKING_LEVEL)
 *   models            : 이 호출만 시도할 모델 목록을 바꿀 때 (기본 GEMINI_MODEL + GEMINI_FALLBACK_MODELS)
 * 반환: { text, finishReason, blocked, blockReason, usage, model, elapsedMs, fallback, attempts }
 *   attempts : 실패한 시도 [{ model, error }] (성공한 경우에도 그 전의 실패가 담김)
 */
async function generate({ systemInstruction, contents, thinkingLevel, models }) {
  const cfg = config();
  const level = thinkingLevel ?? cfg.thinkingLevel;
  const list = [...new Set(models ?? [cfg.model, ...cfg.fallbackModels])];
  const started = Date.now();
  const attempts = [];
  let lastErr = null;

  for (const model of list) {
    for (let retry = 0; retry <= cfg.retries; retry++) {
      if (attempts.length && Date.now() - started > cfg.timeoutMs) break; // 전체 시도 시간 제한
      try {
        const out = await callModel(model, { systemInstruction, contents, thinkingLevel: level, maxOutputTokens: cfg.maxOutputTokens });
        return { ...out, elapsedMs: Date.now() - started, fallback: model !== list[0], attempts };
      } catch (err) {
        if (!(err instanceof GeminiError)) throw err;
        lastErr = err;
        attempts.push({ model, error: `${err.httpStatus ?? err.code ?? ''} ${err.message}`.trim() });
        if (!err.tryOtherModel) throw err; // 키·권한·요청 형식·시간 초과 등은 바로 실패
        if (!err.retryable || retry === cfg.retries) break; // 한도 초과·모델 없음 → 다음 모델
        await sleep(1000 * 2 ** retry + Math.random() * 500); // 1초, 2초 … 간격
      }
    }
    if (Date.now() - started > cfg.timeoutMs) break;
  }
  console.warn(`[gemini] 모든 시도 실패: ${attempts.map((a) => `${a.model}(${a.error})`).join(', ')}`);
  throw lastErr;
}

// 키·모델 확인용: 사용할 수 있는 모델 목록
async function listModels() {
  const json = await request('/models?pageSize=200');
  return (json.models ?? []).map((m) => ({
    name: String(m.name ?? '').replace(/^models\//, ''),
    displayName: m.displayName ?? null,
    methods: m.supportedGenerationMethods ?? [],
  }));
}

module.exports = { generate, listModels, isConfigured, config, GeminiError };
