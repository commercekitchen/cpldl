import i18n from './i18n/i18n';

declare global {
  interface Window {
    dataLayer?: Record<string, unknown>[];
  }
}

// GTM merges every push into one persistent data model, and the SPA never
// reloads the page to reset it, so a Data Layer Variable keeps returning the
// last value pushed for its key. Clearing these on every push stops values from
// one event leaking into the next (e.g. a stale lesson_name on a download).
// Add any new event parameter here.
const EVENT_PARAM_KEYS = [
  'course_id',
  'course_name',
  'lesson_id',
  'lesson_name',
  'lessons_completed',
  'lessons_total',
  'file_name',
] as const;

// Every event carries the site language in effect when it fires, rather than
// a page-load or user-level value: learners often switch language mid-visit,
// and shared public terminals make user-scoped values meaningless.
export function pushGaEvent(event: string, params: Record<string, unknown> = {}) {
  window.dataLayer = window.dataLayer || [];
  const cleared = Object.fromEntries(EVENT_PARAM_KEYS.map((key) => [key, undefined]));
  window.dataLayer.push({ event, ...cleared, site_language: i18n.language, ...params });
}
