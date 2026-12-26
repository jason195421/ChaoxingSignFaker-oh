import { AppState } from '../common/AppState';
import { I18n } from '../common/I18n';
import { glassCardColumn, glassInput, glassPrimaryButton, glassSoftButton, glassTextArea } from '../common/GlassTheme';
import { ClientConfiguration, SchoolUnit, SignAccountProfile } from '../model/Entities';
import { CLIENT_APP_PROFILES, ClientAppProfile } from '../network/ChaoxingDeviceInfo';

@Component
export struct ClientCustomizationPage {
  @State fidText: string = '';
  @State appProfileId: string = 'default';
  @State customUserAgent: string = '';
  @State customPackageName: string = '';
  @State schoolUnits: SchoolUnit[] = [];
  @State profiles: SignAccountProfile[] = [];
  @State selectedProfileKey: string = 'self';
  @State accountSchoolName: string = '';
  @State noticeMessage: string = '';
  @State errorMessage: string = '';
  @State isSaving: boolean = false;

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 12 }) {
          Column({ space: 6 }) {
            Text(I18n.t('client_customization_title'))
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .width('100%')
            Text(I18n.t('client_customization_description'))
              .fontSize(13)
              .lineHeight(18)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')
          }
          .width('100%')
          .padding(16)
          .attributeModifier(glassCardColumn)
          .alignItems(HorizontalAlign.Start)

          Column({ space: 8 }) {
            Text(I18n.t('client_select_account'))
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .width('100%')
            Scroll() {
              Row({ space: 8 }) {
                ForEach(this.profiles, (profile: SignAccountProfile) => {
                  Button(profile.isSelf ? I18n.t('account_self_prefix') + profile.displayName : profile.displayName)
                    .height(38)
                    .fontSize(13)
                    .padding({ left: 14, right: 14 })
                    .backgroundColor(this.selectedProfileKey === profile.key ? $r('app.color.primary') : $r('app.color.glass_chip'))
                    .fontColor(this.selectedProfileKey === profile.key ? $r('app.color.on_primary') : $r('app.color.text_primary'))
                    .borderRadius(18)
                    .onClick(() => {
                      this.selectProfile(profile);
                    })
                }, (profile: SignAccountProfile): string => profile.key)
              }
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .width('100%')
          }
          .width('100%')
          .padding(16)
          .attributeModifier(glassCardColumn)
          .alignItems(HorizontalAlign.Start)

          if (this.schoolUnits.length > 0) {
            Column({ space: 8 }) {
              Text(I18n.t('client_school_units'))
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
                .width('100%')
              ForEach(this.schoolUnits, (unit: SchoolUnit) => {
                Button({ type: ButtonType.Normal }) {
                  Row() {
                    Column({ space: 2 }) {
                      Text(unit.schoolName)
                        .fontSize(14)
                        .fontColor($r('app.color.text_primary'))
                      Text(`fid=${unit.fid}`)
                        .fontSize(11)
                        .fontColor($r('app.color.text_secondary'))
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)
                    if (this.fidText === String(unit.fid)) {
                      Text('✓')
                        .fontSize(18)
                        .fontColor($r('app.color.primary'))
                    }
                  }
                  .width('100%')
                }
                .width('100%')
                .padding(12)
                .backgroundColor($r('app.color.card_background'))
                .borderRadius(14)
                .onClick(() => {
                  this.fidText = String(unit.fid);
                  this.accountSchoolName = unit.schoolName;
                })
              }, (unit: SchoolUnit): string => `${unit.fid}_${unit.schoolName}`)
            }
            .width('100%')
            .padding(16)
            .attributeModifier(glassCardColumn)
            .alignItems(HorizontalAlign.Start)
          }

          Column({ space: 8 }) {
            Text(I18n.t('client_school_unit_id'))
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .width('100%')
            TextInput({ text: this.fidText, placeholder: this.accountSchoolName.length > 0 ? this.accountSchoolName : I18n.t('client_school_unit_placeholder') })
              .width('100%')
              .height(48)
              .type(InputType.Number)
              .attributeModifier(glassInput)
              .onChange((value: string) => {
                this.fidText = value;
                this.accountSchoolName = '';
              })
          }
          .width('100%')
          .padding(16)
          .attributeModifier(glassCardColumn)
          .alignItems(HorizontalAlign.Start)

          Column({ space: 8 }) {
            Text(I18n.t('client_app_profile'))
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .width('100%')
            ForEach(CLIENT_APP_PROFILES, (profile: ClientAppProfile) => {
              Button({ type: ButtonType.Normal }) {
                Row() {
                  Text(I18n.t('client_profile_' + profile.id))
                    .fontSize(14)
                    .fontColor(this.appProfileId === profile.id ? $r('app.color.on_primary') : $r('app.color.text_primary'))
                    .layoutWeight(1)
                  if (this.appProfileId === profile.id) {
                    Text('✓')
                      .fontSize(16)
                      .fontColor($r('app.color.on_primary'))
                  }
                }
                .width('100%')
              }
              .width('100%')
              .padding(12)
              .backgroundColor(this.appProfileId === profile.id ? $r('app.color.primary') : $r('app.color.card_background'))
              .borderRadius(14)
              .onClick(() => {
                this.appProfileId = profile.id;
                this.customUserAgent = '';
                this.customPackageName = '';
              })
            }, (profile: ClientAppProfile): string => profile.id)
            Text(I18n.t('client_custom_user_agent'))
              .fontSize(14)
              .fontColor($r('app.color.text_primary'))
              .width('100%')
              .margin({ top: 8 })
            TextArea({ text: this.customUserAgent, placeholder: I18n.t('client_custom_user_agent_placeholder') })
              .width('100%')
              .height(116)
              .attributeModifier(glassTextArea)
              .onChange((value: string) => {
                this.customUserAgent = value;
              })
            Text(I18n.t('client_custom_package_name'))
              .fontSize(14)
              .fontColor($r('app.color.text_primary'))
              .width('100%')
              .margin({ top: 8 })
            TextInput({ text: this.customPackageName, placeholder: I18n.t('client_custom_package_name_placeholder') })
              .width('100%')
              .height(48)
              .attributeModifier(glassInput)
              .onChange((value: string) => {
                this.customPackageName = value;
              })
          }
          .width('100%')
          .padding(16)
          .attributeModifier(glassCardColumn)
          .alignItems(HorizontalAlign.Start)

          if (this.errorMessage.length > 0) {
            Text(this.errorMessage)
              .fontSize(13)
              .fontColor($r('app.color.danger'))
              .width('100%')
          }
          if (this.noticeMessage.length > 0) {
            Text(this.noticeMessage)
              .fontSize(13)
              .fontColor($r('app.color.success'))
              .width('100%')
          }

          Button(this.isSaving ? I18n.t('action_saving') : I18n.t('action_save'))
            .width('100%')
            .height(46)
            .attributeModifier(glassPrimaryButton)
            .enabled(!this.isSaving)
            .onClick(() => {
              this.saveConfiguration();
            })
          Button(I18n.t('action_reset'))
            .width('100%')
            .height(42)
            .attributeModifier(glassSoftButton)
            .enabled(!this.isSaving)
            .onClick(() => {
              this.resetConfiguration();
            })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 24 })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.page_background'))
    }
    .title(I18n.t('page_client_customization'))
    .backgroundColor($r('app.color.page_background'))
    .onReady(() => {
      const state: AppState = AppState.getInstance();
      this.profiles = state.getSignProfiles();
      this.selectedProfileKey = 'self';
      this.loadSelectedProfileConfiguration();
    })
  }

  private saveConfiguration(): void {
    const rawFid: string = this.fidText.trim();
    const fid: number = rawFid.length > 0 ? Number(rawFid) : 0;
    const packageName: string = this.customPackageName.trim();
    const userAgent: string = this.customUserAgent.trim();
    const isUserAgentValid: boolean = userAgent.length === 0 || /^[\x20-\x7E]*$/.test(userAgent);
    const isPackageNameValid: boolean = packageName.length === 0 || /^[A-Za-z0-9_.]+$/.test(packageName);
    if ((rawFid.length > 0 && (!Number.isInteger(fid) || fid <= 0)) || !isUserAgentValid || !isPackageNameValid) {
      this.errorMessage = I18n.t('client_configuration_invalid');
      this.noticeMessage = '';
      return;
    }
    this.isSaving = true;
    this.errorMessage = '';
    const configuration: ClientConfiguration = {
      fid: fid,
      appProfileId: this.appProfileId,
      customUserAgent: userAgent,
      customPackageName: packageName
    };
    AppState.getInstance().saveClientConfiguration(this.selectedProfileKey, configuration);
    this.isSaving = false;
    this.noticeMessage = I18n.t('client_configuration_saved');
  }

  private resetConfiguration(): void {
    this.fidText = '';
    this.appProfileId = 'default';
    this.customUserAgent = '';
    this.customPackageName = '';
    this.accountSchoolName = '';
    this.errorMessage = '';
    this.noticeMessage = '';
    AppState.getInstance().saveClientConfiguration(this.selectedProfileKey, {
      fid: 0,
      appProfileId: 'default',
      customUserAgent: '',
      customPackageName: ''
    });
  }

  private selectProfile(profile: SignAccountProfile): void {
    if (this.selectedProfileKey === profile.key) {
      return;
    }
    this.selectedProfileKey = profile.key;
    this.errorMessage = '';
    this.noticeMessage = '';
    this.loadSelectedProfileConfiguration();
  }

  private loadSelectedProfileConfiguration(): void {
    const profile: SignAccountProfile | undefined = this.profiles.find((item: SignAccountProfile): boolean =>
      item.key === this.selectedProfileKey);
    this.schoolUnits = profile !== undefined ? profile.account.schoolUnits ?? [] : [];
    this.accountSchoolName = profile !== undefined ? profile.account.schoolName : '';
    const configuration: ClientConfiguration = AppState.getInstance().getClientConfiguration(this.selectedProfileKey);
    this.fidText = configuration.fid > 0 ? String(configuration.fid) : '';
    this.appProfileId = configuration.appProfileId;
    this.customUserAgent = configuration.customUserAgent;
    this.customPackageName = configuration.customPackageName;
  }
}
