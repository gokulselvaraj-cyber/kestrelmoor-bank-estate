import { api } from './client';

export type Channel = 'Email' | 'Sms' | 'Post' | 'Phone';

export interface ConsentView {
  channel: string;
  granted: boolean;
  recordedAt: string;
}

export const getConsents = () => api<ConsentView[]>('/profile/consents');

export const setConsent = (channel: Channel, granted: boolean) =>
  api<void>('/profile/consents', { method: 'PUT', body: JSON.stringify({ channel, granted }) });
