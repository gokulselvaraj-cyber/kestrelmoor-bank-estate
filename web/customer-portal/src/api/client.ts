export class ApiError extends Error {
  constructor(public readonly status: number, public readonly code: string) {
    super(`${status} ${code}`);
  }
}

let tokenProvider: () => string | null = () => null;

export function setTokenProvider(fn: () => string | null) {
  tokenProvider = fn;
}

export async function api<T>(path: string, init: RequestInit & { idempotencyKey?: string } = {}): Promise<T> {
  const headers: Record<string, string> = { 'content-type': 'application/json' };
  const token = tokenProvider();
  if (token) {
    headers.authorization = `Bearer ${token}`;
  }
  if (init.idempotencyKey) {
    headers['idempotency-key'] = init.idempotencyKey;
  }
  const res = await fetch(`/api${path}`, { ...init, headers: { ...headers, ...(init.headers as object) } });
  if (!res.ok) {
    const body = await res.json().catch(() => ({ code: 'UNKNOWN' }));
    throw new ApiError(res.status, body.code ?? 'UNKNOWN');
  }
  return res.status === 204 ? (undefined as T) : res.json();
}
