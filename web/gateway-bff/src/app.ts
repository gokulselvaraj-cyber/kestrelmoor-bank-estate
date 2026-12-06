import express from 'express';
import helmet from 'helmet';
import pinoHttp from 'pino-http';
import { Config } from './config';
import { requireAuth } from './middleware/auth';
import { errorHandler } from './middleware/errors';
import { rateLimiter } from './middleware/rateLimit';
import { requestId } from './middleware/requestId';
import { accountsRouter } from './routes/accounts';
import { paymentsRouter } from './routes/payments';
import { consentsRouter } from './routes/consents';
import { profileRouter } from './routes/profile';
import { standingOrdersRouter } from './routes/standingOrders';
import { Upstreams } from './clients/upstreams';

export function createApp(config: Config, upstreams = new Upstreams(config)) {
  const app = express();
  app.disable('x-powered-by');
  app.use(helmet());
  app.use(express.json({ limit: '64kb' }));
  app.use(requestId());
  app.use(pinoHttp({ redact: ['req.headers.authorization'] }));

  app.get('/healthz', (_req, res) => res.json({ status: 'ok' }));

  app.use('/api', rateLimiter(config.RATE_LIMIT_PER_MINUTE), requireAuth(config));
  app.use('/api/accounts', accountsRouter(upstreams));
  app.use('/api/accounts', standingOrdersRouter(upstreams));
  app.use('/api/payments', paymentsRouter(upstreams));
  app.use('/api/profile/consents', consentsRouter(upstreams));
  app.use('/api/profile', profileRouter(upstreams));

  app.use(errorHandler);
  return app;
}
