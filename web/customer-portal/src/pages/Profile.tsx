import { Spinner } from '../components/Spinner';
import { useProfile } from '../hooks/useProfile';
import { t } from '../i18n';

export default function Profile() {
  const { data, isLoading } = useProfile();
  if (isLoading || !data) {
    return <Spinner />;
  }
  return (
    <section>
      <h1>{t('profile.title')}</h1>
      <dl className="profile">
        <dt>Name</dt>
        <dd>{data.fullName}</dd>
        <dt>Customer number</dt>
        <dd>{data.customerId}</dd>
        <dt>Email</dt>
        <dd>{data.email}</dd>
        <dt>Mobile</dt>
        <dd>{data.mobilePhone}</dd>
        {data.address && (
          <>
            <dt>Address</dt>
            <dd>
              {data.address.line1}
              {data.address.line2 && <>, {data.address.line2}</>}, {data.address.town} {data.address.postcode}
            </dd>
          </>
        )}
      </dl>
      <p className="muted">To change your name or address, call us or visit a branch.</p>
    </section>
  );
}
