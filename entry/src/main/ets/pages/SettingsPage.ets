import { AppState } from '../common/AppState';
import { AppSettings } from '../model/Entities';
import { I18n } from '../common/I18n';
import { glassDangerSoftButton } from '../common/GlassTheme';

@Component
export struct SettingsPage {
  onLogout: () => void = () => {};
  onOpenAccounts: () => void = () => {};
  onOpenGroups: () => void = () => {};
  @State accountName: string = '';
  @State schoolName: string = '';
  @State phoneNumber: string = '';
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
    }
    const settings: AppSettings = state.getSettings();
    this.isReminderEnabled = settings.isReminderEnabled;
    this.isPreferredOnly = settings.isPreferredOnly;
    this.refreshIntervalMinutes = settings.refreshIntervalMinutes;
  }

  build() {
    Scroll() {
      Column() {
        Row() {
          Column() {
            Text(this.accountInitial())
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor('#FFFFFF')
          }
          .width(48)
          .height(48)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#D97962')
          .borderRadius(14)
          .margin({ right: 12 })

          Column() {
            Text(this.accountName)
              .fontSize(17)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.card_coral_ink'))
              .alignSelf(ItemAlign.Start)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(this.schoolName)
              .fontSize(12)
              .fontColor($r('app.color.card_coral_ink'))
              .opacity(0.8)
              .margin({ top: 4 })
              .alignSelf(ItemAlign.Start)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(this.phoneNumber)
              .fontSize(12)
              .fontColor($r('app.color.card_coral_ink'))
              .opacity(0.8)
              .margin({ top: 2 })
              .alignSelf(ItemAlign.Start)
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Button($r('app.string.action_logout'))
            .height(32)
            .fontSize(12)
            .padding({ left: 12, right: 12 })
            .attributeModifier(glassDangerSoftButton)
            .onClick(() => {
              AppState.getInstance().logout();
              this.onLogout();
            })
        }
        .width('100%')
        .padding(16)
        .backgroundColor($r('app.color.card_coral'))
        .borderRadius(22)
        .margin({ bottom: 12 })

        Row() {
          Column() {
            Text(I18n.t('settings_open_groups'))
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.card_yellow_ink'))
              .alignSelf(ItemAlign.Start)
            Text(I18n.t('settings_groups_desc'))
              .fontSize(12)
              .fontColor($r('app.color.card_yellow_ink'))
              .opacity(0.8)
              .margin({ top: 4 })
              .alignSelf(ItemAlign.Start)
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Text('›')
            .fontSize(26)
            .fontColor($r('app.color.card_yellow_ink'))
        }
        .width('100%')
        .padding(16)
        .backgroundColor($r('app.color.card_yellow'))
        .borderRadius(22)
        .margin({ bottom: 12 })
        .onClick(() => {
          this.onOpenGroups();
        })

        Row() {
          Column() {
            Text(I18n.t('settings_open_accounts'))
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.card_blue_ink'))
              .alignSelf(ItemAlign.Start)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(I18n.t('settings_accounts_desc'))
              .fontSize(12)
              .fontColor($r('app.color.card_blue_ink'))
              .opacity(0.8)
              .margin({ top: 4 })
              .alignSelf(ItemAlign.Start)
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Text('›')
            .fontSize(26)
            .fontColor($r('app.color.card_blue_ink'))
        }
        .width('100%')
        .padding(16)
        .backgroundColor($r('app.color.card_blue'))
        .borderRadius(22)
        .margin({ bottom: 12 })
        .onClick(() => {
          this.onOpenAccounts();
        })

        Column() {
          Row() {
            Column() {
              Text($r('app.string.settings_reminder'))
                .fontSize(15)
                .fontColor($r('app.color.text_primary'))
                .alignSelf(ItemAlign.Start)
              Text($r('app.string.settings_reminder_desc'))
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
                .margin({ top: 4 })
                .alignSelf(ItemAlign.Start)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Toggle({ type: ToggleType.Switch, isOn: this.isReminderEnabled })
              .selectedColor($r('app.color.primary'))
              .switchPointColor('#FFFFFF')
              .onChange((isOn: boolean) => {
                this.isReminderEnabled = isOn;
                this.persistSettings();
              })
          }
          .width('100%')
          .padding({ top: 14, bottom: 14 })

          Divider()
            .color($r('app.color.divider'))

          Row() {
            Text($r('app.string.settings_preferred_only'))
              .fontSize(15)
              .fontColor($r('app.color.text_primary'))
              .layoutWeight(1)

            Toggle({ type: ToggleType.Switch, isOn: this.isPreferredOnly })
              .selectedColor($r('app.color.primary'))
              .switchPointColor('#FFFFFF')
              .onChange((isOn: boolean) => {
                this.isPreferredOnly = isOn;
                this.persistSettings();
              })
          }
          .width('100%')
          .padding({ top: 14, bottom: 14 })

          Divider()
            .color($r('app.color.divider'))

          Column() {
            Row() {
              Text($r('app.string.settings_refresh_interval'))
                .fontSize(15)
                .fontColor($r('app.color.text_primary'))
              Blank()
              Text(I18n.t('settings_refresh_interval_value', this.refreshIntervalMinutes))
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.primary'))
            }
            .width('100%')

            Slider({
              value: this.refreshIntervalMinutes,
              min: 5,
              max: 60,
              step: 5
            })
            .width('100%')
            .selectedColor($r('app.color.primary'))
            .trackColor($r('app.color.divider'))
            .blockColor($r('app.color.primary'))
            .margin({ top: 8 })
            .onChange((value: number, mode: SliderChangeMode) => {
              if (mode === SliderChangeMode.End) {
                this.refreshIntervalMinutes = value;
                this.persistSettings();
              }
            })
          }
          .width('100%')
          .padding({ top: 14, bottom: 10 })
        }
        .width('100%')
        .padding({ left: 16, right: 16 })
        .backgroundColor($r('app.color.card_background'))
        .border({ width: 1, color: $r('app.color.glass_border') })
        .borderRadius(22)
        .alignItems(HorizontalAlign.Start)
        .margin({ bottom: 12 })

        Text(I18n.t('settings_disclaimer'))
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .lineHeight(20)
          .width('100%')
          .padding(14)
          .backgroundColor($r('app.color.glass_chip'))
          .borderRadius(16)
          .margin({ bottom: 12 })

        Text(I18n.t('settings_version', '1.0.0'))
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .width('100%')
          .textAlign(TextAlign.Center)
          .margin({ top: 8 })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 14, bottom: 24 })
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

  private accountInitial(): string {
    if (this.accountName.length > 0) {
      return this.accountName.substring(0, 1);
    }
    return '?';
  }

  private persistSettings(): void {
    AppState.getInstance().saveSettings({
      isReminderEnabled: this.isReminderEnabled,
      isPreferredOnly: this.isPreferredOnly,
      refreshIntervalMinutes: this.refreshIntervalMinutes
    });
  }
}
