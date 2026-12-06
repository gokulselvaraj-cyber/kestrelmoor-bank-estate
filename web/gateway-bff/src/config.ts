import { z } from 'zod';

const schema = z.object({
  PORT: z.coerce.number().default(8080),
  ACCOUNTS_SERVICE_URL: z.string().url().default('http://localhost:8082'),
  PAYMENTS_SERVICE_URL: z.string().url().default('http://localhost:8084'),
  CUSTOMER_SERVICE_URL: z.string().url().default('http://localhost:8083'),
  OIDC_ISSUER: z.string().url().default('https://login.kestrelmoor.internal/realms/retail'),
  OIDC_AUDIENCE: z.string().default('customer-portal'),
  UPSTREAM_TIMEOUT_MS: z.coerce.number().default(3000),
  RATE_LIMIT_PER_MINUTE: z.coerce.number().default(120),
});

export type Config = z.infer<typeof schema>;

export function loadConfig(env: NodeJS.ProcessEnv = process.env): Config {
  return schema.parse(env);
}
