import { Router } from 'express';
import { Upstreams } from '../clients/upstreams';

interface CustomerResponse {
  customerId: string;
  fullName: string;
  dateOfBirth: string;
  email: string;
  mobilePhone: string;
  address?: { line1: string; line2?: string; town: string; postcode: string; country: string };
  kycStatus: string;
  underLegalHold: boolean;
}

/** Profile for the signed-in customer. The date of birth and legal-hold flag are not passed to the browser. */
export function profileRouter(upstreams: Upstreams) {
  const r = Router();

  r.get('/', async (req, res, next) => {
    try {
      const c = await upstreams.customers<CustomerResponse>(`/v1/customers/${req.caller!.partyId}`, {
        token: req.caller!.token,
        requestId: req.headers['x-request-id'] as string,
      });
      res.json({
        customerId: c.customerId,
        fullName: c.fullName,
        email: c.email,
        mobilePhone: maskPhone(c.mobilePhone),
        address: c.address,
        verified: c.kycStatus === 'PASSED',
      });
    } catch (e) {
      next(e);
    }
  });

  r.get('/payees', async (req, res, next) => {
    try {
      res.json(await upstreams.payments('/v1/payees', { token: req.caller!.token }));
    } catch (e) {
      next(e);
    }
  });

  return r;
}

export function maskPhone(phone: string): string {
  const digits = phone.replace(/\s+/g, '');
  return digits.length <= 4 ? digits : `${'*'.repeat(digits.length - 4)}${digits.slice(-4)}`;
}
