import { Router } from 'express';
import { z } from 'zod';
import { Upstreams } from '../clients/upstreams';

const setSchema = z.object({
  channel: z.enum(['Email', 'Sms', 'Post', 'Phone']),
  granted: z.boolean(),
});

export function consentsRouter(upstreams: Upstreams) {
  const r = Router();

  r.get('/', async (req, res, next) => {
    try {
      res.json(await upstreams.customers(`/v1/customers/${req.caller!.partyId}/consents`,
        { token: req.caller!.token }));
    } catch (e) {
      next(e);
    }
  });

  r.put('/', async (req, res, next) => {
    const parsed = setSchema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ code: 'VALIDATION_FAILED' });
      return;
    }
    try {
      await upstreams.customers(`/v1/customers/${req.caller!.partyId}/consents`, {
        method: 'PUT',
        token: req.caller!.token,
        body: parsed.data,
      });
      res.status(204).end();
    } catch (e) {
      next(e);
    }
  });

  return r;
}
