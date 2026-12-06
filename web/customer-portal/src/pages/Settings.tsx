import { Channel } from '../api/consents';
import { Spinner } from '../components/Spinner';
import { useConsents, useSetConsent } from '../hooks/useConsents';

const CHANNELS: { channel: Channel; label: string }[] = [
  { channel: 'Email', label: 'Email' },
  { channel: 'Sms', label: 'Text message' },
  { channel: 'Post', label: 'Post' },
  { channel: 'Phone', label: 'Phone call' },
];

export default function Settings() {
  const { data, isLoading } = useConsents();
  const set = useSetConsent();
  if (isLoading) {
    return <Spinner />;
  }
  const granted = (c: Channel) => data?.find((d) => d.channel.toLowerCase() === c.toLowerCase())?.granted ?? false;
  return (
    <section>
      <h1>Marketing choices</h1>
      <p>
        Tell us how you are happy to hear about offers. We will always contact you about your accounts and
        payments, whatever you choose here.
      </p>
      <ul className="consents">
        {CHANNELS.map(({ channel, label }) => (
          <li key={channel}>
            <label>
              <input
                type="checkbox"
                checked={granted(channel)}
                disabled={set.isPending}
                onChange={(e) => set.mutate({ channel, granted: e.target.checked })}
              />
              {label}
            </label>
          </li>
        ))}
      </ul>
    </section>
  );
}
