import { api } from './client';
import { Account, Balance, ProductCode, StatementSummary } from './types';

export const listAccounts = () => api<Account[]>('/accounts');

export const getAccount = (accountId: string) => api<Account>(`/accounts/${accountId}`);

export const getBalance = (accountId: string) => api<Balance>(`/accounts/${accountId}/balance`);

export const listStatements = (accountId: string) => api<StatementSummary[]>(`/accounts/${accountId}/statements`);

export const openAccount = (productCode: ProductCode, requestedOverdraft?: number) =>
  api<Account>('/accounts', { method: 'POST', body: JSON.stringify({ productCode, requestedOverdraft }) });
