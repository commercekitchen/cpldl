import { isRouteErrorResponse, useRouteError } from 'react-router-dom';
import { ErrorPage } from './ErrorPage';

// Used as a route errorElement: renders our error page in place of React
// Router's default "Unexpected Application Error" screen when a loader or
// component throws.
export function RouteErrorBoundary() {
  const error = useRouteError();
  const notFound = isRouteErrorResponse(error) && error.status === 404;

  if (!notFound) {
    console.error(error);
  }

  return <ErrorPage kind={notFound ? 'notFound' : 'serverError'} />;
}
