import { AppState } from '../common/AppState';
import { AppSettings } from '../model/Entities';
import { I18n } from '../common/I18n';

@Component
export struct SettingsPage {
  onLogout: () => void = () => {};
  onOpenActivities: () => void = () => {};
  @State accountName: string = '';
  @State schoolName: string = '';
  @State phoneNumber: string = '';
  @State avatarUrl: string = '';
  @State isReminderEnabled: boolean = true;
  @State isPreferredOnly: boolean = false;
  @State refreshIntervalMinutes: number = 15;

  aboutToAppear(): void {
    this.reloadAccount();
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
    this.isPreferredOnly = settings.isPreferredOnly;
    this.refreshIntervalMinutes = settings.refreshIntervalMinutes;
  }

  build() {
    Scroll() {
      Column({ space: 8 }) {
        this.ProfileCard()
        this.ActivitiesButton()

        Text(`ChaoxingSignFaker · ${I18n.t('settings_version', '1.0.0')}`)
          .fontSize(10)
          .lineHeight(12)
          .fontColor($r('app.color.text_secondary'))

        this.Preferences()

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
  private ProfileCard() {
    Row({ space: 8 }) {
      Stack() {
        Text(this.accountName.length > 0 ? this.accountName.substring(0, 1) : '?')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.profile_content'))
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
          .fontColor($r('app.color.profile_content'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.schoolName.length > 0 ? `${this.schoolName} · ${this.phoneNumber}` : this.phoneNumber)
          .fontSize(12)
          .fontColor($r('app.color.profile_content'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Button({ type: ButtonType.Circle }) {
        Image($r('app.media.ic_log_out'))
          .width(24)
          .height(24)
          .fillColor($r('app.color.profile_content'))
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
    .padding({ left: 26, right: 16, top: 11, bottom: 11 })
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
  private Preferences() {
    Column({ space: 2 }) {
      this.SwitchRow($r('app.media.ic_clock_alert'), $r('app.string.settings_reminder'),
        $r('app.string.settings_reminder_desc'), (): boolean => this.isReminderEnabled, (isOn: boolean): void => {
          this.isReminderEnabled = isOn;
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
