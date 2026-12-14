import type { ErrorKind } from './ErrorPage';

// When Rails fails a request (404 or 500) on an SPA organization, it serves
// the SPA with this meta tag (see ErrorsController and layouts/spa.html.erb)
// so the error page shows at the original URL, whatever route it matches.
export function readServerErrorKind(): ErrorKind | null {
  const status = document.querySelector<HTMLMetaElement>(
    'meta[name="server-error-status"]',
  )?.content;
  if (!status) return null;
  return status === '404' ? 'notFound' : 'serverError';
}
