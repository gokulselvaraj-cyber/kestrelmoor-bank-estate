import { api } from './client';
import { Payment } from './types';

export interface NewPayment {
  accountId: string;
  payeeId: string;
  amount: number;
  currency: 'GBP' | 'EUR' | 'USD';
  reference: string;
  confirmedDuplicate?: boolean;
}

export const sendPayment = (p: NewPayment, idempotencyKey: string) =>
  api<Payment>('/payments', { method: 'POST', body: JSON.stringify(p), idempotencyKey });

export const listPayments = (accountId: string) => api<Payment[]>(`/payments?accountId=${accountId}`);
