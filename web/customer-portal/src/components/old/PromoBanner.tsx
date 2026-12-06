import { useState } from 'react';

/** Spring 2025 switching offer banner. */
export function PromoBanner() {
  const [hidden, setHidden] = useState(false);
  if (hidden) {
    return null;
  }
  return (
    <aside className="promo">
      <p>
        Switch your current account to Kestrelmoor by 30 April 2025 and get £175. Terms apply.
      </p>
      <button type="button" onClick={() => setHidden(true)} aria-label="Close offer">
        ×
      </button>
    </aside>
  );
}
