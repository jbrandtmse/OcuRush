// The state client: the only module that calls fetch. Each function returns
// { ok, status, body } (body is the parsed JSON, or null when the answer holds none),
// or { network: true } when fetch throws.
const BASE = '/ocurush/api';

async function call(method, path, body) {
  const init = { method, credentials: 'omit' };
  if (body !== undefined) {
    init.headers = { 'Content-Type': 'application/json' };
    init.body = JSON.stringify(body);
  }
  let res;
  try {
    res = await fetch(BASE + path, init);
  } catch {
    return { network: true };
  }
  let parsed = null;
  try {
    parsed = await res.json();
  } catch {
    parsed = null;
  }
  return { ok: res.ok, status: res.status, body: parsed };
}

export function readState() {
  return call('GET', '/state');
}

export function newGame() {
  return call('POST', '/game');
}

export function advance() {
  return call('POST', '/day/advance');
}

export function choose(sceneId, optionId) {
  return call('POST', `/scenes/${encodeURIComponent(sceneId)}/choice`, { option: optionId });
}
