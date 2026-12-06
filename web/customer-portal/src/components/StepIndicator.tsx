export function StepIndicator({ steps, current }: { steps: string[]; current: number }) {
  return (
    <ol className="steps">
      {steps.map((s, i) => (
        <li key={s} className={i === current ? 'current' : i < current ? 'done' : ''} aria-current={i === current}>
          {s}
        </li>
      ))}
    </ol>
  );
}
