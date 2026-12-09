import Box from '@mui/material/Box';
import { PageLoader } from '../../../components/PageLoader';
import Alert from '@mui/material/Alert';
import Typography from '@mui/material/Typography';
import { useNavigate } from 'react-router-dom';
import { CourseList } from './CourseList';
import type { ListCoursesParams } from '../api/coursesApi';
import { useCoursesListQuery } from '../queries/useCoursesListQuery';
import { listLessons } from '../../lessons/api/lessonsApi';

type Props = {
  title: string;
  params?: ListCoursesParams;
  headerAction?: React.ReactNode;
  viewAllHref?: string;
  hideWhenEmpty?: boolean;
};

export function CourseListContainer({
  title,
  params,
  headerAction,
  viewAllHref = '/courses',
  hideWhenEmpty = false,
}: Props) {
  const navigate = useNavigate();
  const { data: courses = [], isLoading, error } = useCoursesListQuery(params);

  if (hideWhenEmpty && !isLoading && !error && courses.length === 0) {
    return null;
  }

  const startCourse = async (courseId: string) => {
    try {
      const lessons = await listLessons({ courseId }, {});
      const firstLesson = [...lessons].sort((a, b) => {
        if (a.lessonOrder !== b.lessonOrder) return a.lessonOrder - b.lessonOrder;
        return a.id.localeCompare(b.id);
      })[0];
      if (firstLesson) {
        navigate(`/lessons/${firstLesson.id}`);
        return;
      }
    } catch {
      // Fall through to course detail page.
    }

    navigate(`/courses/${courseId}`);
  };

  return (
    <Box sx={{ my: 3 }}>
      <Box sx={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', mb: 1 }}>
        <Typography variant="h6" component="h2">
          {title}
        </Typography>
        {headerAction}
      </Box>

      {isLoading && (
        // Reserve about a row of cards so sections below don't shift when it loads.
        <Box sx={{ minHeight: 'clamp(376px, 40vh, 460px)', display: 'flex', alignItems: 'center' }}>
          <PageLoader />
        </Box>
      )}
      {error && <Alert severity="error">{error.message}</Alert>}

      {!isLoading && !error && (
        <CourseList
          courses={courses}
          onViewLessons={(id) => navigate(`/courses/${id}`)}
          onStartCourse={(id) => {
            void startCourse(id);
          }}
          viewAllHref={viewAllHref}
        />
      )}
    </Box>
  );
}
