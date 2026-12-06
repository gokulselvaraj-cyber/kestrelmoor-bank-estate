import { useQuery } from '@tanstack/react-query';
import { getAccount, getBalance, listAccounts, listStatements } from '../api/accounts';
import { useAuth } from '../auth/useAuth';

export function useAccounts() {
  const { clientId } = useAuth();
  return useQuery({ queryKey: ['accounts', clientId], queryFn: listAccounts, enabled: !!clientId });
}

export function useAccount(accountId: string) {
  return useQuery({ queryKey: ['account', accountId], queryFn: () => getAccount(accountId) });
}

export function useBalance(accountId: string) {
  return useQuery({ queryKey: ['balance', accountId], queryFn: () => getBalance(accountId), refetchInterval: 60_000 });
}

export function useStatements(accountId: string) {
  return useQuery({ queryKey: ['statements', accountId], queryFn: () => listStatements(accountId) });
}
