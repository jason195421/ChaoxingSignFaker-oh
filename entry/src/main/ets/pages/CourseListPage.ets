import { AppState } from '../common/AppState';
import { Course } from '../model/Entities';
import { CourseCard, EmptyStateView, ErrorBanner } from '../components/CommonComponents';
import { glassSoftButton } from '../common/GlassTheme';

@Component
export struct CourseListPage {
  onOpenCourse: (course: Course) => void = () => {};
  @State courses: Course[] = [];
  @State isLoading: boolean = false;
  @State errorMessage: string = '';
  @State isPreferredOnly: boolean = false;

  aboutToAppear(): void {
    this.refresh();
  }

  build() {
    Column() {
      Row() {
        Text($r('app.string.page_courses'))
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))

        Blank()

        Button($r('app.string.action_refresh'))
          .height(34)
          .fontSize(13)
          .padding({ left: 14, right: 14 })
          .attributeModifier(glassSoftButton)
          .onClick(() => {
            this.refresh();
          })
      }
      .width('100%')
      .padding({ left: 18, right: 18, top: 14, bottom: 10 })

      ErrorBanner({ message: this.errorMessage })
        .padding({ left: 18, right: 18 })

      if (this.visibleCourses().length === 0 && !this.isLoading) {
        Column() {
          EmptyStateView({ message: $r('app.string.hint_empty_courses') })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 10 }) {
          ForEach(this.visibleCourses(), (course: Course) => {
            ListItem() {
              CourseCard({
                course: course,
                onTogglePreferred: (courseId: number): void => {
                  this.togglePreferred(courseId);
                },
                onOpen: (selected: Course): void => {
                  this.onOpenCourse(selected);
                }
              })
            }
          }, (course: Course): string => course.courseId.toString())
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 12, right: 12, bottom: 24 })
        .edgeEffect(EdgeEffect.Spring)
      }

      if (this.isLoading) {
        LoadingProgress()
          .width(32)
          .height(32)
          .color($r('app.color.primary'))
          .margin({ bottom: 16 })
      }
    }
    .width('100%')
    .height('100%')
  }

  refresh(): void {
    const state: AppState = AppState.getInstance();
    this.isPreferredOnly = state.getSettings().isPreferredOnly;
    this.isLoading = true;
    this.errorMessage = '';
    state.loadCourses().then((result) => {
      this.isLoading = false;
      if (result.isSuccess && result.data !== null) {
        this.courses = result.data;
      } else {
        this.errorMessage = result.error;
      }
    });
  }

  private visibleCourses(): Course[] {
    if (!this.isPreferredOnly) {
      return this.courses;
    }
    return this.courses.filter((course: Course): boolean => course.isPreferred);
  }

  private togglePreferred(courseId: number): void {
    AppState.getInstance().togglePreferred(courseId);
    this.courses = this.courses.map((course: Course): Course => {
      if (course.courseId === courseId) {
        return {
          courseId: course.courseId,
          classId: course.classId,
          courseName: course.courseName,
          teacherName: course.teacherName,
          className: course.className,
          imageUrl: course.imageUrl,
          schools: course.schools,
          isPreferred: !course.isPreferred
        };
      }
      return course;
    });
  }
}
