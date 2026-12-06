import express from 'express';
import request from 'supertest';
import '../src/middleware/auth';
import { accountsRouter } from '../src/routes/accounts';
import { errorHandler } from '../src/middleware/errors';

function appWith(account: { partyId: string }) {
  const api = {
    getAccount: jest.fn().mockResolvedValue({ accountId: 'KMA-0000000001', ...account }),
    getBalance: jest.fn().mockResolvedValue({ accountId: 'KMA-0000000001', availableBalance: 10 }),
    listAccounts: jest.fn().mockResolvedValue([]),
    openAccount: jest.fn(),
  };
  const upstreams = { accountsApi: () => api, accounts: jest.fn() } as never;
  const app = express();
  app.use(express.json());
  app.use((req, _res, next) => {
    req.caller = { partyId: 'KMC-10000001', scopes: [], token: 't' };
    next();
  });
  app.use('/api/accounts', accountsRouter(upstreams));
  app.use(errorHandler);
  return { app, api };
}

describe('accounts routes', () => {
  it('returns the balance of the caller\'s own account', async () => {
    const { app } = appWith({ partyId: 'KMC-10000001' });
    const res = await request(app).get('/api/accounts/KMA-0000000001/balance');
    expect(res.status).toBe(200);
    expect(res.body.availableBalance).toBe(10);
  });

  it('hides someone else\'s account', async () => {
    const { app, api } = appWith({ partyId: 'KMC-99999999' });
    const res = await request(app).get('/api/accounts/KMA-0000000001/balance');
    expect(res.status).toBe(404);
    expect(api.getBalance).not.toHaveBeenCalled();
  });

  it('validates the product code when opening an account', async () => {
    const { app } = appWith({ partyId: 'KMC-10000001' });
    const res = await request(app).post('/api/accounts').send({ productCode: 'XYZ' });
    expect(res.status).toBe(400);
  });
});
