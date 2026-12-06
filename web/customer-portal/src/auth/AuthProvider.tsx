import { User, UserManager, WebStorageStateStore } from 'oidc-client-ts';
import { createContext, ReactNode, useEffect, useMemo, useState } from 'react';

export interface AuthState {
  signedIn: boolean;
  /** The customer's id (KMC-xxxxxxxx), taken from the token's party_id claim. */
  clientId: string | null;
  displayName: string | null;
  accessToken: string | null;
  signIn: () => Promise<void>;
  signOut: () => Promise<void>;
}

export const AuthContext = createContext<AuthState | null>(null);

const manager = new UserManager({
  authority: 'https://login.kestrelmoor.example/realms/retail',
  client_id: 'customer-portal',
  redirect_uri: `${window.location.origin}/login`,
  post_logout_redirect_uri: window.location.origin,
  response_type: 'code',
  scope: 'openid accounts.read accounts.write payments.read payments.write customers.read',
  userStore: new WebStorageStateStore({ store: window.sessionStorage }),
});

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null);

  useEffect(() => {
    const url = new URL(window.location.href);
    if (url.searchParams.has('code')) {
      manager.signinRedirectCallback().then((u) => {
        setUser(u);
        window.history.replaceState({}, '', '/');
      });
    } else {
      manager.getUser().then(setUser);
    }
    manager.events.addUserLoaded(setUser);
    manager.events.addUserSignedOut(() => setUser(null));
  }, []);

  const value = useMemo<AuthState>(() => ({
    signedIn: !!user && !user.expired,
    clientId: (user?.profile['party_id'] as string | undefined) ?? null,
    displayName: user?.profile.given_name ?? null,
    accessToken: user?.access_token ?? null,
    signIn: () => manager.signinRedirect(),
    signOut: () => manager.signoutRedirect(),
  }), [user]);

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}
