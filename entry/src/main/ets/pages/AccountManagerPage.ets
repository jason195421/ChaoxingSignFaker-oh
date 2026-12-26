import { common } from '@kit.AbilityKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { image } from '@kit.ImageKit';
import { generateBarcode, scanBarcode, scanCore } from '@kit.ScanKit';
import { AppState } from '../common/AppState';
import { I18n } from '../common/I18n';
import { CallOutcome, requirePredictable, Result, safeCallOutcome } from '../common/Result';
import { isScanCancelError } from '../common/ScanHelper';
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
  @State deviceCode: string = '';
  @State isDeviceCodeTipHidden: boolean = false;
  @State otherUsers: OtherUser[] = [];
  @State errorMessage: string = '';
  @State noticeMessage: string = '';
  @State isSubmitting: boolean = false;
  @State addMode: number = 0;
  @State addPhone: string = '';
  @State addPassword: string = '';
  @State addLink: string = '';
  @State pendingDeletePhone: string = '';
  @State sharePhone: string = '';
  @State shareLink: string = '';
  @State qrPixelMap: image.PixelMap | null = null;
  @State qrError: string = '';
  @State isQrGenerating: boolean = false;
  @State cloneProfileKey: string = '';
  onOpenFacePhotos: (key: string) => void = () => {};
  onCloneUser: () => void = () => {};

  build() {
    Scroll() {
      Column() {
        this.AccountSummary()
        ErrorBanner({ message: this.errorMessage })
        if (this.noticeMessage.length > 0) {
          Text(this.noticeMessage)
            .width('100%')
            .fontSize(13)
            .fontColor($r('app.color.success'))
            .backgroundColor($r('app.color.card_green'))
            .padding(12)
            .borderRadius(14)
            .margin({ bottom: 8 })
        }

        this.AddMethods()
        this.AddedUsers()

        Row({ space: 8 }) {
          Image($r('app.media.ic_info'))
            .width(20)
            .height(20)
            .fillColor($r('app.color.text_secondary'))
          Text($r('app.string.account_authorization_notice'))
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .lineHeight(18)
            .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: 8, right: 8, top: 8 })
      }
      .width('100%')
      .padding({ left: 8, right: 8, top: 8, bottom: 24 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_background'))
    .align(Alignment.TopStart)
    .onVisibleAreaChange([0.0, 1.0], (isVisible: boolean, currentRatio: number) => {
      if (isVisible && currentRatio > 0.0) {
        this.refresh();
        this.generateQrCode(false);
      } else if (currentRatio === 0.0) {
        this.clearTransientState();
      }
    })
  }

  private clearTransientState(): void {
    this.addMode = 0;
    this.addPhone = '';
    this.addPassword = '';
    this.addLink = '';
    this.sharePhone = '';
    this.shareLink = '';
    this.pendingDeletePhone = '';
    this.qrPixelMap = null;
  }

  @Builder
  private AccountSummary() {
    Stack() {
      if (this.qrPixelMap !== null) {
        Image(this.qrPixelMap)
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Contain)
          .interpolation(ImageInterpolation.None)
      } else if (this.isQrGenerating) {
        LoadingProgress()
          .width(36)
          .height(36)
          .color($r('app.color.primary'))
      } else if (this.qrError.length > 0) {
        Text(this.qrError)
          .fontSize(12)
          .fontColor($r('app.color.danger'))
          .textAlign(TextAlign.Center)
      }
    }
    .width(226)
    .constraintSize({ maxWidth: '100%' })
    .aspectRatio(1)
    .padding(7)
    .backgroundColor(this.qrPixelMap !== null ? Color.White : $r('app.color.page_background'))
    .border({ width: 2, color: $r('app.color.primary') })
    .borderRadius(9)

    Text($r('app.string.account_qr_guide'))
      .fontSize(12)
      .fontColor($r('app.color.text_secondary'))
      .lineHeight(16)
      .textAlign(TextAlign.Center)
      .constraintSize({ maxWidth: 288 })
      .margin({ top: 4, bottom: 6 })

    Text(this.selfName + ' · ' + this.selfPhone + (this.selfSchool.length > 0 ? ' · ' + this.selfSchool : ''))
      .fontSize(14)
      .fontWeight(FontWeight.Medium)
      .fontColor($r('app.color.text_primary'))
      .textAlign(TextAlign.Center)
    if (!this.isDeviceCodeTipHidden) {
      Text(I18n.t('account_device_tip', this.deviceCode))
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))
        .textAlign(TextAlign.Center)
        .margin({ top: 2, bottom: 8 })
    }

    Row({ space: 9 }) {
      Image($r('app.media.ic_triangle_alert'))
        .width(40)
        .height(40)
        .fillColor(Color.Black)
      Text($r('app.string.account_qr_warning'))
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor(Color.Black)
        .lineHeight(18)
        .layoutWeight(1)
    }
    .width('100%')
    .padding({ left: 18, right: 10, top: 12, bottom: 12 })
    .backgroundColor($r('app.color.recent_activity'))
    .borderRadius(18)

    Row({ space: 1 }) {
      Button($r('app.string.account_manage_face'), { type: ButtonType.Normal })
        .layoutWeight(1)
        .height(44)
        .padding({ left: 6, right: 6 })
        .fontSize(14)
        .fontColor($r('app.color.on_primary'))
        .backgroundColor($r('app.color.primary'))
        .onClick(() => {
          this.onOpenFacePhotos('self');
        })
      Button({ type: ButtonType.Normal }) {
        Row({ space: 6 }) {
          Image($r('app.media.ic_refresh_rounded'))
            .width(20)
            .height(20)
            .fillColor($r('app.color.on_primary'))
          Text($r('app.string.account_refresh_self'))
            .maxFontSize(14)
            .minFontSize(10)
            .maxLines(1)
            .fontColor($r('app.color.on_primary'))
            .flexShrink(1)
        }
      }
      .layoutWeight(1)
      .height(44)
      .padding({ left: 6, right: 6 })
      .backgroundColor($r('app.color.primary'))
      .enabled(!this.isSubmitting)
      .onClick(() => {
        this.refreshSelf();
      })
    }
    .width('100%')
    .margin({ top: 8, bottom: 8 })
    .borderRadius(22)
    .clip(true)
  }

  @Builder
  private MethodItem(mode: number, icon: Resource, label: Resource) {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 4 }) {
        Image(icon)
          .width(22)
          .height(22)
          .fillColor($r('app.color.primary'))
        Text(label)
          .maxFontSize(14)
          .minFontSize(9)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .fontColor($r('app.color.text_primary'))
          .flexShrink(1)
      }
    }
    .layoutWeight(1)
    .height(42)
    .padding({ left: 4, right: 4 })
    .backgroundColor(this.addMode === mode ? $r('app.color.primary_soft') : $r('app.color.glass_chip'))
    .onClick(() => {
      this.addMode = mode;
    })
  }

  @Builder
  private AddMethods() {
    Row({ space: 1 }) {
      this.MethodItem(0, $r('app.media.ic_scan_qr_code'), $r('app.string.account_add_scan'))
      this.MethodItem(1, $r('app.media.ic_link'), $r('app.string.account_add_link'))
      this.MethodItem(2, $r('app.media.ic_user_lock'), $r('app.string.account_add_password'))
    }
    .width('100%')
    .backgroundColor($r('app.color.outline'))
    .border({ width: 1, color: $r('app.color.outline') })
    .borderRadius(22)
    .clip(true)
    .margin({ bottom: 8 })

    if (this.addMode === 0) {
      Button(I18n.t('account_add_scan'))
        .width('100%')
        .height(46)
        .fontSize(15)
        .attributeModifier(glassPrimaryButton)
        .enabled(!this.isSubmitting)
        .onClick(() => {
          this.scanShareLink();
        })
    }

    if (this.addMode === 2) {
      Column() {
        TextInput({ placeholder: I18n.t('account_phone_placeholder'), text: this.addPhone })
          .width('100%')
          .height(52)
          .attributeModifier(glassInput)
          .onChange((value: string) => {
            this.addPhone = value;
          })
        TextInput({ placeholder: I18n.t('account_password_placeholder'), text: this.addPassword })
          .type(InputType.Password)
          .width('100%')
          .height(52)
          .margin({ top: 8 })
          .attributeModifier(glassInput)
          .onChange((value: string) => {
            this.addPassword = value;
          })
        Button(this.isSubmitting ? I18n.t('account_adding') : I18n.t('account_add_btn'))
          .width('100%')
          .height(44)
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
    }

    if (this.addMode === 1) {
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
          .height(44)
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
    }
  }

  @Builder
  private AddedUsers() {
    Column() {
      Text($r('app.string.account_section_added'))
        .width('100%')
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.on_primary_soft'))
        .textAlign(TextAlign.Center)
        .padding(8)
        .backgroundColor($r('app.color.primary_soft'))
        .borderRadius(6)

      if (this.otherUsers.length === 0) {
        Text($r('app.string.account_no_other'))
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .padding(8)
          .textAlign(TextAlign.Center)
      } else {
        ForEach(this.otherUsers, (user: OtherUser, index: number) => {
          if (index > 0) {
            Divider().color($r('app.color.divider'))
          }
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
                  .fontColor($r('app.color.danger'))
                  .backgroundColor($r('app.color.danger_soft'))
                  .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                  .borderRadius(10)
              }
            }
            .width('100%')

            Row({ space: 6 }) {
              Button(I18n.t('account_refresh_session'))
                .layoutWeight(1)
                .height(38)
                .fontSize(11)
                .padding({ left: 2, right: 2 })
                .attributeModifier(glassSoftButton)
                .enabled(!this.isSubmitting)
                .onClick(() => {
                  this.refreshUser(user.phoneNumber);
                })
              Button(I18n.t('account_share_link'))
                .layoutWeight(1)
                .height(38)
                .fontSize(11)
                .padding({ left: 2, right: 2 })
                .attributeModifier(glassSoftButton)
                .onClick(() => {
                  this.toggleShareLink(user.phoneNumber);
                })
              Button(I18n.t('account_face_photo'))
                .layoutWeight(1)
                .height(38)
                .fontSize(11)
                .padding({ left: 2, right: 2 })
                .attributeModifier(glassSoftButton)
                .onClick(() => {
                  this.onOpenFacePhotos('other:' + user.phoneNumber);
                })
              Button(I18n.t('action_delete'))
                .layoutWeight(1)
                .height(38)
                .fontSize(11)
                .padding({ left: 2, right: 2 })
                .attributeModifier(glassDangerSoftButton)
                .onClick(() => {
                  this.pendingDeletePhone = user.phoneNumber;
                })
            }
            .width('100%')
            .margin({ top: 10 })

            Button({ type: ButtonType.Normal }) {
              Row({ space: 8 }) {
                Image($r('app.media.ic_square_stack'))
                  .width(20)
                  .height(20)
                  .fillColor($r('app.color.on_primary'))
                Text(this.cloneProfileKey === 'other:' + user.phoneNumber ?
                  I18n.t('account_clone_active') : I18n.t('account_clone_user'))
                  .fontSize(13)
                  .fontColor($r('app.color.on_primary'))
              }
              .justifyContent(FlexAlign.Center)
              .width('100%')
            }
            .width('100%')
            .height(38)
            .margin({ top: 8 })
            .backgroundColor($r('app.color.primary'))
            .borderRadius(14)
            .enabled(!this.isSubmitting && !user.isObsoleteSession)
            .onClick(() => {
              this.cloneUser(user.phoneNumber);
            })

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
              .borderRadius(14)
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
          .padding(10)
          .alignItems(HorizontalAlign.Start)
        }, (user: OtherUser, index: number): string =>
          index + ':' + user.phoneNumber + ':' + user.isObsoleteSession + ':' + user.facePhotos.length)
      }
    }
    .width('100%')
    .border({ width: 2, color: $r('app.color.primary') })
    .borderRadius(8)
    .margin({ top: 8 })
  }

  private refresh(): void {
    const state: AppState = AppState.getInstance();
    const self = state.getAccount();
    if (self !== null) {
      this.selfName = self.displayName;
      this.selfPhone = self.username;
      this.selfSchool = self.schoolName;
    }
    this.deviceCode = state.getDeviceCode();
    this.isDeviceCodeTipHidden = state.isDeviceCodeTipHidden();
    this.otherUsers = state.getOtherUsers();
    this.cloneProfileKey = state.getCourseProfileKey();
  }

  private cloneUser(phoneNumber: string): void {
    if (this.isSubmitting) {
      return;
    }
    this.isSubmitting = true;
    this.errorMessage = '';
    this.noticeMessage = '';
    safeCallOutcome<OtherUser>(async (): Promise<OtherUser> => {
      const state: AppState = AppState.getInstance();
      const refreshed: Result<OtherUser> = await state.refreshOtherUser(phoneNumber);
      requirePredictable(refreshed.isSuccess && refreshed.data !== null, refreshed.error);
      const cloned: Result<void> = state.startCloneSession(phoneNumber);
      requirePredictable(cloned.isSuccess, cloned.error);
      return refreshed.data as OtherUser;
    }).then((outcome: CallOutcome<OtherUser>) => {
      this.isSubmitting = false;
      if (!outcome.isSuccess || outcome.data === null) {
        this.errorMessage = outcome.error;
        this.refresh();
        return;
      }
      this.refresh();
      this.noticeMessage = I18n.t('account_clone_started', outcome.data.displayName);
      this.onCloneUser();
    });
  }

  private generateQrCode(isShortLink: boolean): void {
    if (this.isQrGenerating) {
      return;
    }
    const fullLink: string = AppState.getInstance().buildShareLinkForSelf();
    if (fullLink.length === 0) {
      this.qrPixelMap = null;
      this.qrError = I18n.t('account_qr_unavailable');
      return;
    }
    let content: string = fullLink;
    if (isShortLink) {
      content = this.removeFaceParam(fullLink);
    }
    this.isQrGenerating = true;
    this.qrError = '';
    safeCallOutcome<image.PixelMap>(async (): Promise<image.PixelMap> => {
      return await generateBarcode.createBarcode(content, {
        scanType: scanCore.ScanType.QR_CODE,
        width: 512,
        height: 512
      });
    }).then((outcome: CallOutcome<image.PixelMap>) => {
      this.isQrGenerating = false;
      if (!outcome.isSuccess || outcome.data === null) {
        if (!isShortLink && content.indexOf('&face=') >= 0) {
          this.generateQrCode(true);
          return;
        }
        this.qrPixelMap = null;
        this.qrError = I18n.t('account_qr_generate_failed', outcome.error);
        return;
      }
      this.qrPixelMap = outcome.data;
    });
  }

  private removeFaceParam(link: string): string {
    const faceIndex: number = link.indexOf('&face=');
    if (faceIndex < 0) {
      return link;
    }
    const nextIndex: number = link.indexOf('&', faceIndex + 6);
    if (nextIndex < 0) {
      return link.substring(0, faceIndex);
    }
    return link.substring(0, faceIndex) + link.substring(nextIndex);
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
      this.addMode = 0;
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
      this.addMode = 0;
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
        if (!isScanCancelError(outcome.rawError)) {
          this.errorMessage = I18n.t('account_scan_failed', outcome.error);
        }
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
