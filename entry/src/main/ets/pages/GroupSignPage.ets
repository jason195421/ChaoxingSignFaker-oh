import { AppState } from '../common/AppState';
import { I18n } from '../common/I18n';
import { ErrorBanner } from '../components/CommonComponents';
import {
  glassCardColumn,
  glassNeutralButton,
  glassPrimaryButton,
  glassSmallColumn,
  glassSmallRow,
  glassSoftButton
} from '../common/GlassTheme';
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
  @State noticeMessage: string = '';
  private pathStack: NavPathStack | null = null;
  private currentClient: HttpClient | null = null;
  private session: EasemobSession | null = null;
  private groupsRequestSequence: number = 0;
  private activitiesRequestSequence: number = 0;
  private openRequestSequence: number = 0;

  build() {
    NavDestination() {
      Scroll() {
        Column() {
          ErrorBanner({ message: this.errorMessage })

          if (this.noticeMessage.length > 0) {
            Text(this.noticeMessage)
              .width('100%')
              .fontSize(13)
              .fontColor($r('app.color.success'))
              .backgroundColor($r('app.color.card_green'))
              .border({ width: 1, color: $r('app.color.glass_border') })
              .padding(12)
              .borderRadius(16)
              .margin({ bottom: 12 })
          }

          Column() {
            Text(I18n.t('group_select_account'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
              .margin({ bottom: 10 })
              .alignSelf(ItemAlign.Start)

            if (this.profiles.length === 0) {
              Text(I18n.t('group_no_accounts'))
                .fontSize(13)
                .fontColor($r('app.color.text_secondary'))
                .alignSelf(ItemAlign.Start)
            } else {
              Scroll() {
                Row({ space: 8 }) {
                  ForEach(this.profiles, (profile: SignAccountProfile) => {
                    Button((profile.isSelf ? I18n.t('account_self_prefix') : '') + profile.displayName)
                      .height(36)
                      .fontSize(12)
                      .padding({ left: 14, right: 14 })
                      .backgroundColor(this.selectedKey === profile.key ? $r('app.color.primary') : $r('app.color.glass_chip'))
                      .fontColor(this.selectedKey === profile.key ? '#FFFFFF' : $r('app.color.text_primary'))
                      .border({
                        width: 1,
                        color: this.selectedKey === profile.key ? '#33FFFFFF' : $r('app.color.glass_border')
                      })
                      .borderRadius(18)
                      .onClick(() => {
                        this.switchProfile(profile.key);
                      })
                  }, (profile: SignAccountProfile): string => profile.key)
                }
              }
              .scrollable(ScrollDirection.Horizontal)
              .scrollBar(BarState.Off)
              .width('100%')
            }

            Row({ space: 10 }) {
              Button(this.isLoadingGroups ? I18n.t('group_loading') : I18n.t('group_load_list'))
                .layoutWeight(1)
                .height(44)
                .fontSize(14)
                .attributeModifier(glassPrimaryButton)
                .enabled(!this.isLoadingGroups && !this.isLoadingActivities && this.selectedKey.length > 0)
                .onClick(() => {
                  this.loadGroups();
                })
              Button(I18n.t('group_refresh_list'))
                .layoutWeight(1)
                .height(44)
                .fontSize(14)
                .attributeModifier(glassSoftButton)
                .enabled(!this.isLoadingGroups && !this.isLoadingActivities && this.selectedKey.length > 0)
                .onClick(() => {
                  this.loadGroups();
                })
            }
            .width('100%')
            .margin({ top: 14 })
          }
          .width('100%')
          .padding(16)
          .attributeModifier(glassCardColumn)
          .alignItems(HorizontalAlign.Start)

          if (this.groups.length > 0) {
            Text(I18n.t('group_list_title'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
              .margin({ top: 20, bottom: 8 })
              .alignSelf(ItemAlign.Start)
            Column({ space: 8 }) {
              ForEach(this.groups, (group: ChatGroup) => {
                Row() {
                  Column() {
                    Text(group.chatName)
                      .fontSize(15)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.text_primary'))
                      .alignSelf(ItemAlign.Start)
                    if (group.courseName.length > 0) {
                      Text(group.courseName)
                        .fontSize(12)
                        .fontColor($r('app.color.text_secondary'))
                        .margin({ top: 4 })
                        .alignSelf(ItemAlign.Start)
                    }
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)

                  if (this.selectedGroupId === group.id) {
                    Text(I18n.t('group_selected_tag'))
                      .fontSize(11)
                      .fontColor($r('app.color.primary'))
                      .backgroundColor($r('app.color.primary_soft'))
                      .border({ width: 1, color: $r('app.color.glass_border') })
                      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                      .borderRadius(10)
                  }
                }
                .width('100%')
                .padding(14)
                .attributeModifier(glassSmallRow)
                .border({
                  width: this.selectedGroupId === group.id ? 1.5 : 1,
                  color: this.selectedGroupId === group.id ? $r('app.color.primary') : $r('app.color.glass_border')
                })
                .onClick(() => {
                  this.selectGroup(group);
                })
              }, (group: ChatGroup): string => group.id)
            }
            .width('100%')
          } else if (!this.isLoadingGroups && this.selectedKey.length > 0 && this.noticeMessage.length === 0) {
            Text(I18n.t('group_no_courses'))
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')
              .textAlign(TextAlign.Center)
              .margin({ top: 14 })
              .padding({ top: 18, bottom: 18 })
              .backgroundColor($r('app.color.glass_chip'))
              .border({ width: 1, color: $r('app.color.glass_border') })
              .borderRadius(16)
          }

          if (this.selectedGroupId.length > 0) {
            Row() {
              Text(I18n.t('group_activities_title'))
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
              Button(this.isLoadingActivities ? I18n.t('group_loading') : I18n.t('group_refresh_activities'))
                .height(34)
                .fontSize(12)
                .padding({ left: 12, right: 12 })
                .attributeModifier(glassSoftButton)
                .enabled(!this.isLoadingActivities)
                .onClick(() => {
                  this.reloadSelectedGroup();
                })
            }
            .width('100%')
            .margin({ top: 20, bottom: 8 })

            if (!this.isLoadingActivities && this.activities.length === 0) {
              Text(I18n.t('group_no_activities'))
                .fontSize(13)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')
                .textAlign(TextAlign.Center)
                .padding({ top: 20, bottom: 20 })
                .backgroundColor($r('app.color.glass_chip'))
                .border({ width: 1, color: $r('app.color.glass_border') })
                .borderRadius(16)
            } else {
              Column({ space: 10 }) {
                ForEach(this.activities, (info: IMSignActivityInfo) => {
                  Column() {
                    Row() {
                      Text(info.title)
                        .fontSize(15)
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.text_primary'))
                        .layoutWeight(1)
                      if (info.isUnsupportedLegacySign) {
                        Text(I18n.t('group_legacy_sign'))
                          .fontSize(11)
                          .fontColor($r('app.color.warning'))
                          .backgroundColor($r('app.color.card_orange'))
                          .border({ width: 1, color: $r('app.color.card_orange') })
                          .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                          .borderRadius(10)
                      }
                    }
                    .width('100%')

                    Text(info.activeTypeName + (info.startTimeTitle.length > 0 ? ' · ' + info.startTimeTitle : ''))
                      .fontSize(12)
                      .fontColor($r('app.color.text_secondary'))
                      .margin({ top: 6 })
                      .alignSelf(ItemAlign.Start)
                    Text(info.courseName)
                      .fontSize(12)
                      .fontColor($r('app.color.text_secondary'))
                      .margin({ top: 4 })
                      .alignSelf(ItemAlign.Start)
                  }
                  .width('100%')
                  .padding(14)
                  .attributeModifier(glassSmallColumn)
                  .alignItems(HorizontalAlign.Start)
                  .opacity(this.isOpeningActivity ? 0.6 : 1)
                  .onClick(() => {
                    if (!this.isOpeningActivity) {
                      this.openActivity(info);
                    }
                  })
                }, (info: IMSignActivityInfo): string => String(info.activeId))
              }
              .width('100%')
            }
          }

          Text(I18n.t('group_history_notice'))
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .lineHeight(18)
            .width('100%')
            .margin({ top: 18 })
            .padding(14)
            .backgroundColor($r('app.color.glass_chip'))
            .border({ width: 1, color: $r('app.color.glass_border') })
            .borderRadius(16)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 24 })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.surface'))
      .align(Alignment.TopStart)
    }
    .title(I18n.t('page_group_sign'))
    .backgroundColor('rgba(255,255,255,0)')
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.loadProfiles();
    })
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
    this.noticeMessage = '';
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
    this.noticeMessage = '';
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
        if (this.groups.length === 0) {
          this.noticeMessage = I18n.t('group_no_courses');
        }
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