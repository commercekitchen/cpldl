import Card from '@mui/material/Card';
import CardContent from '@mui/material/CardContent';
import CardMedia from '@mui/material/CardMedia';
import Typography from '@mui/material/Typography';
import Box from '@mui/material/Box';
import Button from '@mui/material/Button';
import Link from '@mui/material/Link';
import { Link as RouterLink } from 'react-router-dom';
import type { Lesson } from '../types';
import { PlayArrow, Replay, Schedule, Speed } from '@mui/icons-material';
import { useTranslation } from 'react-i18next';
import { previewImageForRecord } from '../../../app/images/previewImages';
import { pushGaEvent } from '../../../app/analytics';
import { useLocale } from '../../../app/locale/LocaleContext';
import { CourseCompletedBadge } from '../../courses/components/CourseCompletedBadge';
import { formatCompletedDate } from '../../courses/utils/formatCompletedDate';
import attLogo from '../../../assets/att_logo.png';

type Props = {
  lesson: Lesson;
  metadata?: React.ReactNode;
  onPlayLesson?: (lesson: Lesson) => void;
  lessonPosition?: { index: number; total: number };
  hideCourseContext?: boolean;
  // Cards near the start of a row are likely above the fold; load those eagerly.
  imageLoading?: 'eager' | 'lazy';
};

export function LessonCard({
  lesson,
  metadata,
  onPlayLesson,
  lessonPosition,
  hideCourseContext,
  imageLoading = 'lazy',
}: Props) {
  const { t } = useTranslation();
  const { locale } = useLocale();
  const imageUrl = previewImageForRecord(lesson.id);
  const durationLabel = lesson.duration
    ? t('courses.durationMins', { count: Math.floor(lesson.duration / 60) })
    : t('lessons.durationUnknown');
  const levelLabel = lesson.level?.trim() || t('lessons.levelTbd');

  const content = (
    <>
      <Box sx={{ position: 'relative' }}>
        <CardMedia
          component="img"
          image={imageUrl}
          alt={`${lesson.title} preview`}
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
        {onPlayLesson ? (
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
              startIcon={lesson.completed ? <Replay /> : <PlayArrow />}
              onClick={() => {
                pushGaEvent('lesson_start', {
                  lesson_id: lesson.id,
                  lesson_name: lesson.title,
                  course_id: lesson.courseId,
                  course_name: lesson.courseTitle,
                });
                onPlayLesson(lesson);
              }}
              aria-label={
                lesson.completed
                  ? `${t('lessons.replay')} ${lesson.title}`
                  : `${t('lessons.playLesson')} ${lesson.title}`
              }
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
              {lesson.completed ? t('lessons.replay') : t('lessons.playLesson')}
            </Button>
          </Box>
        ) : null}
      </Box>
      <CardContent
        sx={{ flex: '1 1 auto', display: 'flex', flexDirection: 'column', minHeight: 0 }}
      >
        <Box sx={{ display: 'flex', alignItems: 'center', flexWrap: 'wrap', gap: 1, mb: 1 }}>
          <Typography variant="h6" component="h3">
            {lesson.title}
          </Typography>
          {lesson.completed && <CourseCompletedBadge />}
        </Box>
        {lesson.completed && lesson.completedAt && (
          <Typography
            variant="body2"
            sx={{
              color: "text.secondary",
              mb: 1
            }}>
            {t('courses.completedOn', { date: formatCompletedDate(lesson.completedAt, locale) })}
          </Typography>
        )}
        {lesson.summary && (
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
            {lesson.summary}
          </Typography>
        )}
        <Box
          sx={{
            display: 'flex',
            flexDirection: 'row',
            alignItems: 'center',
            gap: 2,
            flexWrap: 'wrap',
          }}
        >
          <Box
            role="group"
            aria-label={`${t('courses.durationLabel')}: ${durationLabel}`}
            sx={{ display: 'flex', alignItems: 'center', gap: 1 }}
          >
            <Schedule aria-hidden="true" />
            <Typography variant="body2" aria-hidden="true" sx={{
              color: "text.secondary"
            }}>
              {durationLabel}
            </Typography>
          </Box>
          <Box
            role="group"
            aria-label={`${t('courses.levelLabel')}: ${levelLabel}`}
            sx={{ display: 'flex', alignItems: 'center', gap: 1 }}
          >
            <Speed aria-hidden="true" />
            <Typography variant="body2" aria-hidden="true" sx={{
              color: "text.secondary"
            }}>
              {levelLabel}
            </Typography>
          </Box>
        </Box>
        {metadata && <Box>{metadata}</Box>}
        {lesson.courseId && (lessonPosition || lesson.courseTitle) ? (
          <Typography
            variant="body2"
            sx={{
              color: "text.secondary",
              mt: 2
            }}>
            {lessonPosition ? `Lesson ${lessonPosition.index} of ${lessonPosition.total}` : null}
            {lessonPosition && !hideCourseContext && lesson.courseTitle ? ' · ' : null}
            {!hideCourseContext && lesson.courseTitle ? (
              <Link
                component={RouterLink}
                to={`/courses/${lesson.courseId}`}
                underline="hover"
                color="inherit"
              >
                {lesson.courseTitle}
              </Link>
            ) : null}
          </Typography>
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
      {lesson.attCourse ? (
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
