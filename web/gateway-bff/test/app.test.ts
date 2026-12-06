import request from 'supertest';
import { createApp } from '../src/app';
import { loadConfig } from '../src/config';

describe('gateway-bff', () => {
  const app = createApp(loadConfig({}));

  it('answers health checks without a token', async () => {
    const res = await request(app).get('/healthz');
    expect(res.status).toBe(200);
    expect(res.body.status).toBe('ok');
  });

  it('refuses API calls without a bearer token', async () => {
    const res = await request(app).get('/api/accounts');
    expect(res.status).toBe(401);
    expect(res.body.code).toBe('UNAUTHENTICATED');
  });
});
