import { useAuth } from '../auth/useAuth';

export default function Login() {
  const { signIn } = useAuth();
  return (
    <section className="login">
      <h1>Kestrelmoor online banking</h1>
      <p>Sign in with your Kestrelmoor app or your customer number and passcode.</p>
      <button type="button" className="primary" onClick={() => signIn()}>Sign in</button>
    </section>
  );
}
