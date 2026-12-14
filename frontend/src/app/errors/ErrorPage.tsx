import { useMemo } from 'react';
import { Link as RouterLink } from 'react-router-dom';
import { useTranslation } from 'react-i18next';
import Box from '@mui/material/Box';
import Button from '@mui/material/Button';
import Container from '@mui/material/Container';
import Typography from '@mui/material/Typography';
import { ErrorOutlined, SearchOff } from '@mui/icons-material';
import { usePageMetadata } from '../metadata/usePageMetadata';

export type ErrorKind = 'notFound' | 'serverError';

type Props = {
  kind: ErrorKind;
};

export function ErrorPage({ kind }: Props) {
  const { t } = useTranslation();
  const isNotFound = kind === 'notFound';
  const Icon = isNotFound ? SearchOff : ErrorOutlined;

  const metadata = useMemo(
    () => ({ title: t(`errors.${kind}.title`), robots: 'noindex' }),
    [kind, t],
  );
  usePageMetadata(metadata);

  return (
    <Container maxWidth="sm" sx={{ py: { xs: 6, md: 10 }, textAlign: 'center' }}>
      <Icon sx={{ fontSize: 72, color: 'primary.main', mb: 2 }} aria-hidden />
      <Typography
        variant="overline"
        component="p"
        sx={{ color: 'text.secondary', fontWeight: 600, letterSpacing: 2 }}
      >
        {t('errors.code', { code: isNotFound ? 404 : 500 })}
      </Typography>
      <Typography variant="h4" component="h1" sx={{ fontWeight: 700, mb: 2 }}>
        {t(`errors.${kind}.title`)}
      </Typography>
      <Typography variant="body1" sx={{ color: 'text.secondary', mb: 4 }}>
        {t(`errors.${kind}.message`)}
      </Typography>
      <Box sx={{ display: 'flex', gap: 2, justifyContent: 'center', flexWrap: 'wrap' }}>
        <Button component={RouterLink} to="/" variant="contained">
          {t('errors.goHome')}
        </Button>
        {isNotFound ? (
          <Button component={RouterLink} to="/courses" variant="outlined">
            {t('errors.browseCourses')}
          </Button>
        ) : (
          <Button variant="outlined" onClick={() => window.location.reload()}>
            {t('errors.tryAgain')}
          </Button>
        )}
      </Box>
    </Container>
  );
}
