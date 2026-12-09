import DOMPurify from 'dompurify';
import { useEffect } from 'react';
import { useNavigate, useParams, useRouteLoaderData } from 'react-router-dom';
import { useTranslation } from 'react-i18next';
import Box from '@mui/material/Box';
import Button from '@mui/material/Button';
import Container from '@mui/material/Container';
import Divider from '@mui/material/Divider';
import Typography from '@mui/material/Typography';
import { PageLoader } from '../../../components/PageLoader';
import { ArrowBack, CheckCircle, Download, Search } from '@mui/icons-material';
import { useCourseQuery } from '../queries/courseQuery';
import { CourseCategoryPill } from '../components/CourseCategoryPill';
import { CourseStats } from '../components/CourseStats';
import { formatDurationMinutes } from '../utils/duration';
import type { OrganizationConfig } from '../../../app/organization/types';
import { pushGaEvent } from '../../../app/analytics';
import { useAnnounceContentReady } from '../../../layouts/useAnnounceContentReady';

export function CourseCompletedPage() {
  const { t } = useTranslation();
  const { courseId = '' } = useParams();
  const navigate = useNavigate();
  const { data: course, isLoading } = useCourseQuery(courseId);

  useAnnounceContentReady(!isLoading && Boolean(course));

  const rootData = useRouteLoaderData('org') as { orgConfig: OrganizationConfig } | undefined;
  const surveyUrl = course?.surveyUrl || rootData?.orgConfig.features.userSurveyUrl;
  const surveyButtonText = rootData?.orgConfig.features.userSurveyButtonText;

  useEffect(() => {
    if (!course) return;
    pushGaEvent('course_completed', {
      course_id: course.id,
      course_name: course.title,
      lessons_total: course.lessonsCount ?? 0,
    });
  }, [course, course?.id]);

  if (isLoading) return <PageLoader />;

  return (
    <Box>
      {/* Banner */}
      <Box
        sx={{
          bgcolor: 'primary.main',
          py: { xs: 10, md: 14 },
          textAlign: 'center',
          px: 2,
        }}
      >
        <CheckCircle sx={{ fontSize: 80, color: 'primary.contrastText', mb: 3 }} />
        <Typography
          variant="h5"
          sx={{
            color: 'primary.contrastText',
            fontWeight: 400,
            mb: 0.5,
          }}
        >
          Congratulations
        </Typography>
        <Typography
          variant="body1"
          sx={{
            color: 'primary.contrastText',
            opacity: 0.85,
            mb: 1.5,
          }}
        >
          You've Completed
        </Typography>
        <Typography
          variant="h4"
          sx={{
            color: 'primary.contrastText',
            fontWeight: 700,
            mb: 1,
          }}
        >
          {course?.title ?? 'this course'}
        </Typography>
        {course && (
          <Typography
            variant="body1"
            sx={{
              color: 'primary.contrastText',
              opacity: 0.85,
              mb: 2,
            }}
          >
            {t('courses.completedInDuration', {
              duration: formatDurationMinutes(Number(course.totalDuration), t),
            })}
          </Typography>
        )}
        {courseId && (
          <Box sx={{ mb: 2 }}>
            <Button
              component="a"
              href={`/courses/${courseId}/complete.pdf`}
              variant="contained"
              color="secondary"
              startIcon={<Download />}
              onClick={() => {
                pushGaEvent('certificate_downloaded', {
                  course_id: courseId,
                  course_name: course?.title,
                });
              }}
            >
              {t('courses.downloadCertificate')}
            </Button>
          </Box>
        )}
        {course?.categoryName && (
          <CourseCategoryPill label={course.categoryName.trim()} variant="outlined" />
        )}
        {surveyUrl && (
          <Box sx={{ mt: 3 }}>
            <Button
              component="a"
              href={surveyUrl}
              target="_blank"
              rel="noopener noreferrer"
              variant="contained"
              color="secondary"
            >
              {surveyButtonText}
            </Button>
          </Box>
        )}
      </Box>

      {/* Body */}
      <Container sx={{ py: 6, maxWidth: 720 }}>
        {/* Course Overview */}
        <Typography variant="h6" sx={{ mb: 2 }}>
          Course Overview
        </Typography>
        {course?.description && (
          <Box
            dangerouslySetInnerHTML={{ __html: DOMPurify.sanitize(course.description) }}
            sx={{
              color: 'text.secondary',
              mb: 3,
              '& p': { mt: 0 },
              '& p:last-child': { mb: 0 },
            }}
          />
        )}
        {course && <CourseStats course={course} showLessons />}

        <Divider sx={{ my: 4 }} />

        {/* Next Steps */}
        <Typography variant="h6" sx={{ mb: 2 }}>
          Next Steps
        </Typography>
        <Box sx={{ display: 'flex', gap: 2, flexWrap: 'wrap', alignItems: 'center' }}>
          {courseId && (
            <Button
              variant="outlined"
              startIcon={<ArrowBack />}
              onClick={() => navigate(`/courses/${courseId}`)}
            >
              {course?.title ?? 'Back to Course'}
            </Button>
          )}
          <Button variant="contained" startIcon={<Search />} onClick={() => navigate('/courses')}>
            Search for more courses
          </Button>
        </Box>
      </Container>
    </Box>
  );
}
