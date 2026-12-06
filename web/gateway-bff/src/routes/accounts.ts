import { Router } from 'express';
import { z } from 'zod';
import { Upstreams } from '../clients/upstreams';

const openSchema = z.object({
  productCode: z.enum(['CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR']),
  requestedOverdraft: z.number().nonnegative().optional(),
});

export function accountsRouter(upstreams: Upstreams) {
  const r = Router();

  r.get('/', async (req, res, next) => {
    try {
      const api = upstreams.accountsApi(req.caller!.token);
      res.json(await api.listAccounts({ partyId: req.caller!.partyId }));
    } catch (e) {
      next(e);
    }
  });

  r.post('/', async (req, res, next) => {
    const parsed = openSchema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ code: 'VALIDATION_FAILED', issues: parsed.error.issues });
      return;
    }
    try {
      const api = upstreams.accountsApi(req.caller!.token);
      const created = await api.openAccount({
        openAccountRequest: { partyId: req.caller!.partyId, channel: 'WEB', ...parsed.data },
      });
      res.status(201).json(created);
    } catch (e) {
      next(e);
    }
  });

  r.get('/:id', async (req, res, next) => {
    try {
      const api = upstreams.accountsApi(req.caller!.token);
      const account = await api.getAccount({ accountId: req.params.id });
      if (account.partyId !== req.caller!.partyId) {
        res.status(404).json({ code: 'ACCOUNT_NOT_FOUND' });
        return;
      }
      res.json(account);
    } catch (e) {
      next(e);
    }
  });

  r.get('/:id/balance', async (req, res, next) => {
    try {
      const api = upstreams.accountsApi(req.caller!.token);
      const account = await api.getAccount({ accountId: req.params.id });
      if (account.partyId !== req.caller!.partyId) {
        res.status(404).json({ code: 'ACCOUNT_NOT_FOUND' });
        return;
      }
      res.json(await api.getBalance({ accountId: req.params.id }));
    } catch (e) {
      next(e);
    }
  });

  r.get('/:id/statements', async (req, res, next) => {
    try {
      const list = await upstreams.accounts(`/v1/accounts/${encodeURIComponent(req.params.id)}/statements`, {
        token: req.caller!.token,
        requestId: req.headers['x-request-id'] as string,
      });
      res.json(list);
    } catch (e) {
      next(e);
    }
  });

  return r;
}
