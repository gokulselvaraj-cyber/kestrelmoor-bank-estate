const QUESTIONS: { q: string; a: string }[] = [
  {
    q: 'When will my payment arrive?',
    a: 'Payments made before 10pm on a working day usually arrive the same day. After 10pm, or at the '
      + 'weekend, they are sent on the next working day.',
  },
  {
    q: 'Why is my payment being checked?',
    a: 'We check some payments to protect you from fraud, for example large payments or payments to someone '
      + 'you have only just added. We will contact you if we need anything.',
  },
  {
    q: 'How do I get a paper statement?',
    a: 'Statements are online every month. Call us if you need a printed copy.',
  },
  {
    q: 'What is a pending payment?',
    a: 'Money set aside for a payment that has not gone yet. It is taken off your available balance straight away.',
  },
];

export default function Help() {
  return (
    <section>
      <h1>Help</h1>
      {QUESTIONS.map(({ q, a }) => (
        <details key={q}>
          <summary>{q}</summary>
          <p>{a}</p>
        </details>
      ))}
    </section>
  );
}
