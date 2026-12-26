import { ClassLesson, ClassSchedule, Course } from '../model/Entities';
import { I18n } from '../common/I18n';
import { requirePredictable, Result, runCatching, safeCall } from '../common/Result';
import { HttpClient } from './HttpClient';

const URL_MY_LESSONS: string = 'https://kb.chaoxing.com/pc/curriculum/getMyLessons';

interface LessonResponse {
  data?: LessonData;
}

interface LessonData {
  curriculum?: CurriculumData;
  lessonArray?: LessonDataItem[];
}

interface CurriculumData {
  lessonTimeConfigArray?: string[];
  firstWeekDate?: number;
}

interface LessonDataItem {
  courseId?: number | string;
  classId?: number | string;
  name?: string;
  teacherName?: string;
  location?: string;
  dayOfWeek?: number | string;
  beginNumber?: number | string;
  length?: number | string;
  weeks?: string;
}

export async function fetchClassSchedule(client: HttpClient): Promise<Result<ClassSchedule>> {
  return safeCall<ClassSchedule>(async (): Promise<ClassSchedule> => {
    const url: string = URL_MY_LESSONS + '?curTime=' + Date.now().toString();
    const raw: Result<string> = await client.get(url);
    requirePredictable(raw.isSuccess && raw.data !== null, raw.error);
    const parsed = runCatching<LessonResponse>((): LessonResponse => JSON.parse(raw.data as string) as LessonResponse);
    requirePredictable(parsed.isSuccess && parsed.data !== null, I18n.t('course_schedule_parse_error'));
    const response: LessonResponse = parsed.data as LessonResponse;
    requirePredictable(response.data !== undefined, I18n.t('course_schedule_parse_error'));
    const data: LessonData = response.data as LessonData;
    requirePredictable(data.curriculum !== undefined, I18n.t('course_schedule_parse_error'));
    const curriculum: CurriculumData = data.curriculum as CurriculumData;
    requirePredictable(curriculum.lessonTimeConfigArray !== undefined, I18n.t('course_schedule_parse_error'));
    const sectionTimes: string[] = curriculum.lessonTimeConfigArray as string[];
    const lessons: ClassLesson[] = [];
    const rawLessons: LessonDataItem[] = data.lessonArray !== undefined ? data.lessonArray : [];
    for (const item of rawLessons) {
      if (item === null || item === undefined || typeof item.name !== 'string' || item.name.length === 0) {
        continue;
      }
      const dayOfWeek: number = Number(item.dayOfWeek);
      const beginNumber: number = Number(item.beginNumber);
      const length: number = Number(item.length);
      if (!Number.isInteger(dayOfWeek) || dayOfWeek < 1 || dayOfWeek > 7 ||
        !Number.isInteger(beginNumber) || beginNumber < 1) {
        continue;
      }
      const lessonLength: number = Number.isInteger(length) && length > 0 ? length : 1;
      const startMinute: number | null = parseSectionMinute(sectionTimes[beginNumber - 1], true);
      const endMinute: number | null = parseSectionMinute(sectionTimes[beginNumber + lessonLength - 2], false);
      if (startMinute === null || endMinute === null || endMinute <= startMinute) {
        continue;
      }
      const rawCourseId: number = Number(item.courseId);
      const rawClassId: number = Number(item.classId);
      lessons.push({
        courseId: Number.isInteger(rawCourseId) && rawCourseId > 0 ? rawCourseId : 0,
        classId: Number.isInteger(rawClassId) && rawClassId > 0 ? rawClassId : 0,
        courseName: item.name,
        teacherName: typeof item.teacherName === 'string' ? item.teacherName : '',
        location: typeof item.location === 'string' ? item.location : '',
        dayOfWeek: dayOfWeek,
        startMinuteOfDay: startMinute,
        endMinuteOfDay: endMinute,
        weeks: typeof item.weeks === 'string' ? item.weeks : ''
      });
    }
    const firstWeekDate: number = Number(curriculum.firstWeekDate);
    return {
      firstWeekDate: Number.isFinite(firstWeekDate) && firstWeekDate > 0 ? firstWeekDate : 0,
      fetchedAt: Date.now(),
      lessons: lessons
    };
  });
}

function parseSectionMinute(sectionTime: string | undefined, isStart: boolean): number | null {
  if (sectionTime === undefined || sectionTime.length === 0) {
    return null;
  }
  const time: string = isStart ? sectionTime.split('-')[0] : sectionTime.split('-')[1];
  if (time === undefined) {
    return null;
  }
  const parts: string[] = time.trim().split(':');
  if (parts.length !== 2) {
    return null;
  }
  const hour: number = Number(parts[0]);
  const minute: number = Number(parts[1]);
  if (!Number.isInteger(hour) || hour < 0 || hour > 23 || !Number.isInteger(minute) || minute < 0 || minute > 59) {
    return null;
  }
  return hour * 60 + minute;
}

export function currentLessons(schedule: ClassSchedule, timestamp: number, beforeMinutes: number = 30,
  afterMinutes: number = 30): ClassLesson[] {
  const now: Date = new Date(timestamp);
  const dayOfWeek: number = now.getDay() === 0 ? 7 : now.getDay();
  const currentMinute: number = now.getHours() * 60 + now.getMinutes();
  const currentWeek: number = currentWeekOfSemester(schedule.firstWeekDate, now);
  return schedule.lessons.filter((lesson: ClassLesson): boolean =>
    lesson.dayOfWeek === dayOfWeek && isWeekIncluded(lesson.weeks, currentWeek) &&
    lesson.startMinuteOfDay - beforeMinutes <= currentMinute && currentMinute <= lesson.endMinuteOfDay + afterMinutes);
}

export function coursesForCurrentLessons(schedule: ClassSchedule, courses: Course[], timestamp: number): Course[] {
  const matched: Course[] = [];
  for (const lesson of currentLessons(schedule, timestamp)) {
    if (lesson.classId > 0) {
      for (const course of courses) {
        if (course.classId === lesson.classId && !matched.some((item: Course): boolean => item.classId === course.classId)) {
          matched.push(course);
        }
      }
      continue;
    }
    for (const course of courses) {
      if (isCourseNameMatched(lesson.courseName, course.courseName) &&
        !matched.some((item: Course): boolean => item.classId === course.classId)) {
        matched.push(course);
      }
    }
  }
  return matched;
}

function normalizeCourseName(name: string): string {
  const normalized: string = name
    .replace(/[！-～]/g, (value: string): string => String.fromCharCode(value.charCodeAt(0) - 0xfee0))
    .toLowerCase()
    .replace(/[\s()（）\[\]【】《》<>·．._\-—~、，,]/g, '')
    .replace(/(一|二|三|四|五|六|七|八|九|十|\d+|i{1,3}|iv|v)+$/i, '');
  return normalized;
}

function isCourseNameMatched(lessonName: string, courseName: string): boolean {
  const normalizedLesson: string = normalizeCourseName(lessonName);
  const normalizedCourse: string = normalizeCourseName(courseName);
  if (normalizedLesson.length === 0 || normalizedCourse.length === 0) {
    return false;
  }
  if (normalizedLesson.includes(normalizedCourse) || normalizedCourse.includes(normalizedLesson)) {
    return true;
  }
  if (normalizedLesson.length < 2 || normalizedCourse.length < 2) {
    return false;
  }
  const lessonPairs: Set<string> = new Set<string>();
  const coursePairs: Set<string> = new Set<string>();
  for (let i = 0; i < normalizedLesson.length - 1; i++) {
    lessonPairs.add(normalizedLesson.substring(i, i + 2));
  }
  for (let i = 0; i < normalizedCourse.length - 1; i++) {
    coursePairs.add(normalizedCourse.substring(i, i + 2));
  }
  let intersection: number = 0;
  lessonPairs.forEach((pair: string): void => {
    if (coursePairs.has(pair)) {
      intersection++;
    }
  });
  return 2 * intersection / (lessonPairs.size + coursePairs.size) >= 0.5;
}

function currentWeekOfSemester(firstWeekDate: number, now: Date): number {
  if (firstWeekDate <= 0) {
    return 1;
  }
  const firstWeek: Date = new Date(firstWeekDate);
  const firstDay: Date = new Date(firstWeek.getFullYear(), firstWeek.getMonth(), firstWeek.getDate());
  const today: Date = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  const days: number = Math.floor((today.getTime() - firstDay.getTime()) / (24 * 60 * 60 * 1000));
  return Math.floor(days / 7) + 1;
}

function isWeekIncluded(weeksText: string, week: number): boolean {
  const normalized: string = weeksText.replace(/\s/g, '');
  if (normalized.length === 0) {
    return true;
  }
  if ((normalized.includes('单') || normalized.includes('奇')) && week % 2 === 0) {
    return false;
  }
  if ((normalized.includes('双') || normalized.includes('偶')) && week % 2 !== 0) {
    return false;
  }
  const ranges: RegExp = /(\d+)\s*[-~至—]\s*(\d+)/g;
  let range: RegExpExecArray | null = ranges.exec(normalized);
  while (range !== null) {
    const start: number = Number(range[1]);
    const end: number = Number(range[2]);
    if (week >= Math.min(start, end) && week <= Math.max(start, end)) {
      return true;
    }
    range = ranges.exec(normalized);
  }
  const values: Set<number> = new Set<number>();
  const numbers: RegExp = /\d+/g;
  let match: RegExpExecArray | null = numbers.exec(normalized);
  while (match !== null) {
    values.add(Number(match[0]));
    match = numbers.exec(normalized);
  }
  return values.size === 0 || values.has(week);
}
