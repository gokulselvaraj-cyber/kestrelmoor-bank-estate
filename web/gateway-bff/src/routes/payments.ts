import { randomUUID } from 'crypto';
import { Router } from 'express';
import { z } from 'zod';
import { Upstreams } from '../clients/upstreams';

const paymentSchema = z.object({
  accountId: z.string().regex(/^KMA-\d{10}$/),
  payeeId: z.string().uuid(),
  amount: z.number().positive().max(1_000_000),
  currency: z.enum(['GBP', 'EUR', 'USD']).default('GBP'),
  reference: z.string().min(1).max(18),
  confirmedDuplicate: z.boolean().default(false),
});

export function paymentsRouter(upstreams: Upstreams) {
  const r = Router();

  r.post('/', async (req, res, next) => {
    const parsed = paymentSchema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ code: 'VALIDATION_FAILED', issues: parsed.error.issues });
      return;
    }
    const idempotencyKey = (req.headers['idempotency-key'] as string | undefined) ?? randomUUID();
    try {
      const created = await upstreams.payments('/v1/payments', {
        method: 'POST',
        token: req.caller!.token,
        requestId: req.headers['x-request-id'] as string,
        body: { ...parsed.data, idempotencyKey },
      });
      res.status(201).json(created);
    } catch (e) {
      next(e);
    }
  });

  r.get('/', async (req, res, next) => {
    const accountId = String(req.query.accountId ?? '');
    if (!/^KMA-\d{10}$/.test(accountId)) {
      res.status(400).json({ code: 'ACCOUNT_ID_REQUIRED' });
      return;
    }
    try {
      res.json(await upstreams.payments(`/v1/payments?accountId=${accountId}`, { token: req.caller!.token }));
    } catch (e) {
      next(e);
    }
  });

  r.get('/:id', async (req, res, next) => {
    try {
      res.json(await upstreams.payments(`/v1/payments/${encodeURIComponent(req.params.id)}`, {
        token: req.caller!.token,
      }));
    } catch (e) {
      next(e);
    }
  });

  return r;
}
