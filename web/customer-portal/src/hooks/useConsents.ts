import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Channel, getConsents, setConsent } from '../api/consents';

export function useConsents() {
  return useQuery({ queryKey: ['consents'], queryFn: getConsents });
}

export function useSetConsent() {
  const qc = useQueryClient();
  return useMutation({
    mutationFn: ({ channel, granted }: { channel: Channel; granted: boolean }) => setConsent(channel, granted),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['consents'] }),
  });
}
