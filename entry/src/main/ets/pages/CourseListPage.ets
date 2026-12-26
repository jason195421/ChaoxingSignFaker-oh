import { AppState } from '../common/AppState';
import { AppSettings, Course } from '../model/Entities';
import { CourseCard, EmptyStateView, ErrorBanner } from '../components/CommonComponents';
import { glassPrimaryButton, glassSoftButton } from '../common/GlassTheme';
import { I18n } from '../common/I18n';

@Component
export struct CourseListPage {
  onOpenCourse: (course: Course) => void = () => {};
  @State courses: Course[] = [];
  @State isLoading: boolean = false;
  @State errorMessage: string = '';
  @State isPreferredOnly: boolean = false;
  private requestSequence: number = 0;

  aboutToAppear(): void {
    this.refresh(false);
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
          EmptyStateView({
            message: this.courses.length > 0 && this.isPreferredOnly ?
              I18n.t('hint_empty_preferred_courses') : I18n.t('hint_empty_courses')
          })
          if (this.courses.length > 0 && this.isPreferredOnly) {
            Button(I18n.t('action_show_all_courses'))
              .height(38)
              .fontSize(14)
              .padding({ left: 18, right: 18 })
              .attributeModifier(glassPrimaryButton)
              .margin({ top: 16 })
              .onClick(() => {
                this.showAllCourses();
              })
          }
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
          }, (course: Course): string => course.courseId.toString() + '_' + course.classId.toString())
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
    .onVisibleAreaChange([0.0, 1.0], (isVisible: boolean, currentRatio: number) => {
      if (isVisible && currentRatio > 0.0) {
        this.isPreferredOnly = AppState.getInstance().getSettings().isPreferredOnly;
      }
    })
  }

  refresh(isForceRefresh: boolean = true): void {
    const requestSequence: number = ++this.requestSequence;
    const state: AppState = AppState.getInstance();
    this.isPreferredOnly = state.getSettings().isPreferredOnly;
    this.isLoading = true;
    this.errorMessage = '';
    state.loadCourses(isForceRefresh).then((result) => {
      if (requestSequence !== this.requestSequence) {
        return;
      }
      this.isLoading = false;
      if (result.isSuccess && result.data !== null) {
        this.courses = result.data;
      } else {
        this.errorMessage = result.error;
      }
    });
  }

  private showAllCourses(): void {
    const state: AppState = AppState.getInstance();
    const settings: AppSettings = state.getSettings();
    settings.isPreferredOnly = false;
    state.saveSettings(settings);
    this.isPreferredOnly = false;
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
