import { useParams } from 'react-router-dom';
import { Spinner } from '../components/Spinner';
import { useStatements } from '../hooks/useAccounts';
import { t } from '../i18n';
import { shortDate } from '../utils/format';

export default function Statements() {
  const { accountId = '' } = useParams();
  const { data, isLoading } = useStatements(accountId);
  if (isLoading) {
    return <Spinner />;
  }
  return (
    <section>
      <h1>{t('statements.title')}</h1>
      <ul className="statements">
        {(data ?? []).map((s) => (
          <li key={s.statementId}>
            <a href={`/api${s.downloadPath.replace('/v1', '')}`} download>
              {shortDate(s.periodStart)} to {shortDate(s.periodEnd)}
            </a>
            <span className="muted"> ({s.pageCount} pages)</span>
          </li>
        ))}
      </ul>
    </section>
  );
}
