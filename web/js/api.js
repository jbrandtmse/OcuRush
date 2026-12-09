// The state client: the only module that calls fetch, and the only one that holds the seat token.
// Each function returns { ok, status, body } (body is the parsed JSON, or null when the answer holds
// none), or { network: true } when fetch throws. The token the server gives to POST /seat is kept in
// the tab's session storage under one key and sent in the header X-OcuRush-Seat on every call.
const BASE = '/ocurush/api';
const SEAT_KEY = 'ocurush.seat';
const SEAT_HEADER = 'X-OcuRush-Seat';

// The seat token this tab holds, or '' when it holds none (or the storage is not readable).
export function token() {
  try {
    return sessionStorage.getItem(SEAT_KEY) || '';
  } catch {
    return '';
  }
}

function keep(value) {
  try {
    if (value) sessionStorage.setItem(SEAT_KEY, value);
    else sessionStorage.removeItem(SEAT_KEY);
  } catch {
    // A tab that cannot store the token sends none; the server then answers as to a visitor with no seat.
  }
}

let lastAt = 0;

// The time (Date.now()) the last request to the API was started, or 0 before any request.
export function lastCallAt() {
  return lastAt;
}

async function call(method, path, body, keepalive) {
  const init = { method, credentials: 'omit' };
  const headers = {};
  const held = token();
  if (held) headers[SEAT_HEADER] = held;
  if (body !== undefined) {
    headers['Content-Type'] = 'application/json';
    init.body = JSON.stringify(body);
  }
  if (Object.keys(headers).length > 0) init.headers = headers;
  if (keepalive) init.keepalive = true;
  let res;
  lastAt = Date.now();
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

// Joins the game (POST /seat) and keeps the token the answer gives; a visitor who still holds a live
// seat or place is answered with no new token and keeps the one it has.
export async function join() {
  const r = await call('POST', '/seat');
  if (r.ok && r.body && typeof r.body.token === 'string') keep(r.body.token);
  return r;
}

// Gives up the seat or leaves the queue (DELETE /seat); keepalive lets the request outlive the page. The
// token is forgotten only when the answer is 200: a request that failed leaves the seat or place as it was.
export async function leave(keepalive) {
  const r = await call('DELETE', '/seat', undefined, keepalive === true);
  if (r.ok) keep('');
  return r;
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
