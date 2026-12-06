import { Router } from 'express';
import { z } from 'zod';
import { Upstreams } from '../clients/upstreams';

const createSchema = z.object({
  payeeId: z.string().uuid(),
  amount: z.number().min(1).max(100_000),
  reference: z.string().min(1).max(18),
  frequency: z.enum(['WEEKLY', 'MONTHLY', 'QUARTERLY', 'ANNUAL']),
  firstPayment: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
  finalPayment: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
});

/** Standing orders live in accounts-service. The BFF checks the account belongs to the caller first. */
export function standingOrdersRouter(upstreams: Upstreams) {
  const r = Router({ mergeParams: true });

  async function ownsAccount(token: string, partyId: string, accountId: string): Promise<boolean> {
    const account = await upstreams.accounts<{ partyId: string }>(`/v1/accounts/${encodeURIComponent(accountId)}`,
      { token });
    return account.partyId === partyId;
  }

  r.get('/:accountId/standing-orders', async (req, res, next) => {
    try {
      if (!(await ownsAccount(req.caller!.token, req.caller!.partyId, req.params.accountId))) {
        res.status(404).json({ code: 'ACCOUNT_NOT_FOUND' });
        return;
      }
      res.json(await upstreams.accounts(`/v1/accounts/${req.params.accountId}/standing-orders`,
        { token: req.caller!.token }));
    } catch (e) {
      next(e);
    }
  });

  r.post('/:accountId/standing-orders', async (req, res, next) => {
    const parsed = createSchema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ code: 'VALIDATION_FAILED', issues: parsed.error.issues });
      return;
    }
    try {
      if (!(await ownsAccount(req.caller!.token, req.caller!.partyId, req.params.accountId))) {
        res.status(404).json({ code: 'ACCOUNT_NOT_FOUND' });
        return;
      }
      const created = await upstreams.accounts(`/v1/accounts/${req.params.accountId}/standing-orders`, {
        method: 'POST',
        token: req.caller!.token,
        body: parsed.data,
      });
      res.status(201).json(created);
    } catch (e) {
      next(e);
    }
  });

  r.delete('/:accountId/standing-orders/:orderId', async (req, res, next) => {
    try {
      if (!(await ownsAccount(req.caller!.token, req.caller!.partyId, req.params.accountId))) {
        res.status(404).json({ code: 'ACCOUNT_NOT_FOUND' });
        return;
      }
      await upstreams.accounts(
        `/v1/accounts/${req.params.accountId}/standing-orders/${encodeURIComponent(req.params.orderId)}`,
        { method: 'DELETE', token: req.caller!.token },
      );
      res.status(204).end();
    } catch (e) {
      next(e);
    }
  });

  return r;
}
