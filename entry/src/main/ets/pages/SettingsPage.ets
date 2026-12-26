import { common } from '@kit.AbilityKit';
import { AppState } from '../common/AppState';
import { AppSettings, SignStatistics } from '../model/Entities';
import { I18n } from '../common/I18n';
import { CallOutcome, safeCallOutcome } from '../common/Result';

const UPSTREAM_STABLE_VERSION: string = '1.21.0-stable-261221';
const UPSTREAM_STABLE_VERSION_CODE: string = '121001221';
const APP_VERSION_NAME: string = '1.0.0';
const APP_VERSION_CODE: string = '1000000';
const UPSTREAM_RELEASE_URL: string = 'https://github.com/aquamarine5/ChaoxingSignFaker/releases/tag/1.21.0-stable';
const UPSTREAM_REPOSITORY_URL: string = 'https://github.com/aquamarine5/ChaoxingSignFaker';
const AUTHOR_EMAIL_URL: string = 'mailto:aquamarine5forever@gmail.com?subject=ChaoxingSignFaker';

@Component
export struct SettingsPage {
  onLogout: () => void = () => {};
  onOpenActivities: () => void = () => {};
  onOpenLocations: () => void = () => {};
  onOpenClientCustomization: () => void = () => {};
  @State accountName: string = '';
  @State schoolName: string = '';
  @State phoneNumber: string = '';
  @State avatarUrl: string = '';
  @State isReminderEnabled: boolean = true;
  @State isImReminderEnabled: boolean = true;
  @State isPreferredOnly: boolean = false;
  @State isDeviceCodeTipHidden: boolean = false;
  @State refreshIntervalMinutes: number = 15;
  @State signStatistics: SignStatistics = {
    passwordCount: 0,
    locationCount: 0,
    qrCodeCount: 0,
    photoCount: 0,
    gestureCount: 0,
    otherAccountCount: 0
  };
  private sponsorDialog: CustomDialogController | null = null;

  aboutToAppear(): void {
    this.reloadAccount();
    this.sponsorDialog = new CustomDialogController({
      builder: SponsorQrDialog(),
      alignment: DialogAlignment.Center,
      autoCancel: true,
      customStyle: true
    });
  }

  private reloadAccount(): void {
    const state: AppState = AppState.getInstance();
    const account = state.getAccount();
    if (account !== null) {
      this.accountName = account.displayName;
      this.schoolName = account.schoolName;
      this.phoneNumber = account.username;
      this.avatarUrl = account.avatarUrl;
    }
    const settings: AppSettings = state.getSettings();
    this.isReminderEnabled = settings.isReminderEnabled;
    this.isImReminderEnabled = settings.isImReminderEnabled;
    this.isPreferredOnly = settings.isPreferredOnly;
    this.refreshIntervalMinutes = settings.refreshIntervalMinutes;
    this.isDeviceCodeTipHidden = state.isDeviceCodeTipHidden();
    this.signStatistics = state.getSignStatistics();
  }

  build() {
    Scroll() {
      Column({ space: 8 }) {
        this.UpdateCard()
        this.ProfileCard()
        this.SponsorCard()
        this.LocationsButton()
        this.StatisticsCard()
        this.ClientCustomizationButton()
        this.GithubCard()
        this.ContactCard()
        Text(I18n.t('settings_build_footer', APP_VERSION_NAME, APP_VERSION_CODE))
          .fontSize(10)
          .lineHeight(14)
          .fontColor('#777777')
          .width('100%')
        this.UpstreamSettings()

        Column({ space: 8 }) {
          Text($r('app.string.settings_local_options'))
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .width('100%')
          this.Preferences()
          this.ActivitiesButton()
        }
        .width('100%')
        .padding(16)
        .backgroundColor($r('app.color.card_background'))
        .borderRadius(18)

        Row({ space: 8 }) {
          Image($r('app.media.ic_info'))
            .width(18)
            .height(18)
            .fillColor($r('app.color.text_secondary'))
          Text($r('app.string.settings_disclaimer'))
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .lineHeight(18)
            .layoutWeight(1)
        }
        .width('100%')
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 4, bottom: 24 })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_background'))
    .align(Alignment.TopStart)
    .onVisibleAreaChange([0.0, 1.0], (isVisible: boolean, currentRatio: number) => {
      if (isVisible && currentRatio > 0.0) {
        this.reloadAccount();
      }
    })
  }

  @Builder
  private UpdateCard() {
    Row({ space: 10 }) {
      Image($r('app.media.ic_package_open_white'))
        .width(42)
        .height(42)
      Column({ space: 6 }) {
        Text($r('app.string.settings_update_card_title'))
          .fontSize(19)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
        Text(I18n.t('settings_latest_stable_version', UPSTREAM_STABLE_VERSION, UPSTREAM_STABLE_VERSION_CODE))
          .fontSize(13)
          .lineHeight(18)
          .fontColor(Color.White)
          .width('100%')
        Text(I18n.t('settings_current_version', APP_VERSION_NAME, APP_VERSION_CODE))
          .fontSize(13)
          .lineHeight(18)
          .fontColor(Color.White)
        Text($r('app.string.settings_update_source'))
          .fontSize(11)
          .lineHeight(15)
          .fontColor(Color.White)
          .width('100%')
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      Column({ space: 4 }) {
        Button({ type: ButtonType.Circle }) {
          Image($r('app.media.ic_file_text_white'))
            .width(25)
            .height(25)
        }
        .width(42)
        .height(42)
        .padding(0)
        .backgroundColor(Color.Transparent)
        .accessibilityText($r('app.string.settings_open_releases'))
        .onClick(() => {
          this.openExternalLink(UPSTREAM_RELEASE_URL);
        })
        Button({ type: ButtonType.Circle }) {
          Image($r('app.media.ic_settings_white'))
            .width(25)
            .height(25)
        }
        .width(42)
        .height(42)
        .padding(0)
        .backgroundColor(Color.Transparent)
        .accessibilityText($r('app.string.page_client_customization'))
        .onClick(() => {
          this.onOpenClientCustomization();
        })
      }
    }
    .width('100%')
    .padding({ left: 18, right: 12, top: 16, bottom: 16 })
    .backgroundColor('#FFC400')
    .borderRadius(20)
  }

  @Builder
  private SponsorCard() {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 10 }) {
        Image($r('app.media.ic_coffee_white'))
          .width(40)
          .height(40)
        Text($r('app.string.settings_donate_message'))
          .fontSize(14)
          .lineHeight(20)
          .fontColor(Color.White)
          .layoutWeight(1)
          .textAlign(TextAlign.Start)
      }
      .width('100%')
    }
    .width('100%')
    .padding(14)
    .backgroundColor('#EA7293')
    .borderRadius(18)
    .onClick(() => {
      this.sponsorDialog?.open();
    })
  }

  @Builder
  private GithubCard() {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 10 }) {
        Image($r('app.media.ic_github_white'))
          .width(42)
          .height(42)
        Text($r('app.string.settings_github_star'))
          .fontSize(15)
          .lineHeight(21)
          .fontColor(Color.White)
          .fontWeight(FontWeight.Medium)
          .layoutWeight(1)
      }
      .width('100%')
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#55BB8A')
    .borderRadius(18)
    .onClick(() => {
      this.openExternalLink(UPSTREAM_REPOSITORY_URL);
    })
  }

  @Builder
  private ContactCard() {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 10 }) {
        Image($r('app.media.ic_mail_white'))
          .width(42)
          .height(42)
        Column({ space: 3 }) {
          Text($r('app.string.settings_contact_author'))
            .fontSize(14)
            .lineHeight(20)
            .fontColor(Color.White)
          Text($r('app.string.settings_contact_email'))
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#C08EAF')
    .borderRadius(18)
    .onClick(() => {
      this.openExternalLink(AUTHOR_EMAIL_URL);
    })
  }

  @Builder
  private UpstreamSettings() {
    Column({ space: 2 }) {
      this.DeviceCodeSettingRow()
      this.ExternalQuerySettingRow()
      this.DeveloperModeSettingRow()
    }
    .width('100%')
    .padding({ top: 4, bottom: 4 })
  }

  @Builder
  private DeviceCodeSettingRow() {
    Row({ space: 8 }) {
      Image($r('app.media.ic_device_code'))
        .width(26)
        .height(26)
      Text($r('app.string.settings_device_code_hide'))
        .fontSize(15)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
        .onClick(() => {
          this.setDeviceCodeTipHidden(!this.isDeviceCodeTipHidden);
        })
      Divider()
        .vertical(true)
        .height(34)
        .color($r('app.color.divider'))
      Toggle({ type: ToggleType.Switch, isOn: this.isDeviceCodeTipHidden })
        .selectedColor('#45BFAE')
        .accessibilityText($r('app.string.settings_device_code_hide'))
        .onChange((isOn: boolean) => {
          this.setDeviceCodeTipHidden(isOn);
        })
    }
    .width('100%')
    .constraintSize({ minHeight: 48 })
  }

  @Builder
  private ExternalQuerySettingRow() {
    Row({ space: 8 }) {
      Image($r('app.media.ic_server_plus'))
        .width(26)
        .height(26)
      Text($r('app.string.settings_external_query'))
        .fontSize(15)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
        .onClick(() => {
          this.showUnsupportedSetting(I18n.t('settings_external_unavailable_message'));
        })
      Button({ type: ButtonType.Circle }) {
        Image($r('app.media.ic_circle_question_mark'))
          .width(22)
          .height(22)
      }
      .width(34)
      .height(34)
      .padding(0)
      .backgroundColor(Color.Transparent)
      .accessibilityText($r('app.string.settings_external_query_help'))
      .onClick(() => {
        this.showUnsupportedSetting(I18n.t('settings_external_unavailable_message'));
      })
      Divider()
        .vertical(true)
        .height(34)
        .color($r('app.color.divider'))
      Toggle({ type: ToggleType.Switch, isOn: false })
        .enabled(false)
        .selectedColor('#45BFAE')
        .accessibilityText($r('app.string.settings_unsupported_title'))
    }
    .width('100%')
    .constraintSize({ minHeight: 48 })
  }

  @Builder
  private DeveloperModeSettingRow() {
    Row({ space: 8 }) {
      Image($r('app.media.ic_wrench_teal'))
        .width(26)
        .height(26)
      Column({ space: 2 }) {
        Text($r('app.string.settings_dev_mode'))
          .fontSize(15)
          .fontColor($r('app.color.text_primary'))
        Text($r('app.string.settings_dev_mode_unavailable_desc'))
          .fontSize(11)
          .fontColor($r('app.color.text_secondary'))
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      .onClick(() => {
        this.showUnsupportedSetting(I18n.t('settings_dev_mode_unavailable_message'));
      })
      Divider()
        .vertical(true)
        .height(34)
        .color($r('app.color.divider'))
      Toggle({ type: ToggleType.Switch, isOn: false })
        .enabled(false)
        .selectedColor('#45BFAE')
        .accessibilityText($r('app.string.settings_unsupported_title'))
    }
    .width('100%')
    .constraintSize({ minHeight: 52 })
  }

  private setDeviceCodeTipHidden(isHidden: boolean): void {
    this.isDeviceCodeTipHidden = isHidden;
    AppState.getInstance().setDeviceCodeTipHidden(isHidden);
  }

  private showUnsupportedSetting(message: string): void {
    this.getUIContext().showAlertDialog({
      title: $r('app.string.settings_unsupported_title'),
      message: message,
      primaryButton: {
        value: $r('app.string.settings_unsupported_confirm'),
        fontColor: $r('app.color.primary'),
        action: () => {}
      }
    });
  }

  private openExternalLink(uri: string): void {
    const context: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
    safeCallOutcome<void>(async (): Promise<void> => {
      await context.startAbility({
        action: 'ohos.want.action.viewData',
        uri: uri
      });
    }).then((outcome: CallOutcome<void>) => {
      if (!outcome.isSuccess) {
        this.getUIContext().getPromptAction().showToast({ message: I18n.t('settings_open_link_failed') });
      }
    });
  }

  @Builder
  private StatisticsCard() {
    Row({ space: 10 }) {
      Image($r('app.media.ic_chart_white'))
        .width(44)
        .height(44)
      Column({ space: 8 }) {
        Text($r('app.string.settings_statistics_title'))
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .width('100%')
        Row({ space: 2 }) {
          this.StatisticIconItem($r('app.media.ic_camera_white'), this.signStatistics.photoCount)
          this.StatisticIconItem($r('app.media.ic_map_pinned_white'), this.signStatistics.locationCount)
          this.StatisticIconItem($r('app.media.ic_scan_white'), this.signStatistics.qrCodeCount)
          this.StatisticIconItem($r('app.media.ic_cursor_white'), this.signStatistics.passwordCount)
          this.StatisticIconItem($r('app.media.ic_pattern_white'), this.signStatistics.gestureCount)
        }
        .width('100%')
        Row() {
          this.StatisticIconItem($r('app.media.ic_users_white'), this.signStatistics.otherAccountCount)
        }
        .width('100%')
        Button({ type: ButtonType.Normal }) {
          Row({ space: 8 }) {
            Image($r('app.media.ic_chart_teal'))
              .width(21)
              .height(21)
            Text($r('app.string.settings_statistics_rank'))
              .fontSize(15)
              .fontColor('#113F3C')
          }
          .justifyContent(FlexAlign.Center)
          .width('100%')
        }
        .width('100%')
        .height(42)
        .padding({ left: 10, right: 10 })
        .backgroundColor('#82F0D9')
        .borderRadius(24)
        .onClick(() => {
          this.showUnsupportedSetting(I18n.t('settings_rank_unavailable_message'));
        })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 18, bottom: 18 })
    .backgroundColor('#239FB8')
    .borderRadius(20)
  }

  @Builder
  private StatisticIconItem(icon: Resource, count: number) {
    Row({ space: 3 }) {
      Image(icon)
        .width(19)
        .height(19)
      Text(String(count))
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.White)
        .maxLines(1)
    }
    .layoutWeight(1)
    .alignItems(VerticalAlign.Center)
    .constraintSize({ minHeight: 24 })
  }

  @Builder
  private ProfileCard() {
    Row({ space: 8 }) {
      Stack() {
        Text(this.accountName.length > 0 ? this.accountName.substring(0, 1) : '?')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
        if (this.avatarUrl.length > 0) {
          Image(this.avatarUrl)
            .width(40)
            .height(40)
            .objectFit(ImageFit.Cover)
        }
      }
      .width(40)
      .height(40)
      .backgroundColor('#33FFFFFF')
      .borderRadius(5)
      .clip(true)

      Column({ space: 2 }) {
        Text(I18n.t('settings_logged_in_user', this.accountName))
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.schoolName.length > 0 ? `${this.schoolName} · ${this.phoneNumber}` : this.phoneNumber)
          .fontSize(12)
          .fontColor(Color.White)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Button({ type: ButtonType.Circle }) {
        Image($r('app.media.ic_log_out_white'))
          .width(24)
          .height(24)
      }
      .width(44)
      .height(44)
      .padding(0)
      .backgroundColor(Color.Transparent)
      .accessibilityText($r('app.string.action_logout'))
      .onClick(() => {
        this.confirmLogout();
      })
    }
    .width('100%')
    .padding({ left: 24, right: 16, top: 11, bottom: 11 })
    .backgroundColor($r('app.color.profile_background'))
    .borderRadius(18)
  }

  @Builder
  private ActivitiesButton() {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 8 }) {
        Image($r('app.media.ic_list_checks'))
          .width(40)
          .height(40)
          .fillColor($r('app.color.action_content'))
        Column({ space: 2 }) {
          Text($r('app.string.page_activities'))
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.action_content'))
          Text($r('app.string.settings_activities_desc'))
            .fontSize(11)
            .lineHeight(14)
            .fontColor($r('app.color.action_content'))
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
    }
    .width('100%')
    .padding({ left: 26, right: 24, top: 11, bottom: 11 })
    .backgroundColor($r('app.color.action_blue'))
    .borderRadius(18)
    .onClick(() => {
      this.onOpenActivities();
    })
  }

  @Builder
  private LocationsButton() {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 8 }) {
        Image($r('app.media.ic_map_pinned_white'))
          .width(40)
          .height(40)
        Column({ space: 2 }) {
          Text($r('app.string.settings_favorite_locations_title'))
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
          Text($r('app.string.settings_favorite_locations_desc'))
            .fontSize(11)
            .lineHeight(14)
            .fontColor(Color.White)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
    }
    .width('100%')
    .padding({ left: 24, right: 18, top: 14, bottom: 14 })
    .backgroundColor('#7FB0DC')
    .borderRadius(18)
    .onClick(() => {
      this.onOpenLocations();
    })
  }

  @Builder
  private ClientCustomizationButton() {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 8 }) {
        Image($r('app.media.ic_settings_white'))
          .width(40)
          .height(40)
        Column({ space: 2 }) {
          Text($r('app.string.settings_custom_client_title'))
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
          Text($r('app.string.settings_client_customization_desc'))
            .fontSize(11)
            .lineHeight(14)
            .fontColor(Color.White)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
    }
    .width('100%')
    .padding({ left: 24, right: 18, top: 14, bottom: 14 })
    .backgroundColor('#EEA08C')
    .borderRadius(18)
    .onClick(() => {
      this.onOpenClientCustomization();
    })
  }

  @Builder
  private Preferences() {
    Column({ space: 2 }) {
      this.SwitchRow($r('app.media.ic_clock_alert'), $r('app.string.settings_reminder'),
        $r('app.string.settings_reminder_desc'), (): boolean => this.isReminderEnabled, (isOn: boolean): void => {
          this.isReminderEnabled = isOn;
          this.persistSettings();
        })

      this.SwitchRow($r('app.media.ic_users_round'), $r('app.string.settings_im_reminder'),
        $r('app.string.settings_im_reminder_desc'), (): boolean => this.isImReminderEnabled, (isOn: boolean): void => {
          this.isImReminderEnabled = isOn;
          this.persistSettings();
        })

      this.SwitchRow($r('app.media.ic_star_fill'), $r('app.string.settings_preferred_only'), '',
        (): boolean => this.isPreferredOnly, (isOn: boolean): void => {
          this.isPreferredOnly = isOn;
          this.persistSettings();
        })

      Row({ space: 8 }) {
        Text($r('app.string.settings_refresh_interval'))
          .fontSize(15)
          .fontColor($r('app.color.text_primary'))
          .layoutWeight(1)
        Text(I18n.t('settings_refresh_interval_value', this.refreshIntervalMinutes))
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.primary'))
      }
      .width('100%')
      .margin({ top: 12 })

      Slider({ value: this.refreshIntervalMinutes, min: 5, max: 60, step: 5 })
        .width('100%')
        .selectedColor($r('app.color.primary'))
        .trackColor($r('app.color.divider'))
        .blockColor($r('app.color.primary'))
        .onChange((value: number, mode: SliderChangeMode) => {
          this.refreshIntervalMinutes = value;
          if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) {
            this.persistSettings();
          }
        })
    }
    .width('100%')
  }

  @Builder
  private SwitchRow(icon: Resource, title: Resource, description: ResourceStr, isEnabled: () => boolean,
    onChange: (isOn: boolean) => void) {
    Row({ space: 8 }) {
      Image(icon)
        .width(24)
        .height(24)
        .fillColor($r('app.color.primary'))
      Column({ space: 2 }) {
        Text(title)
          .fontSize(15)
          .fontColor($r('app.color.text_primary'))
        if (description !== '') {
          Text(description)
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      .onClick(() => {
        onChange(!isEnabled());
      })

      Divider()
        .vertical(true)
        .height(32)
        .color($r('app.color.divider'))

      Toggle({ type: ToggleType.Switch, isOn: isEnabled() })
        .selectedColor($r('app.color.primary'))
        .accessibilityText(title)
        .onChange(onChange)
    }
    .width('100%')
    .constraintSize({ minHeight: 48 })
    .padding({ top: 4, bottom: 4 })
  }

  private persistSettings(): void {
    AppState.getInstance().saveSettings({
      isReminderEnabled: this.isReminderEnabled,
      isImReminderEnabled: this.isImReminderEnabled,
      isPreferredOnly: this.isPreferredOnly,
      refreshIntervalMinutes: this.refreshIntervalMinutes
    });
  }

  private confirmLogout(): void {
    this.getUIContext().showAlertDialog({
      message: $r('app.string.confirm_logout'),
      primaryButton: {
        value: $r('app.string.action_cancel'),
        fontColor: $r('app.color.primary'),
        action: () => {}
      },
      secondaryButton: {
        value: $r('app.string.action_logout'),
        fontColor: $r('app.color.danger'),
        action: () => {
          AppState.getInstance().logout();
          this.onLogout();
        }
      }
    });
  }
}

@CustomDialog
struct SponsorQrDialog {
  controller: CustomDialogController;

  build() {
    Column({ space: 10 }) {
      Text($r('app.string.settings_sponsor_dialog_title'))
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
      Image($r('app.media.sponsor_qr'))
        .width('100%')
        .height(440)
        .objectFit(ImageFit.Contain)
      Text($r('app.string.settings_sponsor_dialog_hint'))
        .fontSize(13)
        .fontColor($r('app.color.text_secondary'))
      Button($r('app.string.settings_dialog_close'))
        .width('100%')
        .height(42)
        .backgroundColor($r('app.color.primary'))
        .onClick(() => {
          this.controller.close();
        })
    }
    .width('90%')
    .padding(16)
    .backgroundColor($r('app.color.page_background'))
    .borderRadius(18)
  }
}
