export class UpstreamError extends Error {
  constructor(
    public readonly service: string,
    public readonly status: number,
    public readonly code?: string,
  ) {
    super(`${service} returned ${status}${code ? ` (${code})` : ''}`);
  }
}

export interface CallOptions {
  method?: 'GET' | 'POST' | 'PUT' | 'DELETE';
  body?: unknown;
  token: string;
  requestId?: string;
}

export async function call<T>(service: string, baseUrl: string, path: string, timeoutMs: number,
  opts: CallOptions): Promise<T> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const res = await fetch(`${baseUrl}${path}`, {
      method: opts.method ?? 'GET',
      headers: {
        'content-type': 'application/json',
        authorization: `Bearer ${opts.token}`,
        ...(opts.requestId ? { 'x-request-id': opts.requestId } : {}),
      },
      body: opts.body === undefined ? undefined : JSON.stringify(opts.body),
      signal: controller.signal,
    });
    if (!res.ok) {
      const body = (await res.json().catch(() => ({}))) as { code?: string };
      throw new UpstreamError(service, res.status, body.code);
    }
    if (res.status === 204) {
      return undefined as T;
    }
    return (await res.json()) as T;
  } catch (e) {
    if (e instanceof UpstreamError) {
      throw e;
    }
    throw new UpstreamError(service, 504, 'UPSTREAM_TIMEOUT');
  } finally {
    clearTimeout(timer);
  }
}
