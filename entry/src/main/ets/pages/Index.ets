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
    }
  }

  @Builder
  TabBuilder(index: number) {
    Column() {
      Column({ space: 2 }) {
        Text(this.tabIcon(index))
          .fontSize(18)
          .fontColor(this.currentTabIndex === index ? $r('app.color.primary') : $r('app.color.text_secondary'))
        Text(this.tabLabel(index))
          .fontSize(11)
          .fontWeight(this.currentTabIndex === index ? FontWeight.Bold : FontWeight.Normal)
          .fontColor(this.currentTabIndex === index ? $r('app.color.primary') : $r('app.color.text_secondary'))
      }
      .width('30%')
      .constraintSize({ minWidth: 68, maxWidth: 104 })
      .height(48)
      .justifyContent(FlexAlign.Center)
      .backgroundColor(this.currentTabIndex === index ? $r('app.color.glass_surface_strong') : 'rgba(255,255,255,0)')
      .backgroundBlurStyle(this.currentTabIndex === index ? BlurStyle.Thin : BlurStyle.NONE)
      .border({
        width: this.currentTabIndex === index ? 1 : 0,
        color: this.currentTabIndex === index ? $r('app.color.glass_border') : 'rgba(255,255,255,0)'
      })
      .borderRadius(26)
      .shadow({
        radius: this.currentTabIndex === index ? 14 : 0,
        color: this.currentTabIndex === index ? $r('app.color.glass_shadow') : 'rgba(255,255,255,0)',
        offsetX: 0,
        offsetY: 4
      })
    }
    .width('100%')
    .height(64)
    .justifyContent(FlexAlign.Center)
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
          .barHeight(64)
          .barBackgroundColor('rgba(255,255,255,0.32)')
          .barBackgroundBlurStyle(BlurStyle.Thin)
          .backgroundColor('rgba(255,255,255,0)')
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