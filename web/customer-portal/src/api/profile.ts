import { api } from './client';
import { Payee, Profile } from './types';

export const getProfile = () => api<Profile>('/profile');

export const listPayees = () => api<Payee[]>('/profile/payees');
