import { AppState } from '../common/AppState';
import { AppSettings } from '../model/Entities';
import { I18n } from '../common/I18n';
import {
  glassCardColumn,
  glassCardRow,
  glassDangerButton,
  glassSoftButton
} from '../common/GlassTheme';

@Component
export struct SettingsPage {
  onLogout: () => void = () => {};
  onOpenAccounts: () => void = () => {};
  onOpenGroups: () => void = () => {};
  @State accountName: string = '';
  @State schoolName: string = '';
  @State isReminderEnabled: boolean = true;
  @State isPreferredOnly: boolean = false;
  @State refreshIntervalMinutes: number = 15;

  aboutToAppear(): void {
    const state: AppState = AppState.getInstance();
    const account = state.getAccount();
    if (account !== null) {
      this.accountName = account.displayName;
      this.schoolName = account.schoolName;
    }
    const settings: AppSettings = state.getSettings();
    this.isReminderEnabled = settings.isReminderEnabled;
    this.isPreferredOnly = settings.isPreferredOnly;
    this.refreshIntervalMinutes = settings.refreshIntervalMinutes;
  }

  build() {
    Scroll() {
      Column() {
        Text($r('app.string.page_settings'))
          .fontSize(26)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .width('100%')
          .padding({ top: 18, bottom: 14 })

        Row() {
          Column() {
            Text(this.accountInitial())
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor('#FFFFFF')
          }
          .width(46)
          .height(46)
          .justifyContent(FlexAlign.Center)
          .linearGradient({
            angle: 135,
            colors: [['#5C9BFF', 0.0], ['#7C6CFF', 0.55], ['#38D6B0', 1.0]]
          })
          .borderRadius(23)
          .border({ width: 1, color: '#80FFFFFF' })
          .margin({ right: 12 })

          Column() {
            Text(this.accountName)
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
              .alignSelf(ItemAlign.Start)

            Text(this.schoolName)
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .margin({ top: 4 })
              .alignSelf(ItemAlign.Start)
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .padding(16)
        .attributeModifier(glassCardRow)
        .margin({ bottom: 12 })

        Column() {
          Text(I18n.t('settings_section_features'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .alignSelf(ItemAlign.Start)
            .margin({ bottom: 10 })

          Button(I18n.t('settings_open_accounts'))
            .width('100%')
            .height(44)
            .fontSize(14)
            .attributeModifier(glassSoftButton)
            .onClick(() => {
              this.onOpenAccounts();
            })

          Button(I18n.t('settings_open_groups'))
            .width('100%')
            .height(44)
            .fontSize(14)
            .attributeModifier(glassSoftButton)
            .margin({ top: 10 })
            .onClick(() => {
              this.onOpenGroups();
            })
        }
        .width('100%')
        .padding(16)
        .attributeModifier(glassCardColumn)
        .margin({ bottom: 12 })

        Row() {
          Column() {
            Text($r('app.string.settings_reminder'))
              .fontSize(15)
              .fontColor($r('app.color.text_primary'))
            Text($r('app.string.settings_reminder_desc'))
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .margin({ top: 4 })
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
        .padding(16)
        .attributeModifier(glassCardRow)
        .margin({ bottom: 12 })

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
        .padding(16)
        .attributeModifier(glassCardRow)
        .margin({ bottom: 12 })

        Column() {
          Row() {
            Text($r('app.string.settings_refresh_interval'))
              .fontSize(15)
              .fontColor($r('app.color.text_primary'))
            Blank()
            Text(`${this.refreshIntervalMinutes} min`)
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
          .trackColor($r('app.color.glass_border'))
          .blockColor('#FFFFFF')
          .margin({ top: 8 })
          .onChange((value: number, mode: SliderChangeMode) => {
            if (mode === SliderChangeMode.End) {
              this.refreshIntervalMinutes = value;
              this.persistSettings();
            }
          })
        }
        .width('100%')
        .padding(16)
        .attributeModifier(glassCardColumn)
        .margin({ bottom: 12 })

        Text(I18n.t('settings_disclaimer'))
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .lineHeight(20)
          .width('100%')
          .padding(14)
          .backgroundColor($r('app.color.glass_chip'))
          .backgroundBlurStyle(BlurStyle.Thin)
          .border({ width: 1, color: $r('app.color.glass_border') })
          .borderRadius(16)
          .margin({ bottom: 12 })

        Button($r('app.string.action_logout'))
          .width('100%')
          .height(48)
          .fontSize(15)
          .attributeModifier(glassDangerButton)
          .margin({ top: 8 })
          .onClick(() => {
            AppState.getInstance().logout();
            this.onLogout();
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, bottom: 24 })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.surface'))
    .align(Alignment.TopStart)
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
