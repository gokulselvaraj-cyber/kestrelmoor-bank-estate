import { NextFunction, Request, Response } from 'express';
import { createRemoteJWKSet, jwtVerify } from 'jose';
import { Config } from '../config';

export interface Caller {
  partyId: string;
  scopes: string[];
  token: string;
}

declare global {
  // eslint-disable-next-line @typescript-eslint/no-namespace
  namespace Express {
    interface Request {
      caller?: Caller;
    }
  }
}

export function requireAuth(config: Config) {
  const jwks = createRemoteJWKSet(new URL(`${config.OIDC_ISSUER}/protocol/openid-connect/certs`));
  return async (req: Request, res: Response, next: NextFunction) => {
    const header = req.headers.authorization ?? '';
    if (!header.startsWith('Bearer ')) {
      res.status(401).json({ code: 'UNAUTHENTICATED' });
      return;
    }
    const token = header.slice('Bearer '.length);
    try {
      const { payload } = await jwtVerify(token, jwks, {
        issuer: config.OIDC_ISSUER,
        audience: config.OIDC_AUDIENCE,
      });
      const partyId = String(payload['party_id'] ?? '');
      if (!/^KMC-\d{8}$/.test(partyId)) {
        res.status(403).json({ code: 'NO_PARTY' });
        return;
      }
      req.caller = { partyId, scopes: String(payload['scope'] ?? '').split(' '), token };
      next();
    } catch {
      res.status(401).json({ code: 'INVALID_TOKEN' });
    }
  };
}
