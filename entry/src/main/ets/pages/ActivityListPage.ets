import { AppState } from '../common/AppState';
import { Course, SignActivity, SignPageParam } from '../model/Entities';
import { ActivityCard, EmptyStateView, ErrorBanner } from '../components/CommonComponents';
import { glassSoftButton } from '../common/GlassTheme';

@Component
export struct ActivityOverviewPage {
  onOpenActivity: (activity: SignActivity) => void = () => {};
  @State activities: SignActivity[] = [];
  @State isLoading: boolean = false;
  @State errorMessage: string = '';
  private requestSequence: number = 0;

  aboutToAppear(): void {
    this.refresh(false);
  }

  build() {
    Column() {
      Row() {
        Text($r('app.string.page_activities'))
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

      if (this.activities.length === 0 && !this.isLoading) {
        Column() {
          EmptyStateView({ message: $r('app.string.hint_empty_activities') })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 10 }) {
          ForEach(this.activities, (activity: SignActivity) => {
            ListItem() {
              ActivityCard({ activity: activity, onOpen: this.onOpenActivity })
            }
          }, (activity: SignActivity): string => activity.id.toString())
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

  refresh(isForceRefresh: boolean = true): void {
    const requestSequence: number = ++this.requestSequence;
    this.isLoading = true;
    this.errorMessage = '';
    const state: AppState = AppState.getInstance();
    state.loadCourses(isForceRefresh).then((result) => {
      if (requestSequence !== this.requestSequence) {
        return;
      }
      if (!result.isSuccess || result.data === null) {
        this.isLoading = false;
        this.errorMessage = result.error;
        return;
      }
      state.loadActivities(result.data).then((activitiesResult) => {
        if (requestSequence !== this.requestSequence) {
          return;
        }
        this.isLoading = false;
        if (!activitiesResult.isSuccess || activitiesResult.data === null) {
          this.activities = [];
          this.errorMessage = activitiesResult.error;
          return;
        }
        this.activities = activitiesResult.data;
      });
    });
  }
}

@Component
export struct CourseActivityPage {
  @State course: Course | null = null;
  @State activities: SignActivity[] = [];
  @State isLoading: boolean = false;
  @State errorMessage: string = '';
  private pathStack: NavPathStack | null = null;

  build() {
    NavDestination() {
      Column() {
        ErrorBanner({ message: this.errorMessage })
          .padding({ left: 18, right: 18, top: 10 })

        if (this.activities.length === 0 && !this.isLoading) {
          Column() {
            EmptyStateView({ message: $r('app.string.hint_empty_activities') })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
        } else {
          List({ space: 10 }) {
            ForEach(this.activities, (activity: SignActivity) => {
              ListItem() {
                ActivityCard({
                  activity: activity,
                  onOpen: (selected: SignActivity): void => {
                    if (this.pathStack !== null) {
                      const signParam: SignPageParam = {
                        activity: selected,
                        defaultProfileKey: 'self'
                      };
                      this.pathStack.pushPath({ name: 'SignPage', param: signParam });
                    }
                  }
                })
              }
            }, (activity: SignActivity): string => activity.id.toString())
          }
          .width('100%')
          .layoutWeight(1)
          .padding({ left: 12, right: 12, top: 8, bottom: 24 })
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
    .title(this.course !== null ? this.course.courseName : $r('app.string.page_activities'))
    .backgroundColor($r('app.color.page_background'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      const param: Course = context.pathInfo.param as Course;
      if (param !== undefined) {
        this.course = param;
        this.refresh();
      }
    })
  }

  refresh(): void {
    if (this.course === null) {
      return;
    }
    this.isLoading = true;
    this.errorMessage = '';
    const current: Course = this.course as Course;
    AppState.getInstance().api.fetchActivities(current.courseId, current.classId, current.courseName).then((result) => {
      this.isLoading = false;
      if (result.isSuccess && result.data !== null) {
        this.activities = result.data;
      } else {
        this.errorMessage = result.error;
      }
    });
  }
}
