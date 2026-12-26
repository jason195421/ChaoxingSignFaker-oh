import { AppState } from '../common/AppState';
import { I18n } from '../common/I18n';
import { PreferencesStore } from '../common/PreferencesStore';
import { EmptyStateView, ErrorBanner, ListSearchField, signTypeIcon, StarButton } from '../components/CommonComponents';
import { Account, SignAccountProfile, SignActivity, SignPageParam } from '../model/Entities';
import { resolveSignType, SignType } from '../model/SignModels';
import { ChatGroup, EasemobSession, fetchEasemobSession, fetchGroupSignActivities, fetchJoinedChatGroups, IMSignActivityInfo } from '../network/EasemobService';
import { HttpClient } from '../network/HttpClient';
import { fetchSignOutTargetActivity } from '../network/SignOutHelper';

@Component
export struct GroupSignPage {
  @State profiles: SignAccountProfile[] = [];
  @State selectedKey: string = '';
  @State groups: ChatGroup[] = [];
  @State selectedGroupId: string = '';
  @State activities: IMSignActivityInfo[] = [];
  @State isLoadingGroups: boolean = false;
  @State isLoadingActivities: boolean = false;
  @State isOpeningActivity: boolean = false;
  @State errorMessage: string = '';
  @State searchQuery: string = '';
  @State preferredGroupIds: string[] = [];
  private preferenceKey: string = '';
  private pathStack: NavPathStack | null = null;
  private currentClient: HttpClient | null = null;
  private session: EasemobSession | null = null;
  private groupsRequestSequence: number = 0;
  private activitiesRequestSequence: number = 0;
  private openRequestSequence: number = 0;

  build() {
    NavDestination() {
      Column() {
        this.header()
        ErrorBanner({ message: this.errorMessage })
        if (this.selectedGroupId.length > 0) {
          this.groupDetails()
        } else {
          if (this.profiles.length > 1) {
            this.profileSelector()
          }
          if (this.isLoadingGroups) {
            this.loading(true)
          } else if (this.groups.length > 0) {
            ListSearchField({ query: $searchQuery, placeholder: $r('app.string.group_search_placeholder') })
            this.groupList()
          } else if (this.errorMessage.length === 0) {
            EmptyStateView({
              message: this.profiles.length === 0 ? $r('app.string.group_no_accounts') : $r('app.string.group_no_courses')
            })
              .layoutWeight(1)
          }
        }
      }
      .width('100%')
      .height('100%')
      .padding({ left: 16, right: 16, top: 8 })
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.page_background'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.selectedKey = AppState.getInstance().getCourseProfileKey();
      this.loadProfiles();
      if (this.selectedKey.length > 0) {
        this.loadGroups();
      }
    })
    .onBackPressed((): boolean => this.backToList())
  }

  @Builder
  header() {
    Row() {
      Row() {
        Image($r('app.media.ic_arrow_left'))
          .width(24)
          .height(24)
          .fillColor($r('app.color.text_primary'))
          .margin({ right: 5 })
          .accessibilityText($r('app.string.action_back'))
        if (this.selectedGroupId.length === 0) {
          Image($r('app.media.ic_users_round'))
            .width(24)
            .height(24)
            .fillColor($r('app.color.primary'))
            .margin({ right: 8 })
        }
        Text(this.selectedGroupId.length > 0 ? this.groupTitle() : $r('app.string.group_browse_title'))
          .fontSize(16)
          .fontWeight(this.selectedGroupId.length > 0 ? FontWeight.Normal : FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .layoutWeight(1)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .constraintSize({ minHeight: 44 })
      .layoutWeight(1)
      .onClick(() => {
        if (!this.backToList() && this.pathStack !== null) {
          this.pathStack.pop();
        }
      })

      if (this.selectedKey.length > 0) {
        Button({ type: ButtonType.Circle }) {
          Image($r('app.media.ic_refresh_rounded'))
            .width(24)
            .height(24)
            .fillColor($r('app.color.primary'))
        }
        .width(44)
        .height(44)
        .backgroundColor(Color.Transparent)
        .accessibilityText(this.selectedGroupId.length > 0 ? $r('app.string.group_refresh_activities') :
          $r('app.string.group_refresh_list'))
        .enabled(!this.isLoadingGroups && !this.isLoadingActivities && !this.isOpeningActivity)
        .onClick(() => {
          if (this.selectedGroupId.length > 0) {
            this.reloadSelectedGroup();
          } else {
            this.loadGroups();
          }
        })
      }
    }
    .width('100%')
    .margin({ bottom: 4 })
  }

  @Builder
  profileSelector() {
    Scroll() {
      Row({ space: 8 }) {
        ForEach(this.profiles, (profile: SignAccountProfile) => {
          Button((profile.isSelf ? I18n.t('account_self_prefix') : '') + profile.displayName)
            .height(36)
            .fontSize(13)
            .padding({ left: 14, right: 14 })
            .backgroundColor(this.selectedKey === profile.key ? $r('app.color.primary') : $r('app.color.glass_chip'))
            .fontColor(this.selectedKey === profile.key ? $r('app.color.on_primary') : $r('app.color.text_primary'))
            .borderRadius(18)
            .onClick(() => {
              this.switchProfile(profile.key);
            })
        }, (profile: SignAccountProfile): string => profile.key)
      }
    }
    .accessibilityText($r('app.string.group_select_account'))
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
    .width('100%')
    .margin({ bottom: 8 })
  }

  @Builder
  loading(isGroupList: boolean) {
    Column({ space: 8 }) {
      LoadingProgress()
        .width(40)
        .height(40)
        .color($r('app.color.primary'))
      if (isGroupList) {
        Text($r('app.string.group_loading_hint'))
          .fontSize(12)
          .lineHeight(16)
          .fontColor($r('app.color.text_secondary'))
          .textAlign(TextAlign.Center)
      }
    }
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  groupList() {
    if (this.searchQuery.trim().length > 0 && this.visibleGroups().length === 0) {
      EmptyStateView({ message: I18n.t('group_no_matches', this.searchQuery.trim()) })
    } else {
      List({ space: 8 }) {
        ForEach(this.visibleGroups(), (group: ChatGroup) => {
          ListItem() {
            Row() {
              Row({ space: 16 }) {
                Stack() {
                  Image($r('app.media.ic_users_round'))
                    .width(26)
                    .height(26)
                    .fillColor($r('app.color.primary'))
                  if (group.imageUrl.length > 0) {
                    Image(group.imageUrl.replace('http://', 'https://'))
                      .width(50)
                      .height(50)
                      .objectFit(ImageFit.Cover)
                  }
                }
                .width(50)
                .height(50)
                .borderRadius(3)
                .clip(true)
                .backgroundColor($r('app.color.primary_soft'))

                Text(group.chatName || group.courseName || group.id)
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.on_primary'))
                  .layoutWeight(1)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .layoutWeight(1)
              .padding({ left: 20, top: 10, bottom: 10 })
              .onClick(() => {
                this.selectGroup(group);
              })

              StarButton({
                isPreferred: this.preferredGroupIds.includes(group.id),
                onToggle: (): void => {
                  this.togglePreferred(group.id);
                }
              })
            }
            .width('100%')
            .backgroundColor($r('app.color.primary'))
            .borderRadius(18)
          }
        }, (group: ChatGroup): string => `${group.id}_${group.chatName}_${group.courseName}_${group.imageUrl}`)
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ top: 8, bottom: 16 })
    }
  }

  @Builder
  groupDetails() {
    if (this.isLoadingActivities) {
      this.loading(false)
    } else if (this.activities.length > 0) {
      List({ space: 16 }) {
        ForEach(this.activities, (info: IMSignActivityInfo) => {
          ListItem() {
            Row({ space: 4 }) {
              Image(signTypeIcon(resolveSignType(this.resolveOtherIdFromTypeName(info.activeTypeName))))
                .width(48)
                .height(48)
                .fillColor($r('app.color.text_primary'))
                .accessibilityText(info.activeTypeName)
              Column({ space: 2 }) {
                Text(info.title)
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                if (info.startTimeTitle.length > 0) {
                  Text(I18n.t('activity_start_time', info.startTimeTitle))
                    .fontSize(12)
                    .lineHeight(15)
                    .fontColor($r('app.color.text_secondary'))
                }
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
              if (info.isUnsupportedLegacySign) {
                Text($r('app.string.group_legacy_sign'))
                  .fontSize(11)
                  .fontColor($r('app.color.warning'))
                  .backgroundColor($r('app.color.card_orange'))
                  .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                  .borderRadius(10)
              }
            }
            .width('100%')
            .enabled(!this.isOpeningActivity)
            .opacity(this.isOpeningActivity ? 0.6 : 1)
            .onClick(() => {
              this.openActivity(info);
            })
          }
        }, (info: IMSignActivityInfo): string => String(info.activeId))

        ListItem() {
          Text($r('app.string.group_history_notice'))
            .fontSize(12)
            .lineHeight(18)
            .fontColor($r('app.color.text_secondary'))
            .width('100%')
        }
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ top: 12, bottom: 16 })
    } else if (this.errorMessage.length === 0) {
      EmptyStateView({ message: $r('app.string.group_no_activities'), icon: $r('app.media.ic_package_open') })
        .layoutWeight(1)
    }
  }

  private visibleGroups(): ChatGroup[] {
    const query: string = this.searchQuery.trim().toLowerCase();
    const preferred: Set<string> = new Set<string>(this.preferredGroupIds);
    const pinned: ChatGroup[] = [];
    const others: ChatGroup[] = [];
    for (const group of this.groups) {
      if (query.length > 0 && !group.chatName.toLowerCase().includes(query)) {
        continue;
      }
      if (preferred.has(group.id)) {
        pinned.push(group);
      } else {
        others.push(group);
      }
    }
    return pinned.concat(others);
  }

  private togglePreferred(groupId: string): void {
    const ids: string[] = this.preferredGroupIds.includes(groupId) ?
      this.preferredGroupIds.filter((id: string): boolean => id !== groupId) :
      this.preferredGroupIds.concat(groupId);
    PreferencesStore.writeString(this.preferenceKey, ids.join(','));
    this.preferredGroupIds = ids;
  }

  private groupTitle(): string {
    const group: ChatGroup | undefined = this.groups.find((item: ChatGroup): boolean => item.id === this.selectedGroupId);
    return group === undefined ? I18n.t('group_activities_title') : I18n.t('group_name', group.chatName || group.id);
  }

  private backToList(): boolean {
    if (this.selectedGroupId.length === 0) {
      return false;
    }
    this.activitiesRequestSequence++;
    this.openRequestSequence++;
    this.isLoadingActivities = false;
    this.isOpeningActivity = false;
    this.selectedGroupId = '';
    this.activities = [];
    this.errorMessage = '';
    return true;
  }

  private loadProfiles(): void {
    const profiles: SignAccountProfile[] = AppState.getInstance().getSignProfiles();
    this.profiles = profiles;
    if (profiles.length === 0) {
      this.selectedKey = '';
      return;
    }
    let isValid: boolean = false;
    for (let i = 0; i < profiles.length; i++) {
      if (profiles[i].key === this.selectedKey) {
        isValid = true;
        break;
      }
    }
    if (!isValid) {
      this.selectedKey = profiles[0].key;
    }
  }

  private switchProfile(key: string): void {
    if (this.selectedKey === key) {
      return;
    }
    this.selectedKey = key;
    this.groupsRequestSequence++;
    this.activitiesRequestSequence++;
    this.openRequestSequence++;
    this.isLoadingGroups = false;
    this.isLoadingActivities = false;
    this.isOpeningActivity = false;
    this.groups = [];
    this.activities = [];
    this.selectedGroupId = '';
    this.session = null;
    this.currentClient = null;
    this.errorMessage = '';
    this.searchQuery = '';
    this.loadGroups();
  }

  private findSelectedProfile(): SignAccountProfile | null {
    const state: AppState = AppState.getInstance();
    const profile: SignAccountProfile | null = state.getProfileByKey(this.selectedKey);
    if (profile === null && this.profiles.length > 0) {
      return state.getProfileByKey(this.profiles[0].key);
    }
    return profile;
  }

  private loadGroups(): void {
    if (this.isLoadingGroups) {
      return;
    }
    const profile: SignAccountProfile | null = this.findSelectedProfile();
    if (profile === null) {
      this.errorMessage = I18n.t('error_select_account');
      return;
    }
    this.errorMessage = '';
    this.preferenceKey = 'preferred_group_ids_' + profile.account.puid;
    const preferred: string = PreferencesStore.readString(this.preferenceKey, '');
    this.preferredGroupIds = preferred.length > 0 ? preferred.split(',') : [];
    const requestSeq: number = ++this.groupsRequestSequence;
    this.activitiesRequestSequence++;
    this.isLoadingActivities = false;
    this.isLoadingGroups = true;
    this.groups = [];
    this.activities = [];
    this.selectedGroupId = '';
    this.session = null;
    const client: HttpClient = AppState.getInstance().createClientForProfile(profile);
    const account: Account = profile.account;
    const profileKey: string = profile.key;
    this.currentClient = client;
    fetchEasemobSession(client, account).then((sessionOutcome) => {
      if (requestSeq !== this.groupsRequestSequence || this.selectedKey !== profileKey) {
        return;
      }
      if (!sessionOutcome.isSuccess || sessionOutcome.data === null) {
        this.isLoadingGroups = false;
        this.errorMessage = sessionOutcome.error;
        return;
      }
      this.session = sessionOutcome.data;
      const sessionData: EasemobSession = sessionOutcome.data;
      fetchJoinedChatGroups(client, sessionData).then((groupOutcome) => {
        if (requestSeq !== this.groupsRequestSequence || this.selectedKey !== profileKey) {
          return;
        }
        this.isLoadingGroups = false;
        if (!groupOutcome.isSuccess || groupOutcome.data === null) {
          this.errorMessage = groupOutcome.error;
          return;
        }
        this.groups = groupOutcome.data;
      });
    });
  }

  private selectGroup(group: ChatGroup): void {
    this.selectedGroupId = group.id;
    this.reloadSelectedGroup();
  }

  private reloadSelectedGroup(): void {
    if (this.session === null || this.currentClient === null || this.selectedGroupId.length === 0) {
      this.errorMessage = I18n.t('error_load_groups_first');
      return;
    }
    const requestSeq: number = ++this.activitiesRequestSequence;
    const targetGroupId: string = this.selectedGroupId;
    const targetProfileKey: string = this.selectedKey;
    const session: EasemobSession = this.session;
    const client: HttpClient = this.currentClient;
    this.errorMessage = '';
    this.isLoadingActivities = true;
    this.activities = [];
    fetchGroupSignActivities(client, session, targetGroupId).then((outcome) => {
      if (requestSeq !== this.activitiesRequestSequence || this.selectedGroupId !== targetGroupId ||
        this.selectedKey !== targetProfileKey) {
        return;
      }
      this.isLoadingActivities = false;
      if (!outcome.isSuccess || outcome.data === null) {
        this.activities = [];
        this.errorMessage = outcome.error;
        return;
      }
      this.activities = outcome.data;
    });
  }

  private resolveOtherIdFromTypeName(activeTypeName: string): string {
    const name: string = activeTypeName;
    if (name.length === 0) {
      return '';
    }
    const lower: string = name.toLowerCase();
    if (name.includes('二维码') || name.includes('扫码') || lower.includes('qr') || lower.includes('scan')) {
      return '2';
    }
    if (name.includes('位置') || lower.includes('location') || lower.includes('gps')) {
      return '4';
    }
    if (name.includes('拍照') || name.includes('照片') || lower.includes('photo') || lower.includes('picture')) {
      return '0';
    }
    if (name.includes('手势') || lower.includes('gesture')) {
      return '3';
    }
    if (name.includes('签到码') || name.includes('密码') || name.includes('编码') || lower.includes('password') ||
      lower.includes('sign code') || lower.includes('code')) {
      return '5';
    }
    return '';
  }

  private buildFallbackActivity(info: IMSignActivityInfo, otherId: string): SignActivity {
    const now: number = Date.now();
    const numericCourseId: number = Number(info.courseId);
    const numericClassId: number = Number(info.classId);
    const activity: SignActivity = {
      id: info.activeId,
      name: info.title,
      courseId: isNaN(numericCourseId) ? 0 : numericCourseId,
      classId: isNaN(numericClassId) ? 0 : numericClassId,
      courseName: info.courseName,
      startTime: now,
      endTime: now,
      status: 1,
      userStatus: 0,
      otherId: otherId,
      activeType: 0,
      type: 2,
      nameFour: '',
      ext: ''
    };
    return activity;
  }

  private openActivity(info: IMSignActivityInfo): void {
    if (this.pathStack === null || this.currentClient === null) {
      this.errorMessage = I18n.t('error_load_groups_first');
      return;
    }
    const baseActivity: SignActivity = this.buildFallbackActivity(info, '');
    const client: HttpClient = this.currentClient;
    const requestSeq: number = ++this.openRequestSequence;
    const profileKey: string = this.selectedKey;
    this.isOpeningActivity = true;
    this.errorMessage = '';
    fetchSignOutTargetActivity(client, baseActivity, info.activeId).then((outcome) => {
      if (requestSeq !== this.openRequestSequence || this.selectedKey !== profileKey) {
        return;
      }
      this.isOpeningActivity = false;
      let target: SignActivity | null = null;
      if (outcome.isSuccess && outcome.data !== null) {
        target = outcome.data;
        if (target.name.length === 0 || target.name === I18n.t('signout_activity_default_name')) {
          target.name = info.title;
        }
        if (target.courseId === 0) {
          const fallbackCourseId: number = Number(info.courseId);
          target.courseId = isNaN(fallbackCourseId) ? 0 : fallbackCourseId;
        }
        if (target.classId === 0) {
          const fallbackClassId: number = Number(info.classId);
          target.classId = isNaN(fallbackClassId) ? 0 : fallbackClassId;
        }
        if (target.courseName.length === 0) {
          target.courseName = info.courseName;
        }
        if (resolveSignType(target.otherId) === SignType.UNKNOWN) {
          const fallbackOtherId: string = this.resolveOtherIdFromTypeName(info.activeTypeName);
          if (fallbackOtherId.length > 0) {
            target.otherId = fallbackOtherId;
          }
        }
      } else {
        const otherId: string = this.resolveOtherIdFromTypeName(info.activeTypeName);
        if (otherId.length === 0) {
          this.errorMessage = I18n.t('error_unknown_sign_type');
          return;
        }
        target = this.buildFallbackActivity(info, otherId);
      }
      if (this.pathStack === null) {
        return;
      }
      const param: SignPageParam = {
        activity: target,
        defaultProfileKey: this.selectedKey
      };
      this.pathStack.pushPath({ name: 'SignPage', param: param });
    });
  }
}
