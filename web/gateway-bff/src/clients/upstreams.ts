import { Config } from '../config';
import { AccountsApi, Configuration } from '../generated';
import { call, CallOptions } from './http';

/** One place that knows the three back-end services the portal needs. */
export class Upstreams {
  constructor(private readonly config: Config) {}

  accountsApi(token: string): AccountsApi {
    return new AccountsApi(
      new Configuration({ basePath: this.config.ACCOUNTS_SERVICE_URL, accessToken: token }),
    );
  }

  payments<T>(path: string, opts: CallOptions): Promise<T> {
    return call<T>('payments-service', this.config.PAYMENTS_SERVICE_URL, path, this.config.UPSTREAM_TIMEOUT_MS, opts);
  }

  customers<T>(path: string, opts: CallOptions): Promise<T> {
    return call<T>('customer-service', this.config.CUSTOMER_SERVICE_URL, path, this.config.UPSTREAM_TIMEOUT_MS, opts);
  }

  accounts<T>(path: string, opts: CallOptions): Promise<T> {
    return call<T>('accounts-service', this.config.ACCOUNTS_SERVICE_URL, path, this.config.UPSTREAM_TIMEOUT_MS, opts);
  }
}
