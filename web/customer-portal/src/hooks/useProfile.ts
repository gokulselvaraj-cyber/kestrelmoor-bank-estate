import { useQuery } from '@tanstack/react-query';
import { getProfile, listPayees } from '../api/profile';

export function useProfile() {
  return useQuery({ queryKey: ['profile'], queryFn: getProfile });
}

export function usePayees() {
  return useQuery({ queryKey: ['payees'], queryFn: listPayees });
}
