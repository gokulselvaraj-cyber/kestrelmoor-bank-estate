import { NextFunction, Request, Response } from 'express';
import { UpstreamError } from '../clients/http';

export function errorHandler(err: unknown, req: Request, res: Response, _next: NextFunction) {
  if (err instanceof UpstreamError) {
    const status = err.status >= 500 ? 502 : err.status;
    res.status(status).json({ code: err.code ?? 'UPSTREAM_ERROR', service: err.service });
    return;
  }
  req.log?.error({ err }, 'unhandled error');
  res.status(500).json({ code: 'INTERNAL_ERROR' });
}
