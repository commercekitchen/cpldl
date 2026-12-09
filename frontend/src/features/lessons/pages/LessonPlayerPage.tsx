import { useCallback, useEffect, useRef, useState } from 'react';
import { useNavigate, useParams, Link as RouterLink } from 'react-router-dom'; // or your router
import { useQueryClient } from '@tanstack/react-query';
import Box from '@mui/material/Box';
import CircularProgress from '@mui/material/CircularProgress';
import { PageLoader } from '../../../components/PageLoader';
import Alert from '@mui/material/Alert';
import Typography from '@mui/material/Typography';
import Link from '@mui/material/Link';
import { ArrowBack } from '@mui/icons-material';
import { StorylinePlayer } from '../components/StorylinePlayer';
import { useLessonCompletionListener } from '../hooks/useLessonCompletionListener';
import { completeLesson, listLessons } from '../api/lessonsApi';
import { usePageMetadata } from '../../../app/metadata/usePageMetadata';
import type { Lesson } from '../types';
import { useLessonQuery } from '../queries/lessonQuery';
import { useAuth } from '../../../auth/useAuth';
import {
  markGuestCourseComplete,
  markGuestLessonComplete,
  readGuestProgressStore,
} from '../../progress/guestProgress';
import { pushGaEvent } from '../../../app/analytics';

function buildLessonTitle(lesson: Lesson) {
  return lesson.seoPageTitle?.trim() || lesson.title.trim() || 'Lesson';
}

function buildLessonDescription(lesson: Lesson) {
  return lesson.seoMetaDescription?.trim() || lesson.summary?.trim() || undefined;
}

export function LessonPlayerPage() {
  const { lessonId = '' } = useParams();
  const { data: lesson, isLoading, error: loadError } = useLessonQuery(lessonId);

  const navigate = useNavigate();
  const { status } = useAuth();
  const queryClient = useQueryClient();
  const iframeRef = useRef<HTMLIFrameElement | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [completing, setCompleting] = useState(false);
  const [storylineStatus, setStorylineStatus] = useState<'checking' | 'ready' | 'unavailable'>(
    'checking',
  );

  useEffect(() => {
    if (!lesson) return;

    const url = lesson.storylineUrl;
    if (!url) {
      setStorylineStatus('unavailable');
      return;
    }

    const controller = new AbortController();

    fetch(url, { method: 'HEAD', signal: controller.signal })
      .then((response) => {
        setStorylineStatus(response.ok ? 'ready' : 'unavailable');
      })
      .catch((err: unknown) => {
        if (err instanceof Error && err.name === 'AbortError') return;
        // CORS failure or network error — can't determine availability, let the iframe attempt to load
        setStorylineStatus('ready');
      });

    return () => controller.abort();
  }, [lesson, lesson?.storylineUrl]);

  usePageMetadata(
    lesson
      ? {
          title: buildLessonTitle(lesson),
          description: buildLessonDescription(lesson),
        }
      : { title: 'Lesson' },
  );

  useEffect(() => {
    if (!lesson || storylineStatus !== 'ready') return;
    pushGaEvent('lesson_progress', {
      lesson_id: lesson.id,
      lesson_name: lesson.title,
      course_id: lesson.courseId ?? undefined,
      course_name: lesson.courseTitle ?? undefined,
    });
  }, [lesson, lesson?.id, storylineStatus]);

  const onCompleted = useCallback(async () => {
    if (!lesson) return;

    try {
      setCompleting(true);
      const resp = await completeLesson({
        lessonId: lesson.id,
        courseId: lesson.courseId,
      });

      pushGaEvent('lesson_completed', {
        lesson_id: lesson.id,
        lesson_name: lesson.title,
        course_id: lesson.courseId ?? undefined,
        course_name: lesson.courseTitle ?? undefined,
      });

      if (status === 'unauthenticated') {
        markGuestLessonComplete(lesson.id, lesson.courseId);
      }

      void queryClient.invalidateQueries({ queryKey: ['lessons', 'list'] });
      if (lesson.courseId) {
        void queryClient.invalidateQueries({ queryKey: ['course', lesson.courseId] });
      }

      if (resp.course_completed) {
        if (lesson.courseId) {
          navigate(`/courses/${lesson.courseId}/completed`);
          return;
        }

        navigate('/courses');
        return;
      }

      if (lesson.courseId) {
        const lessons = await listLessons({ courseId: lesson.courseId }, {});
        const ordered = [...lessons].sort((a, b) => {
          if (a.lessonOrder !== b.lessonOrder) return a.lessonOrder - b.lessonOrder;
          return a.id.localeCompare(b.id);
        });

        // Lessons can be completed in any order, so "next" means the next
        // incomplete lesson, not simply the one after this in course order -
        // otherwise finishing the last-ordered lesson would look like course
        // completion even with earlier lessons still outstanding.
        if (status === 'unauthenticated') {
          // The server never reports course_completed for guests (it only tracks
          // progress for signed-in users), so derive it here from the lesson list
          // we already fetched plus the just-updated guest progress store, and
          // cache the result alongside the per-lesson entries for cheap lookup
          // from course-listing views (CourseCard, etc.).
          const completedLessons = readGuestProgressStore();
          const allLessonsCompleted = ordered.every((item) => item.id in completedLessons);
          if (allLessonsCompleted) {
            markGuestCourseComplete(lesson.courseId);
          } else {
            const nextLesson = ordered.find((item) => !(item.id in completedLessons));
            if (nextLesson) {
              navigate(`/lessons/${nextLesson.id}`);
              return;
            }
          }
        } else {
          const nextLesson = ordered.find((item) => !item.completed);
          if (nextLesson) {
            navigate(`/lessons/${nextLesson.id}`);
            return;
          }
        }

        navigate(`/courses/${lesson.courseId}/completed`);
        return;
      }

      if (resp.redirect_path) {
        // If your server tells you where to go, obey it.
        window.location.assign(resp.redirect_path);
        return;
      }

      // Otherwise, navigate somewhere sane (course page, etc.)
      navigate(-1);
    } catch (e) {
      // Don’t block the user; show an error and allow retry (refresh).
      console.error('Failed to complete lesson', lesson.id, e);
      setError(e instanceof Error ? e.message : String(e));
    } finally {
      setCompleting(false);
    }
  }, [lesson, navigate, queryClient, status]);

  // Install listener only once lesson is loaded and iframe is present.
  const { reset: resetCompletionListener } = useLessonCompletionListener({
    iframeRef,
    onCompleted,
    enabled: Boolean(lesson),
  });

  // The route reuses this component instance across lessons (no remount), so the
  // listener's one-shot guard must be reset whenever we land on a new lesson.
  useEffect(() => {
    resetCompletionListener();
  }, [lesson?.id, resetCompletionListener]);

  const iframeTitle = lesson?.title ?? 'Lesson';

  if (isLoading) return <PageLoader />;
  if (loadError || !lesson)
    return <Alert severity="error">{loadError?.message ?? 'Lesson not found'}</Alert>;
  if (error) return <Alert severity="error">{error ?? 'Error completing lesson'}</Alert>;
  if (storylineStatus === 'checking') return <PageLoader />;
  if (storylineStatus === 'unavailable')
    return (
      <Alert severity="error">
        This lesson content could not be loaded. Please contact your administrator if this problem
        persists.
      </Alert>
    );

  return (
    <Box
      sx={{
        display: 'flex',
        flexDirection: 'column',
        width: '100%',
        height: '100%',
      }}
    >
      <Box
        sx={{
          display: 'flex',
          alignItems: 'center',
          flexWrap: 'wrap',
          gap: { xs: 0.5, sm: 2 },
          px: 2,
          py: 1,
          borderBottom: '1px solid',
          borderColor: 'divider',
          bgcolor: 'background.paper',
          flexShrink: 0,
        }}
      >
        {lesson.courseId && (
          <Link
            component={RouterLink}
            to={`/courses/${lesson.courseId}`}
            underline="hover"
            sx={{
              color: 'text.secondary',
              display: 'flex',
              alignItems: 'center',
              gap: 0.5,
              flexShrink: 0,
            }}
          >
            <ArrowBack fontSize="small" />
            <Typography variant="body2">{lesson.courseTitle ?? 'Back to Course'}</Typography>
          </Link>
        )}
        {lesson.courseId && (
          <Typography
            variant="body2"
            sx={{
              color: 'divider',
              userSelect: 'none',
              flexShrink: 0,
            }}
          >
            /
          </Typography>
        )}
        <Typography
          variant="body2"
          sx={{
            fontWeight: 600,
            wordBreak: 'break-word',
            minWidth: 0,
          }}
        >
          {lesson.title}
        </Typography>
      </Box>
      <Box sx={{ flex: 1, position: 'relative', minHeight: 0 }}>
        <StorylinePlayer ref={iframeRef} src={lesson.storylineUrl} title={iframeTitle} />

        {completing && (
          <Box
            sx={{
              position: 'absolute',
              inset: 0,
              display: 'grid',
              placeItems: 'center',
              bgcolor: 'rgba(0,0,0,0.2)',
            }}
          >
            <CircularProgress />
          </Box>
        )}
      </Box>
    </Box>
  );
}
