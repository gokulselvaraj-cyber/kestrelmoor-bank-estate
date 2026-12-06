import { api } from './client';

export type Frequency = 'WEEKLY' | 'MONTHLY' | 'QUARTERLY' | 'ANNUAL';

export interface StandingOrder {
  standingOrderId: string;
  payeeId: string;
  amount: number;
  reference: string;
  frequency: Frequency;
  nextPayment: string;
  finalPayment?: string;
  status: 'ACTIVE' | 'COMPLETED' | 'CANCELLED' | 'SUSPENDED';
  lastResult?: string;
}

export interface NewStandingOrder {
  payeeId: string;
  amount: number;
  reference: string;
  frequency: Frequency;
  firstPayment: string;
  finalPayment?: string;
}

export const listStandingOrders = (accountId: string) =>
  api<StandingOrder[]>(`/accounts/${accountId}/standing-orders`);

export const createStandingOrder = (accountId: string, order: NewStandingOrder) =>
  api<StandingOrder>(`/accounts/${accountId}/standing-orders`, { method: 'POST', body: JSON.stringify(order) });

export const cancelStandingOrder = (accountId: string, orderId: string) =>
  api<void>(`/accounts/${accountId}/standing-orders/${orderId}`, { method: 'DELETE' });
