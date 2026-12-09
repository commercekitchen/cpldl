import { useState, useEffect } from 'react';
import { useParams, useRouteLoaderData } from 'react-router-dom';
import { useTranslation } from 'react-i18next';
import Box from '@mui/material/Box';
import Button from '@mui/material/Button';
import { PageLoader } from '../../../components/PageLoader';
import Alert from '@mui/material/Alert';
import Typography from '@mui/material/Typography';
import { Download } from '@mui/icons-material';
import { DownloadAttachmentRow } from '../components/DownloadAttachmentRow';
import { usePageMetadata } from '../../../app/metadata/usePageMetadata';
import { useAnnounceContentReady } from '../../../layouts/useAnnounceContentReady';
import type { Course } from '../types';
import { useCourseQuery } from '../queries/courseQuery';
import { LessonListContainer } from '../../lessons/components/LessonListContainer';
import { Container } from '@mui/material';
import { CourseCategoryPill } from '../components/CourseCategoryPill';
import { CourseCompletedBadge } from '../components/CourseCompletedBadge';
import { CourseStats } from '../components/CourseStats';
import { previewImageForRecord } from '../../../app/images/previewImages';
import DOMPurify from 'dompurify';
import type { OrganizationConfig } from '../../../app/organization/types';
import { useAuth } from '../../../auth/useAuth';
import { pushGaEvent } from '../../../app/analytics';
import { useLessonsListQuery } from '../../lessons/queries/useLessonsListQuery';
import { useGuestProgress } from '../../progress/useGuestProgress';

function buildCourseTitle(course: Course) {
  return course.seoPageTitle?.trim() || course.title.trim() || 'Course';
}

function buildCourseDescription(course: Course) {
  return course.seoMetaDescription?.trim() || course.summary?.trim() || undefined;
}

export function CoursePage() {
  const { t } = useTranslation();
  const { courseId = '' } = useParams();
  const { data: course, isLoading, error: loadError } = useCourseQuery(courseId);
  const { orgConfig } = useRouteLoaderData('org') as { orgConfig: OrganizationConfig };
  const { status } = useAuth();
  const isGuest = status === 'unauthenticated';
  const showAttachments = !(orgConfig.features?.loginRequired === true && isGuest);

  // The server only tracks progress for signed-in users (CoursePresenter always
  // returns completed: false / lessonsCompletedCount: 0 for anonymous requests),
  // so for guests we derive both from the same localStorage progress that
  // LessonListContainer already uses to check off individual lessons.
  const { data: courseLessons } = useLessonsListQuery({ courseId }, { enabled: isGuest });
  const { isCompleted: isGuestLessonCompleted } = useGuestProgress();

  const [error] = useState<string | null>(null);

  useAnnounceContentReady(!isLoading && Boolean(course));

  usePageMetadata(
    course
      ? {
          title: buildCourseTitle(course),
          description: buildCourseDescription(course),
        }
      : { title: 'Course' },
  );

  useEffect(() => {
    if (!course) return;
    // Signal to GTM that the new UI is handling course_progress, suppressing its page-view trigger.
    // Old-UI subsites never push this, so the GTM trigger continues to work for them unchanged.
    window.dataLayer?.push({ course_progress_js_handled: true });
    if (!course.completed) {
      pushGaEvent('course_progress', {
        course_id: course.id,
        course_name: course.title,
        lessons_completed: course.lessonsCompletedCount ?? 0,
        lessons_total: course.lessonsCount ?? 0,
      });
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [course?.id, course?.completed]);

  if (isLoading) return <PageLoader />;
  if (loadError || !course)
    return <Alert severity="error">{loadError?.message ?? 'Course not found'}</Alert>;
  if (error) return <Alert severity="error">{error ?? 'Error completing course'}</Alert>;

  const attachments = course.attachments ?? [];
  const additionalResources = attachments.filter((item) => item.docType === 'additional-resource');
  const textCopies = attachments.filter((item) => item.docType === 'text-copy');
  const previewImageUrl = previewImageForRecord(course.id);
  const lessonsCount = course.lessonsCount;
  const lessonsCompletedCount = isGuest
    ? (courseLessons?.filter((l) => isGuestLessonCompleted(l.id)).length ??
      course.lessonsCompletedCount)
    : course.lessonsCompletedCount;
  const completed = isGuest
    ? typeof lessonsCount === 'number' && lessonsCount > 0 && lessonsCompletedCount === lessonsCount
    : course.completed;
  const titleBadge = completed
    ? 'Completed'
    : typeof lessonsCount === 'number' && typeof lessonsCompletedCount === 'number'
      ? `[${lessonsCompletedCount} of ${lessonsCount} completed]`
      : null;

  return (
    <Container sx={{ py: 3 }}>
      {completed && (
        <Box sx={{ display: 'flex', justifyContent: 'flex-end', mb: 2 }}>
          <Button
            component="a"
            href={`/courses/${course.id}/complete.pdf`}
            variant="outlined"
            startIcon={<Download />}
            onClick={() => {
              pushGaEvent('certificate_downloaded', {
                course_id: course.id,
                course_name: course.title,
              });
            }}
          >
            {t('courses.downloadCertificate')}
          </Button>
        </Box>
      )}
      <Box
        sx={{
          display: 'flex',
          flexDirection: { xs: 'column', md: 'row' },
          gap: 3,
          alignItems: 'flex-start',
        }}
      >
        <Box
          component="img"
          src={previewImageUrl}
          alt={`${course.title} preview`}
          sx={{
            width: { xs: '100%', md: 280 },
            maxWidth: 360,
            aspectRatio: '4/3',
            borderRadius: 2,
            objectFit: 'cover',
            bgcolor: 'action.hover',
          }}
        />
        <Box sx={{ flex: 1, minWidth: 0 }}>
          <Box sx={{ display: 'flex', alignItems: 'center', flexWrap: 'wrap', gap: 1.5, mb: 1 }}>
            <Typography variant="h4" component="h1">
              {course.title}
            </Typography>
            {completed ? (
              <CourseCompletedBadge />
            ) : (
              titleBadge && (
                <Typography component="span" variant="body2" sx={{
                  color: "text.secondary"
                }}>
                  {titleBadge}
                </Typography>
              )
            )}
          </Box>
          {course.summary && (
            <Typography variant="body1" sx={{ mb: 2 }}>
              {course.summary}
            </Typography>
          )}
          {course.categoryName && <CourseCategoryPill label={course.categoryName.trim()} />}
          {course.contributor?.trim() && (
            <Typography
              variant="body2"
              sx={{
                color: "text.secondary",
                mb: 2
              }}>
              {t('courses.contributedBy', { contributor: course.contributor.trim() })}
            </Typography>
          )}
          <CourseStats course={course} />
        </Box>
      </Box>

      {course.description && (
        <Box
          dangerouslySetInnerHTML={{ __html: DOMPurify.sanitize(course.description) }}
          sx={{
            color: "text.secondary",
            mt: 2,
            '& p': { mt: 0 },
            '& p:last-child': { mb: 0 }
          }} />
      )}

      <LessonListContainer title="Lessons" params={{ courseId: course.id }} />

      {showAttachments && (additionalResources.length > 0 || textCopies.length > 0) && (
        <Box sx={{ mt: 4 }}>
          {additionalResources.length > 0 && (
            <Box sx={{ mb: 3 }}>
              <Typography variant="h6" component="h2" sx={{ mb: 1 }}>
                {t('courses.additionalResources')}
              </Typography>
              <Box sx={{ display: 'flex', flexDirection: 'column', gap: 1 }}>
                {additionalResources.map((item) => (
                  <DownloadAttachmentRow
                    key={`${item.docType}-${item.url}`}
                    fileName={item.fileName}
                    url={item.url}
                    contentType={item.contentType}
                    courseId={course.id}
                    courseName={course.title}
                  />
                ))}
              </Box>
            </Box>
          )}
          {textCopies.length > 0 && (
            <Box>
              <Typography variant="h6" component="h2" sx={{ mb: 1 }}>
                {t('courses.textCopies')}
              </Typography>
              <Box sx={{ display: 'flex', flexDirection: 'column', gap: 1 }}>
                {textCopies.map((item) => (
                  <DownloadAttachmentRow
                    key={`${item.docType}-${item.url}`}
                    fileName={item.fileName}
                    url={item.url}
                    contentType={item.contentType}
                    courseId={course.id}
                    courseName={course.title}
                  />
                ))}
              </Box>
            </Box>
          )}
        </Box>
      )}
    </Container>
  );
}
