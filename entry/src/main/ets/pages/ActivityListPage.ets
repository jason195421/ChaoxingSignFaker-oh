import { AppState } from '../common/AppState';
import { I18n } from '../common/I18n';
import { Course, CourseActivitiesParam, SignActivity, SignPageParam } from '../model/Entities';
import { ActivityCard, EmptyStateView, ErrorBanner } from '../components/CommonComponents';

@Component
export struct ActivityListPage {
  @State isOverview: boolean = false;
  @State courses: Course[] = [];
  @State activities: SignActivity[] = [];
  @State isLoading: boolean = false;
  @State errorMessage: string = '';
  private pathStack: NavPathStack | null = null;
  private profileKey: string = 'self';

  @Builder
  refreshMenu() {
    Button({ type: ButtonType.Circle }) {
      Image($r('app.media.ic_refresh_rounded'))
        .width(22)
        .height(22)
        .fillColor($r('app.color.primary'))
    }
    .width(44)
    .height(44)
    .backgroundColor(Color.Transparent)
    .accessibilityText($r('app.string.action_refresh'))
    .enabled(!this.isLoading)
    .onClick(() => {
      this.refresh();
    })
  }

  @Builder
  activityList() {
    Refresh({ refreshing: this.isLoading }) {
      List({ space: 8 }) {
        if (this.activities.length === 0 && this.errorMessage.length === 0) {
          ListItem() {
            Column() {
              EmptyStateView({ message: $r('app.string.hint_empty_activities'), icon: $r('app.media.ic_package_open') })
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.Center)
          }
          .height('100%')
        }
        ForEach(this.activities, (activity: SignActivity) => {
          ListItem() {
            ActivityCard({
              activity: activity,
              isShowCourse: this.isOverview,
              onOpen: (selected: SignActivity): void => {
                AppState.getInstance().recordActivityOpen(selected, Date.now(), this.profileKey);
                const param: SignPageParam = { activity: selected, defaultProfileKey: this.profileKey };
                this.pathStack?.pushPath({ name: 'SignPage', param: param });
              }
            })
          }
        }, (activity: SignActivity): string =>
          `${activity.classId}_${activity.id}_${activity.status}_${activity.userStatus}_${activity.endTime}`)
      }
      .width('100%')
      .height('100%')
      .padding({ top: 12, bottom: 16 })
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
    }
    .width('100%')
    .layoutWeight(1)
    .onRefreshing(() => {
      this.refresh();
    })
  }

  build() {
    NavDestination() {
      Column() {
        if (this.courses.length > 1) {
          Row({ space: 4 }) {
            Image($r('app.media.ic_info'))
              .width(16)
              .height(16)
              .fillColor($r('app.color.text_secondary'))
            Text(I18n.t('merged_course_notice', this.courses.length))
              .fontSize(12)
              .lineHeight(16)
              .fontColor($r('app.color.text_secondary'))
              .layoutWeight(1)
          }
          .width('100%')
          .margin({ top: 8 })
        }

        if (this.errorMessage.length > 0) {
          ErrorBanner({ message: this.errorMessage })
            .margin({ top: 12 })
        }

        if (this.isLoading && this.activities.length === 0) {
          Column() {
            LoadingProgress()
              .width(36)
              .height(36)
              .color($r('app.color.primary'))
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else {
          this.activityList()
        }
      }
      .width('100%')
      .height('100%')
      .padding({ left: 16, right: 16 })
    }
    .title(this.pageTitle())
    .menus(this.refreshMenu())
    .backgroundColor($r('app.color.page_background'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.isOverview = context.pathInfo.name === 'ActivityOverview';
      if (!this.isOverview && context.pathInfo.param !== undefined && context.pathInfo.param !== null) {
        const param: CourseActivitiesParam = context.pathInfo.param as CourseActivitiesParam;
        this.courses = Array.isArray(param.courses) ? param.courses : [];
        this.profileKey = typeof param.profileKey === 'string' && param.profileKey.length > 0 ? param.profileKey : 'self';
      }
      this.refresh(false);
    })
  }

  private pageTitle(): ResourceStr {
    if (this.courses.length === 0) {
      return $r('app.string.page_activities');
    }
    const count: string = this.courses.length > 1 ? ` (x${this.courses.length})` : '';
    return this.courses[0].courseName + count;
  }

  private async refresh(isForceRefresh: boolean = true): Promise<void> {
    if (this.isLoading) {
      return;
    }
    this.isLoading = true;
    this.errorMessage = '';
    const state: AppState = AppState.getInstance();
    let courses: Course[] = this.courses;
    if (this.isOverview) {
      const result = await state.loadCourses(isForceRefresh, 'self');
      if (!result.isSuccess || result.data === null) {
        this.isLoading = false;
        this.errorMessage = result.error;
        return;
      }
      courses = result.data;
    }
    const result = await state.loadActivities(courses, this.profileKey);
    this.isLoading = false;
    if (result.isSuccess && result.data !== null) {
      this.activities = result.data;
    } else {
      this.errorMessage = result.error;
    }
  }
}
