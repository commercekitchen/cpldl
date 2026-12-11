import Card from '@mui/material/Card';
import CardContent from '@mui/material/CardContent';
import CardMedia from '@mui/material/CardMedia';
import Typography from '@mui/material/Typography';
import Box from '@mui/material/Box';
import Button from '@mui/material/Button';
import type { Course } from '../types';
import { Download, PlayArrow } from '@mui/icons-material';
import { useTranslation } from 'react-i18next';
import { CourseCategoryPill } from './CourseCategoryPill';
import { CourseCompletedBadge } from './CourseCompletedBadge';
import { CourseStats } from './CourseStats';
import { previewImageForRecord } from '../../../app/images/previewImages';
import { pushGaEvent } from '../../../app/analytics';
import { useLocale } from '../../../app/locale/LocaleContext';
import { formatCompletedDate } from '../utils/formatCompletedDate';
import attLogo from '../../../assets/att_logo.png';

type Props = {
  course: Course;
  metadata?: React.ReactNode;
  onViewLessons?: (course: Course) => void;
  onStartCourse?: (course: Course) => void;
  // Cards near the start of a row are likely above the fold; load those eagerly.
  imageLoading?: 'eager' | 'lazy';
};

export function CourseCard({
  course,
  metadata,
  onViewLessons,
  onStartCourse,
  imageLoading = 'lazy',
}: Props) {
  const { t } = useTranslation();
  const { locale } = useLocale();
  const imageUrl = previewImageForRecord(course.id);
  const categoryLabel = course.categoryName?.trim();
  const content = (
    <>
      <Box sx={{ position: 'relative' }}>
        <CardMedia
          component="img"
          image={imageUrl}
          alt={`${course.title} preview`}
          width={488}
          height={325}
          loading={imageLoading}
          decoding="async"
          sx={{
            height: 180,
            minHeight: 120,
            flexShrink: 1,
            objectFit: 'cover',
          }}
        />
        {onStartCourse ? (
          <Box
            sx={{
              position: 'absolute',
              inset: 0,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              background: 'linear-gradient(180deg, rgba(0,0,0,0.08) 0%, rgba(0,0,0,0.45) 100%)',
            }}
          >
            <Button
              variant="text"
              color="inherit"
              startIcon={<PlayArrow />}
              onClick={() => {
                pushGaEvent('user_open_course', {
                  course_id: course.id,
                  course_name: course.title,
                });
                onStartCourse(course);
              }}
              aria-label={`${t('courses.startCourse')} ${course.title}`}
              sx={{
                color: '#fff',
                fontWeight: 700,
                textTransform: 'none',
                backgroundColor: 'rgba(0, 0, 0, 0.35)',
                '&:hover, &:focus-visible': {
                  backgroundColor: 'rgba(0, 0, 0, 0.5)',
                },
                '&:focus-visible': {
                  outline: '3px solid #fff',
                  outlineOffset: -2,
                  boxShadow: '0 0 0 5px rgba(0, 0, 0, 0.6)',
                },
              }}
            >
              {t('courses.startCourse')}
            </Button>
          </Box>
        ) : null}
      </Box>
      <CardContent
        sx={{ flex: '1 1 auto', display: 'flex', flexDirection: 'column', minHeight: 0 }}
      >
        <Box sx={{ display: 'flex', alignItems: 'center', flexWrap: 'wrap', gap: 1, mb: 1 }}>
          <Typography variant="h6" component="h3">
            {course.title}
          </Typography>
          {course.completed && <CourseCompletedBadge />}
        </Box>
        {course.completed && course.completedAt && (
          <Typography
            variant="body2"
            sx={{
              color: "text.secondary",
              mb: 1
            }}>
            {t('courses.completedOn', { date: formatCompletedDate(course.completedAt, locale) })}
          </Typography>
        )}
        {course.summary && (
          <Typography
            variant="body2"
            sx={{
              color: "text.secondary",
              mb: 2,
              display: '-webkit-box',
              WebkitLineClamp: 2,
              WebkitBoxOrient: 'vertical',
              overflow: 'hidden'
            }}>
            {course.summary}
          </Typography>
        )}
        {categoryLabel && <CourseCategoryPill label={categoryLabel} />}
        <CourseStats course={course} showLessons />
        {metadata && <Box>{metadata}</Box>}
        {onViewLessons ? (
          <Button
            variant="outlined"
            color="primary"
            size="small"
            onClick={() => {
              pushGaEvent('user_open_course', {
                course_id: course.id,
                course_name: course.title,
              });
              onViewLessons(course);
            }}
            sx={{ mt: 2 }}
          >
            {t('courses.viewLessons')}
          </Button>
        ) : null}
        {course.completed ? (
          <Button
            component="a"
            href={`/courses/${course.id}/complete.pdf`}
            variant="text"
            color="primary"
            size="small"
            startIcon={<Download />}
            aria-label={`${t('courses.downloadCertificate')}: ${course.title}`}
            onClick={() => {
              pushGaEvent('certificate_downloaded', {
                course_id: course.id,
                course_name: course.title,
              });
            }}
            sx={{ mt: onViewLessons ? 1 : 2 }}
          >
            {t('courses.downloadCertificate')}
          </Button>
        ) : null}
      </CardContent>
    </>
  );

  return (
    <Card
      sx={{
        minHeight: 'clamp(376px, 40vh, 460px)',
        display: 'flex',
        flexDirection: 'column',
        position: 'relative',
      }}
    >
      {course.attCourse ? (
        <Box
          sx={{
            position: 'absolute',
            top: 12,
            right: 12,
            zIndex: 2,
            backgroundColor: '#fff',
            borderRadius: '999px',
            px: 1.5,
            py: 0.5,
            minHeight: 28,
            display: 'inline-flex',
            alignItems: 'center',
            justifyContent: 'center',
          }}
        >
          <Box
            component="img"
            src={attLogo}
            alt="ATT logo"
            sx={{ height: 16, width: 'auto' }} />
        </Box>
      ) : null}
      {content}
    </Card>
  );
}
