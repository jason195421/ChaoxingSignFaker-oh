import { common } from '@kit.AbilityKit';
import { AppState } from '../common/AppState';
import { I18n } from '../common/I18n';
import { Course, SignPageParam } from '../model/Entities';
import { ActivityListPage } from './ActivityListPage';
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
    if (name === 'CourseActivities' || name === 'ActivityOverview') {
      ActivityListPage()
    } else if (name === 'SignPage') {
      SignPage()
    } else if (name === 'FacePhotoManager') {
      FacePhotoManagerPage()
    } else if (name === 'GroupSign') {
      GroupSignPage()
    } else if (name === 'LocationPicker') {
      LocationPickerPage()
    }
  }

  @Builder
  tabItem(index: number, icon: Resource, label: Resource) {
    Column({ space: 2 }) {
      Image(icon)
        .width(26)
        .height(26)
        .fillColor($r('app.color.on_primary_soft'))
        .opacity(this.currentTabIndex === index ? 1 : 0.6)
        .animation({ duration: 300 })
      if (this.currentTabIndex === index) {
        Text(label)
          .fontSize(12)
          .fontColor($r('app.color.on_primary_soft'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
    }
    .width('100%')
    .height(56)
    .justifyContent(FlexAlign.Center)
    .accessibilityText(label)
  }

  build() {
    Navigation(this.pathStack) {
      if (this.isLoggedIn) {
        Tabs({ barPosition: BarPosition.End, index: this.currentTabIndex }) {
          TabContent() {
            CourseListPage({
              onOpenCourse: (courses: Course[]): void => {
                this.pathStack.pushPath({ name: 'CourseActivities', param: courses });
              },
              onOpenGroups: (): void => {
                this.pathStack.pushPath({ name: 'GroupSign' });
              },
              onOpenActivity: (param: SignPageParam): void => {
                this.pathStack.pushPath({ name: 'SignPage', param: param });
              }
            })
          }
          .tabBar(this.tabItem(0, $r('app.media.ic_clipboard_pen_line'), $r('app.string.tab_sign')))

          TabContent() {
            if (this.currentTabIndex === 1) {
              AccountManagerPage({
                onOpenFacePhotos: (key: string): void => {
                  this.pathStack.pushPath({ name: 'FacePhotoManager', param: key });
                }
              })
            }
          }
          .tabBar(this.tabItem(1, $r('app.media.ic_users_round'), $r('app.string.tab_accounts')))

          TabContent() {
            SettingsPage({
              onLogout: (): void => {
                this.currentTabIndex = 0;
                this.isLoggedIn = false;
              },
              onOpenActivities: (): void => {
                this.pathStack.pushPath({ name: 'ActivityOverview' });
              }
            })
          }
          .tabBar(this.tabItem(2, $r('app.media.ic_settings'), $r('app.string.page_settings')))
        }
        .width('100%')
        .height('100%')
        .barHeight(56)
        .barBackgroundColor($r('app.color.primary_soft'))
        .barBackgroundBlurStyle(BlurStyle.NONE)
        .backgroundColor($r('app.color.page_background'))
        .scrollable(false)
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
    .mode(NavigationMode.Stack)
    .backgroundColor($r('app.color.page_background'))
    .width('100%')
    .height('100%')
  }
}
