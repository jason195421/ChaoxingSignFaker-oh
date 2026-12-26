import { common } from '@kit.AbilityKit';
import { AppState, resolveActivityStatus } from '../common/AppState';
import { I18n } from '../common/I18n';
import { ActivityCard, CourseCard, EmptyStateView, ErrorBanner, ListSearchField } from '../components/CommonComponents';
import { ActivityViewStatus, AppSettings, Course, SignAccountProfile, SignActivity, SignPageParam } from '../model/Entities';
import { QRCodeParsed, SignType, resolveSignType } from '../model/SignModels';
import { CallOutcome, Result, runCatching } from '../common/Result';
import { isScanCancelError, scanQrValue } from '../common/ScanHelper';
import { QRCodeSigner } from '../network/ChaoxingSigners';
import { ChatGroup, EasemobSession, fetchEasemobSession, fetchGroupSignActivities, fetchJoinedChatGroups, IMSignActivityInfo, toSignActivity } from '../network/EasemobService';
import { HttpClient } from '../network/HttpClient';
import { glassPrimaryButton, glassSoftButton } from '../common/GlassTheme';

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
  @State isReminderEnabled: boolean = true;
  @State isImReminderEnabled: boolean = true;
  @State currentProfileKey: string = 'self';
  @State reminderActivities: SignActivity[] = [];
  @State lessonActivities: SignActivity[] = [];
  @State imReminderActivities: SignActivity[] = [];
  @State habitRecommendedActivities: SignActivity[] = [];
  private requestSequence: number = 0;
  private refreshTimer: number = -1;
  private isPageVisible: boolean = true;
  private scheduledRefreshInterval: number = 0;
  private imRefreshTimer: number = -1;
  private scheduledImReminderEnabled: boolean = false;
  private isRefreshingImReminders: boolean = false;
  private cachedImSession: EasemobSession | null = null;
  private cachedImSessionAt: number = 0;
  private cachedImGroups: ChatGroup[] = [];
  private cachedImGroupsAt: number = 0;
  private cachedImAccountPhone: string = '';

  aboutToAppear(): void {
    this.isPageVisible = true;
    this.currentProfileKey = AppState.getInstance().getCourseProfileKey();
    this.syncSettings();
    this.refresh(false);
  }

  aboutToDisappear(): void {
    this.isPageVisible = false;
    this.requestSequence++;
    this.isLoading = false;
    this.clearRefreshTimer();
    this.clearImRefreshTimer();
  }

  build() {
    Column() {
      Refresh({ refreshing: this.isLoading }) {
        List({ space: 8 }) {
          if (this.currentProfileKey !== 'self') {
            ListItem() {
              this.CloneSessionBanner()
            }
            .padding({ left: 16, right: 16, top: 2, bottom: 2 })
          }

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

          if (this.isReminderEnabled && this.reminderActivities.length > 0) {
            ListItem() {
              Column({ space: 8 }) {
                Text(I18n.t('course_reminders_title'))
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                  .width('100%')
                ForEach(this.reminderActivities, (activity: SignActivity) => {
                  ActivityCard({
                    activity: activity,
                    isShowCourse: true,
                    onOpen: (selected: SignActivity): void => {
                      this.openActivity(selected);
                    }
                  })
                }, (activity: SignActivity): string => `${activity.classId}_${activity.id}`)
              }
              .width('100%')
              .padding(12)
              .backgroundColor($r('app.color.card_background'))
              .borderRadius(18)
            }
            .padding({ left: 16, right: 16, top: 2, bottom: 4 })
          }

          if (this.isImReminderEnabled && this.imReminderActivities.length > 0) {
            ListItem() {
              Column({ space: 8 }) {
                Text(I18n.t('course_im_reminders_title'))
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                  .width('100%')
                ForEach(this.imReminderActivities, (activity: SignActivity) => {
                  ActivityCard({
                    activity: activity,
                    isShowCourse: true,
                    onOpen: (selected: SignActivity): void => {
                      this.openActivity(selected);
                    }
                  })
                }, (activity: SignActivity): string => `${activity.classId}_${activity.id}`)
              }
              .width('100%')
              .padding(12)
              .backgroundColor($r('app.color.card_background'))
              .borderRadius(18)
            }
            .padding({ left: 16, right: 16, top: 2, bottom: 4 })
          }

          if (this.isReminderEnabled && this.lessonActivities.length > 0) {
            ListItem() {
              Column({ space: 8 }) {
                Text(I18n.t('course_schedule_reminders_title'))
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                  .width('100%')
                ForEach(this.lessonActivities, (activity: SignActivity) => {
                  ActivityCard({
                    activity: activity,
                    isShowCourse: true,
                    onOpen: (selected: SignActivity): void => {
                      this.openActivity(selected);
                    }
                  })
                }, (activity: SignActivity): string => `${activity.classId}_${activity.id}`)
              }
              .width('100%')
              .padding(12)
              .backgroundColor($r('app.color.card_background'))
              .borderRadius(18)
            }
            .padding({ left: 16, right: 16, top: 2, bottom: 4 })
          }

          if (this.isReminderEnabled && this.habitRecommendedActivities.length > 0) {
            ListItem() {
              Column({ space: 8 }) {
                Text(I18n.t('course_habit_recommendations_title'))
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                  .width('100%')
                ForEach(this.habitRecommendedActivities, (activity: SignActivity) => {
                  ActivityCard({
                    activity: activity,
                    isShowCourse: true,
                    onOpen: (selected: SignActivity): void => {
                      this.openActivity(selected);
                    }
                  })
                }, (activity: SignActivity): string => `${activity.classId}_${activity.id}`)
              }
              .width('100%')
              .padding(12)
              .backgroundColor($r('app.color.card_background'))
              .borderRadius(18)
            }
            .padding({ left: 16, right: 16, top: 2, bottom: 4 })
          }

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
                  course: this.courseForGroup(group),
                  mergedCount: group.length,
                  onTogglePreferred: (): void => {
                    this.togglePreferred(group);
                  },
                  onOpen: (): void => {
                    this.onOpenCourse(group);
                  }
                })
              }
            }, (group: Course[]): string => group[0].courseId + '_' + group[0].courseName + '_' + group.length + '_' +
              group.some((course: Course): boolean => course.isPreferred))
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
      this.isPageVisible = isVisible && currentRatio > 0.0;
      if (this.isPageVisible) {
        this.syncSettings();
      } else {
        this.clearRefreshTimer();
        this.clearImRefreshTimer();
      }
    })
  }

  @Builder
  private CloneSessionBanner() {
    Row({ space: 10 }) {
      Image($r('app.media.ic_square_stack'))
        .width(22)
        .height(22)
        .fillColor($r('app.color.primary'))
      Column({ space: 2 }) {
        Text(I18n.t('account_clone_mode_title'))
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
        Text(this.currentCloneDisplayName())
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        if (this.currentCloneSchoolName().length > 0) {
          Text(this.currentCloneSchoolName())
            .fontSize(11)
            .fontColor($r('app.color.text_secondary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      Button(I18n.t('account_clone_exit'))
        .height(34)
        .fontSize(12)
        .attributeModifier(glassSoftButton)
        .onClick(() => {
          AppState.getInstance().endCloneSession();
          this.syncSettings();
        })
    }
    .width('100%')
    .padding(12)
    .backgroundColor($r('app.color.card_background'))
    .border({ width: 1, color: $r('app.color.glass_border') })
    .borderRadius(16)
  }

  private currentCloneDisplayName(): string {
    const profile: SignAccountProfile | null = AppState.getInstance().getProfileByKey(this.currentProfileKey);
    return profile !== null ? profile.displayName : I18n.t('common_unknown_school');
  }

  private currentCloneSchoolName(): string {
    const profile: SignAccountProfile | null = AppState.getInstance().getProfileByKey(this.currentProfileKey);
    return profile !== null ? profile.account.schoolName : '';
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

  private async refresh(isForceRefresh: boolean = true): Promise<void> {
    if (this.isLoading) {
      return;
    }
    const requestSequence: number = ++this.requestSequence;
    const state: AppState = AppState.getInstance();
    const settings: AppSettings = state.getSettings();
    this.isPreferredOnly = settings.isPreferredOnly;
    this.isReminderEnabled = settings.isReminderEnabled;
    this.isImReminderEnabled = settings.isImReminderEnabled;
    this.isLoading = true;
    this.errorMessage = '';
    const result = await state.loadCourses(isForceRefresh, this.currentProfileKey);
    if (requestSequence !== this.requestSequence) {
      return;
    }
    if (!result.isSuccess || result.data === null) {
      this.isLoading = false;
      this.errorMessage = result.error;
      this.reminderActivities = [];
      this.lessonActivities = [];
      this.imReminderActivities = [];
      this.habitRecommendedActivities = [];
      return;
    }
    this.courses = result.data;
    if (this.isImReminderEnabled) {
      this.refreshImReminders();
    } else {
      this.imReminderActivities = [];
    }
    if (settings.isReminderEnabled && result.data.length > 0) {
      const activityResult = await state.loadActivities(result.data, this.currentProfileKey);
      if (requestSequence !== this.requestSequence) {
        return;
      }
      this.reminderActivities = activityResult.isSuccess && activityResult.data !== null ?
          activityResult.data.filter((activity: SignActivity): boolean =>
          resolveActivityStatus(activity) === ActivityViewStatus.READY) : [];
    } else {
      this.reminderActivities = [];
    }
    if (settings.isReminderEnabled && result.data.length > 0) {
      const scheduleResult = await state.loadClassSchedule(false, this.currentProfileKey);
      if (requestSequence !== this.requestSequence) {
        return;
      }
      if (scheduleResult.isSuccess && scheduleResult.data !== null) {
        const currentLessonCourses: Course[] = state.coursesForCurrentLessons(scheduleResult.data, result.data);
        const currentLessonClassIds: Set<number> = new Set<number>(
          currentLessonCourses.map((course: Course): number => course.classId));
        this.lessonActivities = this.reminderActivities.filter((activity: SignActivity): boolean =>
          currentLessonClassIds.has(activity.classId));
      } else {
        this.lessonActivities = [];
      }
      const recommendedClassIds: Set<number> = state.getRecommendedActivityClassIds(Date.now(), this.currentProfileKey);
      this.habitRecommendedActivities = this.reminderActivities.filter((activity: SignActivity): boolean =>
        recommendedClassIds.has(activity.classId));
    } else {
      this.lessonActivities = [];
      this.habitRecommendedActivities = [];
    }
    this.isLoading = false;
  }

  private syncSettings(): void {
    const state: AppState = AppState.getInstance();
    const activeProfileKey: string = state.getCourseProfileKey();
    if (activeProfileKey !== this.currentProfileKey) {
      this.currentProfileKey = activeProfileKey;
      this.requestSequence++;
      this.isLoading = false;
      this.courses = [];
      this.reminderActivities = [];
      this.lessonActivities = [];
      this.imReminderActivities = [];
      this.habitRecommendedActivities = [];
      this.cachedImSession = null;
      this.cachedImGroups = [];
      if (this.isPageVisible) {
        this.refresh(false);
      }
    }
    const settings: AppSettings = state.getSettings();
    this.isPreferredOnly = settings.isPreferredOnly;
    this.isReminderEnabled = settings.isReminderEnabled;
    this.isImReminderEnabled = settings.isImReminderEnabled;
    if (this.scheduledRefreshInterval !== settings.refreshIntervalMinutes) {
      this.clearRefreshTimer();
      this.scheduledRefreshInterval = settings.refreshIntervalMinutes;
      if (this.isPageVisible) {
        this.refreshTimer = setInterval((): void => {
          this.refresh(true);
        }, settings.refreshIntervalMinutes * 60 * 1000);
      }
    }
    if (this.scheduledImReminderEnabled !== settings.isImReminderEnabled) {
      this.clearImRefreshTimer();
      this.scheduledImReminderEnabled = settings.isImReminderEnabled;
      if (settings.isImReminderEnabled && this.isPageVisible) {
        this.imRefreshTimer = setInterval((): void => {
          this.refreshImReminders();
        }, 2 * 60 * 1000);
      }
    }
  }

  private openActivity(activity: SignActivity): void {
    AppState.getInstance().recordActivityOpen(activity, Date.now(), this.currentProfileKey);
    this.onOpenActivity({ activity: activity, defaultProfileKey: this.currentProfileKey });
  }

  private clearRefreshTimer(): void {
    if (this.refreshTimer >= 0) {
      clearInterval(this.refreshTimer);
      this.refreshTimer = -1;
    }
    this.scheduledRefreshInterval = 0;
  }

  private clearImRefreshTimer(): void {
    if (this.imRefreshTimer >= 0) {
      clearInterval(this.imRefreshTimer);
      this.imRefreshTimer = -1;
    }
    this.scheduledImReminderEnabled = false;
  }

  private async refreshImReminders(): Promise<void> {
    if (!this.isImReminderEnabled || !this.isPageVisible || this.isRefreshingImReminders || this.courses.length === 0) {
      return;
    }
    const state: AppState = AppState.getInstance();
    const profile = state.getProfileByKey(this.currentProfileKey);
    if (profile === null || profile.account.imEncryptedPassword.length === 0) {
      this.cachedImSession = null;
      this.cachedImGroups = [];
      this.imReminderActivities = [];
      return;
    }
    this.isRefreshingImReminders = true;
    if (this.cachedImAccountPhone !== profile.phoneNumber) {
      this.cachedImAccountPhone = profile.phoneNumber;
      this.cachedImSession = null;
      this.cachedImGroups = [];
      this.cachedImSessionAt = 0;
      this.cachedImGroupsAt = 0;
    }
    const client: HttpClient = state.createClientForProfile(profile);
    const cacheNow: number = Date.now();
    if (this.cachedImSession === null || cacheNow - this.cachedImSessionAt > 15 * 60 * 1000) {
      const sessionResult = await fetchEasemobSession(client, profile.account);
      if (!sessionResult.isSuccess || sessionResult.data === null) {
        this.cachedImSession = null;
        this.cachedImGroups = [];
        this.isRefreshingImReminders = false;
        return;
      }
      this.cachedImSession = sessionResult.data;
      this.cachedImSessionAt = cacheNow;
    }
    const session: EasemobSession = this.cachedImSession as EasemobSession;
    if (this.cachedImGroups.length === 0 || cacheNow - this.cachedImGroupsAt > 15 * 60 * 1000) {
      const groupResult = await fetchJoinedChatGroups(client, session);
      if (!groupResult.isSuccess || groupResult.data === null) {
        this.isRefreshingImReminders = false;
        return;
      }
      this.cachedImGroups = groupResult.data;
      this.cachedImGroupsAt = cacheNow;
    }
    const classIds: Set<string> = new Set<string>(this.courses.map((course: Course): string => String(course.classId)));
    const courseIds: Set<string> = new Set<string>(this.courses.map((course: Course): string => String(course.courseId)));
    const groups: ChatGroup[] = this.cachedImGroups.filter((group: ChatGroup): boolean =>
      (group.classId.length > 0 && classIds.has(group.classId)) ||
      (group.courseId.length > 0 && courseIds.has(group.courseId)) ||
      (group.courseName.length > 0 && this.courses.some((course: Course): boolean =>
      course.courseName.toLowerCase() === group.courseName.toLowerCase())));
    const results: IMSignActivityInfo[][] = groups.map((): IMSignActivityInfo[] => []);
    let nextIndex: number = 0;
    const loadNext = async (): Promise<void> => {
      while (nextIndex < groups.length) {
        const index: number = nextIndex;
        nextIndex++;
        const result = await fetchGroupSignActivities(client, session, groups[index].id);
        if (result.isSuccess && result.data !== null) {
          results[index] = result.data;
        }
      }
    };
    const workers: Promise<void>[] = [];
    const workerCount: number = Math.min(3, groups.length);
    for (let index = 0; index < workerCount; index++) {
      workers.push(loadNext());
    }
    await Promise.all(workers);
    const now: number = Date.now();
    const unique: Map<string, SignActivity> = new Map<string, SignActivity>();
    for (const groupMessages of results) {
      for (const info of groupMessages) {
        const messageTime: number = info.messageTimestamp > 0 && info.messageTimestamp < 1000000000000 ?
          info.messageTimestamp * 1000 : info.messageTimestamp;
        if (messageTime > 0 && now - messageTime > 30 * 60 * 1000) {
          continue;
        }
        if (info.isUnsupportedLegacySign) {
          continue;
        }
        const activity: SignActivity = toSignActivity(info);
        if (activity.otherId.length === 0 || resolveActivityStatus(activity) !== ActivityViewStatus.READY) {
          continue;
        }
        unique.set(`${activity.classId}_${activity.id}`, activity);
      }
    }
    const reminders: SignActivity[] = [];
    unique.forEach((activity: SignActivity): void => {
      reminders.push(activity);
    });
    reminders.sort((left: SignActivity, right: SignActivity): number => right.startTime - left.startTime);
    this.imReminderActivities = reminders;
    this.isRefreshingImReminders = false;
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
    const coursesResult = await AppState.getInstance().loadCourses(false, this.currentProfileKey);
    if (!coursesResult.isSuccess || coursesResult.data === null) {
      this.isScanning = false;
      this.errorMessage = coursesResult.error;
      return;
    }
    const activitiesResult = await AppState.getInstance().loadActivities(coursesResult.data, this.currentProfileKey);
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
      defaultProfileKey: this.currentProfileKey,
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
      const key: string = course.courseId + '_' + course.courseName;
      const group: Course[] | undefined = groups.get(key);
      if (group === undefined) {
        groups.set(key, [course]);
      } else {
        group.push(course);
      }
    }
    const visibleGroups: Course[][] = [];
    for (const group of groups.values()) {
      const isPreferred: boolean = group.some((course: Course): boolean => course.isPreferred);
      if (this.isPreferredOnly && !isPreferred) {
        continue;
      }
      const isSearchMatch: boolean = query.length === 0 || group.some((course: Course): boolean =>
        course.courseName.toLowerCase().includes(query) ||
        course.teacherName.toLowerCase().includes(query) ||
        course.schools.toLowerCase().includes(query));
      if (isSearchMatch) {
        visibleGroups.push(group);
      }
    }
    visibleGroups.sort((left: Course[], right: Course[]): number => {
      const leftPreferred: boolean = left.some((course: Course): boolean => course.isPreferred);
      const rightPreferred: boolean = right.some((course: Course): boolean => course.isPreferred);
      if (leftPreferred === rightPreferred) {
        return 0;
      }
      return leftPreferred ? -1 : 1;
    });
    return visibleGroups;
  }

  private courseForGroup(group: Course[]): Course {
    const course: Course = group[0];
    return {
      courseId: course.courseId,
      classId: course.classId,
      courseName: course.courseName,
      teacherName: course.teacherName,
      className: course.className,
      imageUrl: course.imageUrl,
      schools: course.schools,
      isPreferred: group.some((item: Course): boolean => item.isPreferred)
    };
  }

  private togglePreferred(group: Course[]): void {
    const isPreferred: boolean = group.some((course: Course): boolean => course.isPreferred);
    const classIds: number[] = group.map((course: Course): number => course.classId);
    AppState.getInstance().togglePreferred(classIds, this.currentProfileKey);
    this.courses = this.courses.map((course: Course): Course => {
      if (classIds.includes(course.classId)) {
        return {
          courseId: course.courseId,
          classId: course.classId,
          courseName: course.courseName,
          teacherName: course.teacherName,
          className: course.className,
          imageUrl: course.imageUrl,
          schools: course.schools,
          isPreferred: !isPreferred
        };
      }
      return course;
    });
  }
}
