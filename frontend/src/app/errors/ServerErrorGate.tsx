import { Outlet, useLocation } from 'react-router-dom';
import { ErrorPage } from './ErrorPage';
import { readServerErrorKind } from './serverErrorStatus';

const serverErrorKind = readServerErrorKind();

// Shows the server's error page for the URL the browser originally loaded.
// The initial history entry always has the key "default", so as soon as the
// user navigates anywhere else the app renders normally.
export function ServerErrorGate() {
  const location = useLocation();

  if (serverErrorKind && location.key === 'default') {
    return <ErrorPage kind={serverErrorKind} />;
  }

  return <Outlet />;
}
