import { common } from '@kit.AbilityKit';
import { AppState } from '../common/AppState';
import { I18n } from '../common/I18n';
import { Course, SignActivity, SignPageParam } from '../model/Entities';
import { GlassBackdrop } from '../components/GlassBackdrop';
import { CourseActivityPage, ActivityOverviewPage } from './ActivityListPage';
import { AccountManagerPage } from './AccountManagerPage';
import { CourseListPage } from './CourseListPage';
import { FacePhotoManagerPage } from './FacePhotoManagerPage';
import { GroupSignPage } from './GroupSignPage';
import { LocationPickerPage } from './LocationPickerPage';
import { LoginPage } from './LoginPage';
import { SettingsPage } from './SettingsPage';
import { SignPage } from './SignPage';

@Entry
@Component
struct Index {
  @State pathStack: NavPathStack = new NavPathStack();
  @State isLoggedIn: boolean = false;
  @State currentTabIndex: number = 0;

  aboutToAppear(): void {
    const context: common.Context = this.getUIContext().getHostContext() as common.Context;
    I18n.init(context);
    AppState.getInstance().init(context);
    this.isLoggedIn = AppState.getInstance().getAccount() !== null;
  }

  @Builder
  pageMap(name: string) {
    if (name === 'CourseActivities') {
      CourseActivityPage()
    } else if (name === 'SignPage') {
      SignPage()
    } else if (name === 'AccountManager') {
      AccountManagerPage()
    } else if (name === 'FacePhotoManager') {
      FacePhotoManagerPage()
    } else if (name === 'GroupSign') {
      GroupSignPage()
    } else if (name === 'LocationPicker') {
      LocationPickerPage()
    }
  }

  @Builder
  TabBuilder(index: number) {
    Column() {
      Column({ space: 3 }) {
        Text(this.tabIcon(index))
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.currentTabIndex === index ? $r('app.color.primary') : '#CCFFFFFF')
        Text(this.tabLabel(index))
          .fontSize(11)
          .fontWeight(this.currentTabIndex === index ? FontWeight.Bold : FontWeight.Normal)
          .fontColor(this.currentTabIndex === index ? $r('app.color.primary') : '#CCFFFFFF')
      }
      .width('30%')
      .constraintSize({ minWidth: 72, maxWidth: 110 })
      .height(46)
      .justifyContent(FlexAlign.Center)
      .backgroundColor(this.currentTabIndex === index ? '#FFFFFF' : '#00FFFFFF')
      .borderRadius(23)
    }
    .width('100%')
    .height(68)
    .justifyContent(FlexAlign.Center)
    .backgroundColor($r('app.color.primary'))
  }

  build() {
    Stack() {
      GlassBackdrop()
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

      Navigation(this.pathStack) {
        if (this.isLoggedIn) {
          Tabs({ barPosition: BarPosition.End, index: this.currentTabIndex }) {
            TabContent() {
              CourseListPage({
                onOpenCourse: (course: Course): void => {
                  this.pathStack.pushPath({ name: 'CourseActivities', param: course });
                }
              })
            }
            .tabBar(this.TabBuilder(0))

            TabContent() {
              ActivityOverviewPage({
                onOpenActivity: (activity: SignActivity): void => {
                  const param: SignPageParam = {
                    activity: activity,
                    defaultProfileKey: 'self'
                  };
                  this.pathStack.pushPath({ name: 'SignPage', param: param });
                }
              })
            }
            .tabBar(this.TabBuilder(1))

            TabContent() {
              SettingsPage({
                onLogout: (): void => {
                  this.isLoggedIn = false;
                },
                onOpenAccounts: (): void => {
                  this.pathStack.pushPath({ name: 'AccountManager' });
                },
                onOpenGroups: (): void => {
                  this.pathStack.pushPath({ name: 'GroupSign' });
                }
              })
            }
            .tabBar(this.TabBuilder(2))
          }
          .width('100%')
          .height('100%')
          .barHeight(68)
          .barBackgroundColor($r('app.color.primary'))
          .barBackgroundBlurStyle(BlurStyle.NONE)
          .backgroundColor($r('app.color.page_background'))
          .onChange((index: number) => {
            this.currentTabIndex = index;
          })
        } else {
          LoginPage({
            onLoginSuccess: (): void => {
              this.isLoggedIn = true;
            }
          })
        }
      }
      .navDestination(this.pageMap)
      .hideTitleBar(true)
      .backgroundColor('rgba(255,255,255,0)')
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
  }

  private tabIcon(index: number): string {
    if (index === 0) {
      return '▤';
    }
    if (index === 1) {
      return '◷';
    }
    return '⚙';
  }

  private tabLabel(index: number): ResourceStr {
    if (index === 0) {
      return $r('app.string.page_courses');
    }
    if (index === 1) {
      return $r('app.string.page_activities');
    }
    return $r('app.string.page_settings');
  }
}