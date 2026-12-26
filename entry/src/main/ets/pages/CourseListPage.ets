import { common } from '@kit.AbilityKit';
import { AppState } from '../common/AppState';
import { I18n } from '../common/I18n';
import { CourseCard, EmptyStateView, ErrorBanner, ListSearchField } from '../components/CommonComponents';
import { AppSettings, Course, SignActivity, SignPageParam } from '../model/Entities';
import { QRCodeParsed, SignType, resolveSignType } from '../model/SignModels';
import { CallOutcome, Result, runCatching } from '../common/Result';
import { isScanCancelError, scanQrValue } from '../common/ScanHelper';
import { QRCodeSigner } from '../network/ChaoxingSigners';
import { glassPrimaryButton } from '../common/GlassTheme';

@Component
export struct CourseListPage {
  onOpenCourse: (courses: Course[]) => void = () => {};
  onOpenGroups: () => void = () => {};
  onOpenActivity: (param: SignPageParam) => void = () => {};
  @State courses: Course[] = [];
  @State isLoading: boolean = false;
  @State isScanning: boolean = false;
  @State errorMessage: string = '';
  @State searchQuery: string = '';
  @State isPreferredOnly: boolean = false;
  private requestSequence: number = 0;

  aboutToAppear(): void {
    this.refresh(false);
  }

  build() {
    Column() {
      Refresh({ refreshing: this.isLoading }) {
        List({ space: 8 }) {
          ListItem() {
            Row({ space: 8 }) {
              this.QuickAction(
                $r('app.media.ic_users_round'),
                $r('app.string.course_open_groups'),
                (): void => {
                  this.onOpenGroups();
                },
                true
              )
              this.QuickAction(
                $r('app.media.ic_scan_qr_code'),
                $r('app.string.course_open_scanner'),
                (): void => {
                  this.scanQRCode();
                },
                !this.isScanning
              )
            }
            .width('100%')
          }
          .padding({ left: 16, right: 16, top: 4, bottom: 4 })

          ListItemGroup({
            header: (): void => {
              this.SearchHeader()
            },
            space: 8
          }) {
            if (this.errorMessage.length > 0) {
              ListItem() {
                ErrorBanner({ message: this.errorMessage })
                  .width('100%')
              }
            }

            if (this.visibleCourseGroups().length === 0 && this.isLoading) {
              ListItem() {
                Column() {
                  LoadingProgress()
                    .width(40)
                    .height(40)
                    .color($r('app.color.primary'))
                }
                .width('100%')
                .padding({ top: 48, bottom: 48 })
                .alignItems(HorizontalAlign.Center)
              }
            } else if (this.visibleCourseGroups().length === 0 && this.errorMessage.length === 0) {
              ListItem() {
                Column() {
                  EmptyStateView({
                    message: this.searchQuery.trim().length > 0 ?
                      I18n.t('course_no_matches', this.searchQuery.trim()) :
                      this.courses.length > 0 && this.isPreferredOnly ?
                      I18n.t('hint_empty_preferred_courses') : I18n.t('hint_empty_courses')
                  })
                  if (this.courses.length > 0 && this.isPreferredOnly && this.searchQuery.trim().length === 0) {
                    Button(I18n.t('action_show_all_courses'))
                      .height(42)
                      .fontSize(14)
                      .attributeModifier(glassPrimaryButton)
                      .onClick(() => {
                        this.showAllCourses();
                      })
                  }
                }
                .width('100%')
                .padding({ top: 32, bottom: 32 })
                .justifyContent(FlexAlign.Center)
              }
            }

            ForEach(this.visibleCourseGroups(), (group: Course[]) => {
              ListItem() {
                CourseCard({
                  course: group[0],
                  mergedCount: group.length,
                  onTogglePreferred: (): void => {
                    this.togglePreferred(group[0].courseId);
                  },
                  onOpen: (): void => {
                    this.onOpenCourse(group);
                  }
                })
              }
            }, (group: Course[]): string => group[0].courseId + '_' + group[0].courseName)
          }
        }
        .sticky(StickyStyle.Header)
        .width('100%')
        .height('100%')
        .padding({ top: 8, bottom: 16 })
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      }
      .width('100%')
      .layoutWeight(1)
      .onRefreshing(() => {
        this.refresh();
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_background'))
    .onVisibleAreaChange([0.0, 1.0], (isVisible: boolean, currentRatio: number) => {
      if (isVisible && currentRatio > 0.0) {
        this.isPreferredOnly = AppState.getInstance().getSettings().isPreferredOnly;
      }
    })
  }

  @Builder
  private QuickAction(icon: Resource, label: Resource, action: () => void, isEnabled: boolean) {
    Button({ type: ButtonType.Normal }) {
      Column({ space: 2 }) {
        if (isEnabled) {
          Image(icon)
            .width(24)
            .height(24)
            .fillColor($r('app.color.primary'))
        } else {
          LoadingProgress()
            .width(24)
            .height(24)
            .color($r('app.color.primary'))
        }
        Text(label)
          .fontSize(13)
          .lineHeight(16)
          .fontColor($r('app.color.primary'))
          .textAlign(TextAlign.Center)
          .maxLines(2)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
    }
    .layoutWeight(1)
    .height(60)
    .padding({ left: 6, right: 6, top: 4, bottom: 4 })
    .backgroundColor(Color.Transparent)
    .border({ width: 1, color: $r('app.color.outline') })
    .borderRadius(18)
    .enabled(isEnabled)
    .onClick(action)
  }

  @Builder
  private SearchHeader() {
    ListSearchField({
      query: $searchQuery,
      placeholder: $r('app.string.course_search_placeholder')
    })
      .width('100%')
      .padding({ left: 16, right: 16, top: 4, bottom: 4 })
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

  private async scanQRCode(): Promise<void> {
    if (this.isScanning) {
      return;
    }
    this.isScanning = true;
    this.errorMessage = '';
    const context: common.Context = this.getUIContext().getHostContext() as common.Context;
    const scanOutcome: CallOutcome<string> = await scanQrValue(context);
    if (!scanOutcome.isSuccess || scanOutcome.data === null) {
      this.isScanning = false;
      if (!isScanCancelError(scanOutcome.rawError)) {
        this.errorMessage = I18n.t('course_qr_not_found');
      }
      return;
    }
    const parseResult: Result<QRCodeParsed> =
      runCatching<QRCodeParsed>(() => QRCodeSigner.parseQRCode(scanOutcome.data as string));
    if (!parseResult.isSuccess || parseResult.data === null || parseResult.data.aid === null) {
      this.isScanning = false;
      this.errorMessage = I18n.t('course_qr_not_found');
      return;
    }
    const coursesResult = await AppState.getInstance().loadCourses();
    if (!coursesResult.isSuccess || coursesResult.data === null) {
      this.isScanning = false;
      this.errorMessage = coursesResult.error;
      return;
    }
    const activitiesResult = await AppState.getInstance().loadActivities(coursesResult.data);
    if (!activitiesResult.isSuccess || activitiesResult.data === null) {
      this.isScanning = false;
      this.errorMessage = activitiesResult.error;
      return;
    }
    const activity: SignActivity | undefined = activitiesResult.data.find((item: SignActivity): boolean =>
      item.id === parseResult.data?.aid && resolveSignType(item.otherId) === SignType.QRCODE);
    if (activity === undefined) {
      this.isScanning = false;
      this.errorMessage = I18n.t('course_qr_not_found');
      return;
    }
    const param: SignPageParam = {
      activity: activity,
      defaultProfileKey: 'self',
      scannedValue: scanOutcome.data
    };
    this.isScanning = false;
    this.onOpenActivity(param);
  }

  private showAllCourses(): void {
    const state: AppState = AppState.getInstance();
    const settings: AppSettings = state.getSettings();
    settings.isPreferredOnly = false;
    state.saveSettings(settings);
    this.isPreferredOnly = false;
  }

  private visibleCourseGroups(): Course[][] {
    const query: string = this.searchQuery.trim().toLowerCase();
    const groups: Map<string, Course[]> = new Map<string, Course[]>();
    for (const course of this.courses) {
      if (this.isPreferredOnly && !course.isPreferred) {
        continue;
      }
      if (query.length > 0 && !course.courseName.toLowerCase().includes(query) &&
        !course.teacherName.toLowerCase().includes(query) && !course.schools.toLowerCase().includes(query)) {
        continue;
      }
      const key: string = course.courseId + '_' + course.courseName;
      const group: Course[] | undefined = groups.get(key);
      if (group === undefined) {
        groups.set(key, [course]);
      } else {
        group.push(course);
      }
    }
    return Array.from(groups.values());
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
