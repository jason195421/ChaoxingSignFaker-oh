import { common } from '@kit.AbilityKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { scanBarcode, scanCore } from '@kit.ScanKit';
import { AppState } from '../common/AppState';
import { I18n } from '../common/I18n';
import { CallOutcome, requirePredictable, Result, safeCallOutcome } from '../common/Result';
import { ErrorBanner } from '../components/CommonComponents';
import {
  glassCardColumn,
  glassDangerButton,
  glassDangerSoftButton,
  glassInput,
  glassNeutralButton,
  glassPrimaryButton,
  glassSoftButton,
  glassTextArea
} from '../common/GlassTheme';
import { Account, OtherUser } from '../model/Entities';

@Component
export struct AccountManagerPage {
  @State selfName: string = '';
  @State selfPhone: string = '';
  @State selfSchool: string = '';
  @State otherUsers: OtherUser[] = [];
  @State errorMessage: string = '';
  @State noticeMessage: string = '';
  @State isSubmitting: boolean = false;
  @State isPasswordFormVisible: boolean = false;
  @State isLinkFormVisible: boolean = false;
  @State addPhone: string = '';
  @State addPassword: string = '';
  @State addLink: string = '';
  @State pendingDeletePhone: string = '';
  @State sharePhone: string = '';
  @State shareLink: string = '';
  private pathStack: NavPathStack | null = null;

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
              .backgroundColor('rgba(46,158,91,0.16)')
              .backgroundBlurStyle(BlurStyle.Thin)
              .border({ width: 1, color: $r('app.color.glass_border') })
              .padding(12)
              .borderRadius(16)
              .margin({ bottom: 12 })
          }

          Column() {
            Row() {
              Column() {
                Text(I18n.t('account_current_title'))
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary'))
                  .alignSelf(ItemAlign.Start)
                Text(this.selfName)
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                  .margin({ top: 4 })
                  .alignSelf(ItemAlign.Start)
                Text(this.selfPhone + ' · ' + this.selfSchool)
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary'))
                  .margin({ top: 4 })
                  .alignSelf(ItemAlign.Start)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Text(this.userInitial(this.selfName))
                .fontSize(17)
                .fontWeight(FontWeight.Bold)
                .fontColor('#FFFFFF')
                .width(42)
                .height(42)
                .textAlign(TextAlign.Center)
                .backgroundColor('#1A73E8')
                .borderRadius(21)
                .border({ width: 1, color: 'rgba(255,255,255,0.55)' })
            }
            .width('100%')

            Row({ space: 8 }) {
              Button(I18n.t('account_refresh_self'))
                .height(34)
                .fontSize(12)
                .padding({ left: 12, right: 12 })
                .attributeModifier(glassSoftButton)
                .enabled(!this.isSubmitting)
                .onClick(() => {
                  this.refreshSelf();
                })
              Button(I18n.t('account_manage_face'))
                .height(34)
                .fontSize(12)
                .padding({ left: 12, right: 12 })
                .attributeModifier(glassSoftButton)
                .onClick(() => {
                  this.openFacePhotos('self');
                })
            }
            .margin({ top: 10 })
          }
          .width('100%')
          .padding(16)
          .attributeModifier(glassCardColumn)
          .alignItems(HorizontalAlign.Start)
          .margin({ bottom: 16 })

          Text(I18n.t('account_other_title'))
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .margin({ bottom: 8 })
            .alignSelf(ItemAlign.Start)

          if (this.otherUsers.length === 0) {
            Text(I18n.t('account_no_other'))
              .width('100%')
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
              .padding({ top: 18, bottom: 18 })
              .textAlign(TextAlign.Center)
              .backgroundColor($r('app.color.glass_chip'))
              .backgroundBlurStyle(BlurStyle.Thin)
              .border({ width: 1, color: $r('app.color.glass_border') })
              .borderRadius(16)
          } else {
            Column({ space: 10 }) {
              ForEach(this.otherUsers, (user: OtherUser) => {
                Column() {
                  Row() {
                    Column() {
                      Text(user.displayName)
                        .fontSize(15)
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.text_primary'))
                        .alignSelf(ItemAlign.Start)
                      Text(user.phoneNumber + ' · ' + user.schoolName)
                        .fontSize(12)
                        .fontColor($r('app.color.text_secondary'))
                        .margin({ top: 4 })
                        .alignSelf(ItemAlign.Start)
                      Text(I18n.t('account_face_device_meta', user.facePhotos.length, user.deviceModel))
                        .fontSize(11)
                        .fontColor($r('app.color.text_secondary'))
                        .margin({ top: 4 })
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .alignSelf(ItemAlign.Start)
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)

                    if (user.isObsoleteSession) {
                      Text(I18n.t('account_session_expired'))
                        .fontSize(11)
                        .fontColor('#B3261E')
                        .backgroundColor('rgba(255,235,235,0.78)')
                        .border({ width: 1, color: 'rgba(255,255,255,0.65)' })
                        .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                        .borderRadius(10)
                    }
                  }
                  .width('100%')

                  Row({ space: 6 }) {
                    Button(I18n.t('account_refresh_session'))
                      .layoutWeight(1)
                      .height(34)
                      .fontSize(11)
                      .padding({ left: 2, right: 2 })
                      .attributeModifier(glassSoftButton)
                      .enabled(!this.isSubmitting)
                      .onClick(() => {
                        this.refreshUser(user.phoneNumber);
                      })
                    Button(I18n.t('account_share_link'))
                      .layoutWeight(1)
                      .height(34)
                      .fontSize(11)
                      .padding({ left: 2, right: 2 })
                      .attributeModifier(glassSoftButton)
                      .onClick(() => {
                        this.toggleShareLink(user.phoneNumber);
                      })
                    Button(I18n.t('account_face_photo'))
                      .layoutWeight(1)
                      .height(34)
                      .fontSize(11)
                      .padding({ left: 2, right: 2 })
                      .attributeModifier(glassSoftButton)
                      .onClick(() => {
                        this.openFacePhotos('other:' + user.phoneNumber);
                      })
                    Button(I18n.t('action_delete'))
                      .layoutWeight(1)
                      .height(34)
                      .fontSize(11)
                      .padding({ left: 2, right: 2 })
                      .attributeModifier(glassDangerSoftButton)
                      .onClick(() => {
                        this.pendingDeletePhone = user.phoneNumber;
                      })
                  }
                  .width('100%')
                  .margin({ top: 10 })

                  if (this.sharePhone === user.phoneNumber && this.shareLink.length > 0) {
                    Column() {
                      Text(I18n.t('account_share_link_tip'))
                        .fontSize(12)
                        .fontColor($r('app.color.text_secondary'))
                        .alignSelf(ItemAlign.Start)
                      Text(this.shareLink)
                        .fontSize(11)
                        .fontColor($r('app.color.text_primary'))
                        .copyOption(CopyOptions.LocalDevice)
                        .margin({ top: 6 })
                        .alignSelf(ItemAlign.Start)
                      Button(I18n.t('account_copy_link'))
                        .height(32)
                        .fontSize(12)
                        .margin({ top: 8 })
                        .alignSelf(ItemAlign.Start)
                        .attributeModifier(glassSoftButton)
                        .onClick(() => {
                          this.copyShareLink();
                        })
                    }
                    .width('100%')
                    .padding(12)
                    .backgroundColor($r('app.color.glass_chip'))
                    .backgroundBlurStyle(BlurStyle.Thin)
                    .border({ width: 1, color: $r('app.color.glass_border') })
                    .borderRadius(16)
                    .margin({ top: 10 })
                    .alignItems(HorizontalAlign.Start)
                  }

                  if (this.pendingDeletePhone === user.phoneNumber) {
                    Row() {
                      Text(I18n.t('account_delete_confirm'))
                        .fontSize(13)
                        .fontColor($r('app.color.text_primary'))
                        .layoutWeight(1)
                      Button(I18n.t('action_cancel'))
                        .height(32)
                        .fontSize(12)
                        .attributeModifier(glassNeutralButton)
                        .onClick(() => {
                          this.pendingDeletePhone = '';
                        })
                      Button(I18n.t('action_confirm_delete'))
                        .height(32)
                        .fontSize(12)
                        .margin({ left: 8 })
                        .attributeModifier(glassDangerButton)
                        .onClick(() => {
                          this.deleteUser(user.phoneNumber);
                        })
                    }
                    .width('100%')
                    .margin({ top: 10 })
                  }
                }
                .width('100%')
                .padding(14)
                .attributeModifier(glassCardColumn)
                .alignItems(HorizontalAlign.Start)
              }, (user: OtherUser): string => user.phoneNumber + ':' + user.isObsoleteSession + ':' + user.facePhotos.length)
            }
            .width('100%')
          }

          Text(I18n.t('account_add_other'))
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .margin({ top: 20, bottom: 8 })
            .alignSelf(ItemAlign.Start)

          Row({ space: 8 }) {
            Button(I18n.t('account_add_password'))
              .layoutWeight(1)
              .height(40)
              .fontSize(12)
              .backgroundColor(this.isPasswordFormVisible ? '#1A73E8' : $r('app.color.glass_chip'))
              .fontColor(this.isPasswordFormVisible ? '#FFFFFF' : $r('app.color.primary'))
              .border({
                width: 1,
                color: this.isPasswordFormVisible ? 'rgba(255,255,255,0.55)' : $r('app.color.glass_border')
              })
              .borderRadius(14)
              .onClick(() => {
                this.isPasswordFormVisible = !this.isPasswordFormVisible;
                this.isLinkFormVisible = false;
              })
            Button(I18n.t('account_add_link'))
              .layoutWeight(1)
              .height(40)
              .fontSize(12)
              .backgroundColor(this.isLinkFormVisible ? '#1A73E8' : $r('app.color.glass_chip'))
              .fontColor(this.isLinkFormVisible ? '#FFFFFF' : $r('app.color.primary'))
              .border({
                width: 1,
                color: this.isLinkFormVisible ? 'rgba(255,255,255,0.55)' : $r('app.color.glass_border')
              })
              .borderRadius(14)
              .onClick(() => {
                this.isLinkFormVisible = !this.isLinkFormVisible;
                this.isPasswordFormVisible = false;
              })
            Button(I18n.t('account_add_scan'))
              .layoutWeight(1)
              .height(40)
              .fontSize(12)
              .attributeModifier(glassSoftButton)
              .enabled(!this.isSubmitting)
              .onClick(() => {
                this.scanShareLink();
              })
          }
          .width('100%')

          if (this.isPasswordFormVisible) {
            Column() {
              TextInput({ placeholder: I18n.t('account_phone_placeholder'), text: this.addPhone })
                .width('100%')
                .height(44)
                .attributeModifier(glassInput)
                .onChange((value: string) => {
                  this.addPhone = value;
                })
              TextInput({ placeholder: I18n.t('account_password_placeholder'), text: this.addPassword })
                .type(InputType.Password)
                .width('100%')
                .height(44)
                .margin({ top: 8 })
                .attributeModifier(glassInput)
                .onChange((value: string) => {
                  this.addPassword = value;
                })
              Button(this.isSubmitting ? I18n.t('account_adding') : I18n.t('account_add_btn'))
                .width('100%')
                .height(42)
                .fontSize(14)
                .margin({ top: 10 })
                .attributeModifier(glassPrimaryButton)
                .enabled(!this.isSubmitting)
                .onClick(() => {
                  this.addByPassword();
                })
            }
            .width('100%')
            .padding(14)
            .attributeModifier(glassCardColumn)
            .alignItems(HorizontalAlign.Start)
            .margin({ top: 12 })
          }

          if (this.isLinkFormVisible) {
            Column() {
              TextArea({ placeholder: I18n.t('account_link_placeholder'), text: this.addLink })
                .width('100%')
                .height(88)
                .attributeModifier(glassTextArea)
                .onChange((value: string) => {
                  this.addLink = value;
                })
              Button(this.isSubmitting ? I18n.t('account_adding') : I18n.t('account_add_link_btn'))
                .width('100%')
                .height(42)
                .fontSize(14)
                .margin({ top: 10 })
                .attributeModifier(glassPrimaryButton)
                .enabled(!this.isSubmitting)
                .onClick(() => {
                  this.addFromLink(this.addLink, false);
                })
            }
            .width('100%')
            .padding(14)
            .attributeModifier(glassCardColumn)
            .alignItems(HorizontalAlign.Start)
            .margin({ top: 12 })
          }

          Text(I18n.t('account_authorization_notice'))
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .lineHeight(18)
            .width('100%')
            .margin({ top: 14 })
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
    .title(I18n.t('page_account_manager'))
    .backgroundColor('rgba(255,255,255,0)')
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.refresh();
    })
  }
  private userInitial(name: string): string {
    if (name.length > 0) {
      return name.substring(0, 1);
    }
    return '?';
  }

  private refresh(): void {
    const state: AppState = AppState.getInstance();
    const self = state.getAccount();
    if (self !== null) {
      this.selfName = self.displayName;
      this.selfPhone = self.username;
      this.selfSchool = self.schoolName;
    }
    this.otherUsers = state.getOtherUsers();
  }

  private openFacePhotos(profileKey: string): void {
    if (this.pathStack !== null) {
      this.pathStack.pushPath({ name: 'FacePhotoManager', param: profileKey });
    }
  }

  private addByPassword(): void {
    if (this.isSubmitting) {
      return;
    }
    this.isSubmitting = true;
    this.errorMessage = '';
    this.noticeMessage = '';
    safeCallOutcome<OtherUser>(async (): Promise<OtherUser> => {
      const result: Result<OtherUser> = await AppState.getInstance().addOtherUserByPassword(this.addPhone, this.addPassword);
      requirePredictable(result.isSuccess && result.data !== null, result.error);
      return result.data as OtherUser;
    }).then((outcome: CallOutcome<OtherUser>) => {
      this.isSubmitting = false;
      if (!outcome.isSuccess || outcome.data === null) {
        this.errorMessage = outcome.error;
        return;
      }
      this.addPhone = '';
      this.addPassword = '';
      this.isPasswordFormVisible = false;
      this.refresh();
      this.noticeMessage = I18n.t('account_added_prefix', outcome.data.displayName);
    });
  }

  private addFromLink(raw: string, isFromQr: boolean): void {
    if (this.isSubmitting) {
      return;
    }
    this.isSubmitting = true;
    this.errorMessage = '';
    this.noticeMessage = '';
    safeCallOutcome<OtherUser>(async (): Promise<OtherUser> => {
      const result: Result<OtherUser> = await AppState.getInstance().addOtherUserFromShareLink(raw, isFromQr);
      requirePredictable(result.isSuccess && result.data !== null, result.error);
      return result.data as OtherUser;
    }).then((outcome: CallOutcome<OtherUser>) => {
      this.isSubmitting = false;
      if (!outcome.isSuccess || outcome.data === null) {
        this.errorMessage = outcome.error;
        return;
      }
      this.addLink = '';
      this.isLinkFormVisible = false;
      this.refresh();
      this.noticeMessage = I18n.t('account_added_prefix', outcome.data.displayName);
    });
  }

  private scanShareLink(): void {
    const context: common.Context = this.getUIContext().getHostContext() as common.Context;
    const options: scanBarcode.ScanOptions = {
      scanTypes: [scanCore.ScanType.QR_CODE],
      enableMultiMode: false,
      enableAlbum: true
    };
    safeCallOutcome<scanBarcode.ScanResult>(async (): Promise<scanBarcode.ScanResult> => {
      return await scanBarcode.startScanForResult(context, options);
    }).then((outcome: CallOutcome<scanBarcode.ScanResult>) => {
      if (!outcome.isSuccess) {
        this.errorMessage = I18n.t('account_scan_failed', outcome.error);
        return;
      }
      if (outcome.data !== null) {
        this.addFromLink(outcome.data.originalValue, true);
      }
    });
  }

  private refreshSelf(): void {
    if (this.isSubmitting) {
      return;
    }
    this.isSubmitting = true;
    this.errorMessage = '';
    this.noticeMessage = '';
    safeCallOutcome<Account>(async (): Promise<Account> => {
      const result: Result<Account> = await AppState.getInstance().refreshMainAccount();
      requirePredictable(result.isSuccess && result.data !== null, result.error);
      return result.data as Account;
    }).then((outcome: CallOutcome<Account>) => {
      this.isSubmitting = false;
      this.refresh();
      if (!outcome.isSuccess) {
        this.errorMessage = outcome.error;
        return;
      }
      this.noticeMessage = I18n.t('account_self_refreshed');
    });
  }

  private refreshUser(phoneNumber: string): void {
    if (this.isSubmitting) {
      return;
    }
    this.isSubmitting = true;
    this.errorMessage = '';
    this.noticeMessage = '';
    safeCallOutcome<OtherUser>(async (): Promise<OtherUser> => {
      const result: Result<OtherUser> = await AppState.getInstance().refreshOtherUser(phoneNumber);
      requirePredictable(result.isSuccess && result.data !== null, result.error);
      return result.data as OtherUser;
    }).then((outcome: CallOutcome<OtherUser>) => {
      this.isSubmitting = false;
      this.refresh();
      if (!outcome.isSuccess) {
        this.errorMessage = outcome.error;
        return;
      }
      this.noticeMessage = I18n.t('account_session_refreshed');
    });
  }

  private toggleShareLink(phoneNumber: string): void {
    if (this.sharePhone === phoneNumber) {
      this.sharePhone = '';
      this.shareLink = '';
      return;
    }
    this.errorMessage = '';
    const link: string = AppState.getInstance().buildShareLinkForUser(phoneNumber);
    if (link.length === 0) {
      this.errorMessage = I18n.t('account_share_generate_failed');
      return;
    }
    this.sharePhone = phoneNumber;
    this.shareLink = link;
  }

  private copyShareLink(): void {
    const link: string = this.shareLink;
    if (link.length === 0) {
      return;
    }
    safeCallOutcome<void>(async (): Promise<void> => {
      await pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, link));
    }).then((outcome: CallOutcome<void>) => {
      if (!outcome.isSuccess) {
        this.errorMessage = I18n.t('account_copy_failed', outcome.error);
        return;
      }
      this.noticeMessage = I18n.t('account_share_copied');
    });
  }

  private deleteUser(phoneNumber: string): void {
    AppState.getInstance().removeOtherUser(phoneNumber);
    this.pendingDeletePhone = '';
    if (this.sharePhone === phoneNumber) {
      this.sharePhone = '';
      this.shareLink = '';
    }
    this.refresh();
    this.noticeMessage = I18n.t('account_deleted');
  }
}