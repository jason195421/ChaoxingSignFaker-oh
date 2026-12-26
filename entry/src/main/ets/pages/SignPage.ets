import { common } from '@kit.AbilityKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { AppState } from '../common/AppState';
import { compressImage } from '../common/ImageCompressor';
import { I18n } from '../common/I18n';
import { LocationPickerParam } from './LocationPickerPage';
import { ProfileFaceTracker } from '../common/ProfileFaceTracker';
import { CallOutcome, requirePredictable, runCatching, safeCallOutcome } from '../common/Result';
import { isScanCancelError, scanQrValue } from '../common/ScanHelper';
import { ErrorBanner } from '../components/CommonComponents';
import {
  glassCardColumn,
  glassInput,
  glassNeutralButton,
  glassPrimaryButton,
  glassSmallColumn,
  glassSoftButton
} from '../common/GlassTheme';
import {
  SignAccountProfile,
  SignActivity,
  SignPageParam
} from '../model/Entities';
import {
  CaptchaImageInfo,
  LocationPoint,
  QRCodeParsed,
  resolveSignType,
  SignActivityStatus,
  SignInfoData,
  SignType,
  signTypeName,
  WrongPositionError
} from '../model/SignModels';
import { fetchCaptchaImage, verifyCaptcha } from '../network/CaptchaService';
import { CaptchaPredictor } from '../network/CaptchaPredictor';
import {
  ChaoxingSigner,
  createSigner,
  GestureSigner,
  LocationSigner,
  PasswordSigner,
  PhotoSigner,
  QRCodeSigner
} from '../network/ChaoxingSigners';
import { HttpClient } from '../network/HttpClient';
import {
  buildSignOutRedirectInfo,
  fetchSignOutTargetActivity,
  SignOutRedirectInfo,
  SignOutState
} from '../network/SignOutHelper';

interface SignAccountOption {
  key: string;
  displayName: string;
  phoneNumber: string;
  schoolName: string;
  avatarUrl: string;
  isSelf: boolean;
  isCloneAccount: boolean;
  isSelected: boolean;
  isObsoleteSession: boolean;
}

interface SignResultItem {
  key: string;
  displayName: string;
  isSuccess: boolean;
  message: string;
  isCaptchaResolvedByModel: boolean;
}

const SIGN_REFERENCE_BACKGROUND: string = '#FFFBF7';
const SIGN_REFERENCE_PRIMARY: string = '#00796B';
const SIGN_REFERENCE_PRIMARY_DARK: string = '#005B53';
const SIGN_REFERENCE_MUTED: string = '#61736F';
const SIGN_REFERENCE_WARNING: string = '#FFC400';
const SIGN_REFERENCE_INFO: string = '#10AEC2';
const SIGN_REFERENCE_NAV_BACKGROUND: string = '#83EEDF';

@Component
export struct SignPage {
  onSelectTab: (index: number) => void = (_index: number): void => {};
  @State activity: SignActivity | null = null;
  @State signType: SignType = SignType.UNKNOWN;
  @State isLoading: boolean = true;
  @State errorMessage: string = '';
  @State noticeMessage: string = '';
  @State signSuccessMessage: string = '';
  @State activityStatus: SignActivityStatus = SignActivityStatus.READY_TO_SIGN;
  @State isSigning: boolean = false;
  @State isSigned: boolean = false;
  @State isCurrentAccountAlreadySigned: boolean = false;
  @State isSelectingOtherUsers: boolean = false;
  @State isOverrideSignedStatus: boolean = false;
  @State alreadySignedProfileKey: string = '';
  @State currentCloneProfile: SignAccountProfile | null = null;
  @State isPositionRequired: boolean = false;
  @State isCaptchaRequired: boolean = false;
  @State isFaceRequired: boolean = false;
  @State isRefreshQr: boolean = false;
  @State passwordLength: number = 4;
  @State signCodeInput: string = '';
  @State gestureCode: string = '';
  @State locationLatText: string = '';
  @State locationLngText: string = '';
  @State locationAddress: string = '';
  @State locationCenterLat: number = 0;
  @State locationCenterLng: number = 0;
  @State locationRange: number = 0;
  @State hasLocationCenter: boolean = false;
  @State qrRawInput: string = '';
  @State qrSummary: string = '';
  @State qrStatusText: string = '';
  @State isPhotoRequired: boolean = false;
  @State photoPreviewUri: string = '';
  @State photoName: string = '';
  @State captchaVisible: boolean = false;
  @State isCaptchaLoading: boolean = false;
  @State captchaInfo: CaptchaImageInfo | null = null;
  @State captchaError: string = '';
  @State captchaPercent: number = 0;
  @State captchaImageWidth: number = 300;
  @State isVerifyingCaptcha: boolean = false;
  @State isCaptchaResolvedByModel: boolean = false;
  @State accountOptions: SignAccountOption[] = [];
  @State primaryProfileKey: string = 'self';
  @State accountResults: SignResultItem[] = [];
  @State currentSigningLabel: string = '';
  @State currentSigningKey: string = '';
  @State facePhotoCount: number = 0;
  @State signOutState: SignOutState = SignOutState.COMMON;
  @State signOutTip: string = '';
  @State signOutButtonText: string = '';
  @State isSignOutActionEnabled: boolean = false;
  @State signOutTargetId: number = 0;
  @State isJumpingSignOut: boolean = false;
  private pathStack: NavPathStack | null = null;
  private loadSequence: number = 0;
  private signerInstance: ChaoxingSigner | null = null;
  private primaryProfile: SignAccountProfile | null = null;
  private parsedQr: QRCodeParsed | null = null;
  private isQrExpired: boolean | null = null;
  private photoBytes: Uint8Array | null = null;
  private captchaResolver: ((validate: string) => void) | null = null;
  private captchaClient: HttpClient | null = null;
  private captchaOrigin: string = 'https://mobilelearn.chaoxing.com/newsign/preSign';
  private readonly gridNumbers: number[] = [1, 2, 3, 4, 5, 6, 7, 8, 9];

  build() {
    NavDestination() {
      Stack() {
        Column() {
          Scroll() {
            Column() {
              if (this.currentCloneProfile !== null) {
                this.cloneSessionBanner()
              }

              if (this.isActivityLate()) {
                this.activityLateWarning()
              }

              if (this.isNoticeScreenVisible()) {
                this.notReadyNoticeContent()
              }

            if (this.isLoading) {
              Column() {
                LoadingProgress()
                  .width(36)
                  .height(36)
                  .color($r('app.color.primary'))
                Text(I18n.t('sign_loading'))
                  .fontSize(13)
                  .fontColor($r('app.color.text_secondary'))
                  .margin({ top: 8 })
              }
              .width('100%')
              .padding({ top: 48, bottom: 48 })
            }

            ErrorBanner({ message: this.errorMessage })

            if (this.noticeMessage.length > 0 && !this.isNoticeScreenVisible()) {
              Text(this.noticeMessage)
                .width('100%')
                .fontSize(14)
                .fontColor($r('app.color.warning'))
                .backgroundColor($r('app.color.card_orange'))
                .border({ width: 1, color: $r('app.color.glass_border') })
                .padding(12)
                .borderRadius(16)
                .margin({ bottom: 12 })
            }

            if (this.signSuccessMessage.length > 0 && !this.isNoticeScreenVisible()) {
              Text(this.signSuccessMessage)
                .width('100%')
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.success'))
                .backgroundColor($r('app.color.card_green'))
                .border({ width: 1, color: $r('app.color.glass_border') })
                .padding(14)
                .borderRadius(18)
                .margin({ bottom: 12 })
            }

            if (this.activity !== null && !this.isNoticeScreenVisible() && !this.isSelectingOtherUsers) {
              Column() {
                Text((this.activity as SignActivity).name)
                  .fontSize(18)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                  .alignSelf(ItemAlign.Start)
                Text((this.activity as SignActivity).courseName)
                  .fontSize(13)
                  .fontColor($r('app.color.text_secondary'))
                  .margin({ top: 6 })
                  .alignSelf(ItemAlign.Start)
                Text(signTypeName(this.signType))
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.primary'))
                  .backgroundColor($r('app.color.primary_soft'))
                  .border({ width: 1, color: $r('app.color.glass_border') })
                  .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                  .borderRadius(12)
                  .margin({ top: 10 })
                  .alignSelf(ItemAlign.Start)
              }
              .width('100%')
              .padding(16)
              .attributeModifier(glassCardColumn)
              .alignItems(HorizontalAlign.Start)
              .margin({ bottom: 12 })
            }

            if (this.signOutTip.length > 0 && !this.isNoticeScreenVisible()) {
              Column() {
                Text(I18n.t('sign_out_tip_title'))
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                  .alignSelf(ItemAlign.Start)
                Text(this.signOutTip)
                  .fontSize(13)
                  .fontColor($r('app.color.text_secondary'))
                  .lineHeight(20)
                  .margin({ top: 6 })
                  .alignSelf(ItemAlign.Start)
                if (this.signOutState !== SignOutState.COMMON && this.signOutButtonText.length > 0) {
                  Button(this.isJumpingSignOut ? I18n.t('sign_jumping') : this.signOutButtonText)
                    .width('100%')
                    .height(42)
                    .fontSize(14)
                    .margin({ top: 10 })
                    .attributeModifier(glassPrimaryButton)
                    .enabled(this.isSignOutActionEnabled && !this.isJumpingSignOut)
                    .onClick(() => {
                      this.jumpSignOut();
                    })
                }
              }
              .width('100%')
              .padding(16)
              .attributeModifier(glassCardColumn)
              .backgroundColor($r('app.color.card_yellow'))
              .alignItems(HorizontalAlign.Start)
              .margin({ bottom: 12 })
            }

            if (this.accountOptions.length > 0 && !this.isNoticeScreenVisible() && !this.isSelectingOtherUsers) {
              Column() {
                Row() {
                  Text(I18n.t('sign_accounts_title'))
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.text_primary'))
                    .layoutWeight(1)
                  Text(I18n.t('sign_accounts_selected', this.countSelectedAccounts(), this.accountOptions.length))
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary'))
                }
                .width('100%')
                Text(I18n.t('sign_accounts_hint'))
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary'))
                  .margin({ top: 4 })
                  .alignSelf(ItemAlign.Start)
                if (this.accountOptions.length > 1) {
                  Row({ space: 8 }) {
                    Button(I18n.t('sign_select_all'))
                      .height(32)
                      .fontSize(12)
                      .padding({ left: 12, right: 12 })
                      .attributeModifier(glassSoftButton)
                      .enabled(!this.isSigning && !this.isAllSelectableAccountsSelected())
                      .onClick(() => {
                        this.selectAllAccounts();
                      })
                    Button(I18n.t('sign_select_self'))
                      .height(32)
                      .fontSize(12)
                      .padding({ left: 12, right: 12 })
                      .attributeModifier(glassSoftButton)
                      .enabled(!this.isSigning)
                      .onClick(() => {
                        this.selectSelfAccount();
                      })
                    Button(I18n.t('sign_select_primary'))
                      .height(32)
                      .fontSize(12)
                      .padding({ left: 12, right: 12 })
                      .attributeModifier(glassSoftButton)
                      .enabled(!this.isSigning)
                      .onClick(() => {
                        this.selectPrimaryAccount();
                      })
                  }
                  .width('100%')
                  .margin({ top: 10 })
                }
                Scroll() {
                  Column({ space: 6 }) {
                    ForEach(this.accountOptions, (option: SignAccountOption) => {
                      Button({ type: ButtonType.Normal }) {
                        Row({ space: 10 }) {
                          Stack() {
                            Text(option.isSelected ? '✓' : '')
                              .fontSize(15)
                              .fontWeight(FontWeight.Bold)
                              .fontColor($r('app.color.on_primary'))
                          }
                          .width(24)
                          .height(24)
                          .backgroundColor(option.isSelected ? $r('app.color.primary') : Color.Transparent)
                          .border({ width: 1, color: option.isSelected ? $r('app.color.primary') : $r('app.color.outline') })
                          .borderRadius(12)

                          Stack() {
                            Text(option.displayName.length > 0 ? option.displayName.substring(0, 1) : '?')
                              .fontSize(15)
                              .fontWeight(FontWeight.Bold)
                              .fontColor($r('app.color.primary'))
                            if (option.avatarUrl.length > 0) {
                              Image(option.avatarUrl)
                                .width(40)
                                .height(40)
                                .objectFit(ImageFit.Cover)
                            }
                          }
                          .width(40)
                          .height(40)
                          .backgroundColor($r('app.color.primary_soft'))
                          .borderRadius(8)
                          .clip(true)

                          Column({ space: 2 }) {
                            Row({ space: 5 }) {
                              Text((option.isSelf ? I18n.t('sign_self_prefix') : '') + option.displayName)
                                .fontSize(14)
                                .fontWeight(FontWeight.Medium)
                                .fontColor($r('app.color.text_primary'))
                                .maxLines(1)
                                .textOverflow({ overflow: TextOverflow.Ellipsis })
                              if (option.isCloneAccount) {
                                Image($r('app.media.ic_square_stack_primary'))
                                  .width(14)
                                  .height(14)
                                  .accessibilityText($r('app.string.account_clone_active'))
                              }
                            }
                            .width('100%')
                            Text(option.phoneNumber + (option.schoolName.length > 0 ? ' · ' + option.schoolName : ''))
                              .fontSize(11)
                              .fontColor($r('app.color.text_secondary'))
                              .maxLines(1)
                              .textOverflow({ overflow: TextOverflow.Ellipsis })
                            if (this.isSigning && this.currentSigningKey === option.key) {
                              Text(I18n.t('sign_result_signing_account', option.displayName))
                                .fontSize(11)
                                .fontColor($r('app.color.primary'))
                                .maxLines(1)
                                .textOverflow({ overflow: TextOverflow.Ellipsis })
                            } else if (this.accountResultFor(option.key) !== null) {
                              Text(this.accountResultMessage(option.key))
                                .fontSize(11)
                                .fontColor(this.isAccountSuccessful(option.key) ? $r('app.color.success') : $r('app.color.danger'))
                                .maxLines(2)
                                .textOverflow({ overflow: TextOverflow.Ellipsis })
                              if (this.isCaptchaResolvedByModelFor(option.key)) {
                                Text(I18n.t('sign_result_captcha_auto_label'))
                                  .fontSize(10)
                                  .fontColor($r('app.color.primary'))
                              }
                            }
                            if (option.isObsoleteSession) {
                              Text(I18n.t('account_session_expired'))
                                .fontSize(10)
                                .fontColor($r('app.color.danger'))
                            }
                          }
                          .layoutWeight(1)
                          .alignItems(HorizontalAlign.Start)

                          if (this.isSigning && this.currentSigningKey === option.key) {
                            LoadingProgress()
                              .width(18)
                              .height(18)
                              .color($r('app.color.primary'))
                          } else if (this.accountResultFor(option.key) !== null) {
                            Text(this.isAccountSuccessful(option.key) ? '✓' : '!')
                              .fontSize(16)
                              .fontWeight(FontWeight.Bold)
                              .fontColor(this.isAccountSuccessful(option.key) ? $r('app.color.success') : $r('app.color.danger'))
                          }
                        }
                        .width('100%')
                      }
                      .width('100%')
                      .padding(10)
                      .backgroundColor(option.isSelected ? $r('app.color.primary_soft') : Color.Transparent)
                      .border({
                        width: 1,
                        color: option.isSelected ? $r('app.color.primary') : $r('app.color.glass_border')
                      })
                      .borderRadius(15)
                        .enabled(!this.isSigning && !this.isAccountSuccessful(option.key))
                        .onClick(() => {
                          this.toggleAccount(option.key);
                        })
                    }, (option: SignAccountOption): string => option.key + '_' + option.isSelected)
                  }
                }
                .scrollable(ScrollDirection.Vertical)
                .scrollBar(BarState.Off)
                .width('100%')
                .constraintSize({ maxHeight: 280 })
                .margin({ top: 10 })
              }
              .width('100%')
              .padding(16)
              .attributeModifier(glassCardColumn)
              .alignItems(HorizontalAlign.Start)
              .margin({ bottom: 12 })
            }

            if (this.isSelectingOtherUsers) {
              this.otherUserSelectorSection()
            }

            if (!this.isLoading && this.signerInstance !== null && this.signType !== SignType.UNKNOWN &&
              !this.isNoticeScreenVisible()) {
              if (this.isFaceRequired) {
                Text(this.facePhotoCount > 0
                  ? I18n.t('sign_face_hint_with_photos', this.facePhotoCount)
                  : I18n.t('sign_face_hint_default'))
                  .width('100%')
                  .fontSize(13)
                  .fontColor($r('app.color.primary'))
                  .backgroundColor($r('app.color.primary_soft'))
                  .border({ width: 1, color: $r('app.color.glass_border') })
                  .padding(12)
                  .borderRadius(16)
                  .margin({ bottom: 12 })
              }

              if (this.isCaptchaRequired) {
                Text(I18n.t('sign_captcha_hint'))
                  .width('100%')
                  .fontSize(13)
                  .fontColor($r('app.color.primary'))
                  .backgroundColor($r('app.color.primary_soft'))
                  .border({ width: 1, color: $r('app.color.glass_border') })
                  .padding(12)
                  .borderRadius(16)
                  .margin({ bottom: 12 })
              }

              this.typeSection()

              if (this.shouldShowLocationInputs() && (!this.isSelectingOtherUsers || !this.hasValidLocationInput())) {
                this.locationSection()
              }

              if (this.isSigning && this.currentSigningLabel.length > 0) {
                Text(this.currentSigningLabel)
                  .width('100%')
                  .fontSize(13)
                  .fontColor($r('app.color.primary'))
                  .margin({ bottom: 8 })
                  .alignSelf(ItemAlign.Start)
              }

              if ((this.activityStatus === SignActivityStatus.READY_TO_SIGN || this.isSelectingOtherUsers) &&
                (!this.isSigned || this.isSelectingOtherUsers)) {
                Button(this.isSigning ? I18n.t('sign_signing') :
                  (this.isSelectingOtherUsers ? I18n.t('sign_submit_other_user') : I18n.t('sign_submit')))
                  .width('100%')
                  .height(50)
                  .fontSize(16)
                  .margin({ top: 8 })
                  .attributeModifier(glassPrimaryButton)
                  .enabled(!this.isSigning)
                  .onClick(() => {
                    this.submitSign();
                  })
              }

              if (this.accountResults.length > 0) {
                Column() {
                  Text(I18n.t('sign_result_title'))
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.text_primary'))
                    .margin({ bottom: 8 })
                    .alignSelf(ItemAlign.Start)
                  ForEach(this.accountResults, (item: SignResultItem) => {
                    Row() {
                      Text(item.displayName)
                        .fontSize(13)
                        .fontColor($r('app.color.text_primary'))
                        .layoutWeight(1)
                      Text(item.message)
                        .fontSize(12)
                        .fontColor(item.isSuccess ? $r('app.color.success') : $r('app.color.danger'))
                        .textAlign(TextAlign.End)
                    }
                    .width('100%')
                    .padding({ top: 5, bottom: 5 })
                  }, (item: SignResultItem): string => item.key + '_' + (item.isSuccess ? '1' : '0') + '_' + item.message)
                  if (this.hasFailedResults() && !this.isSigning) {
                    Button(I18n.t('sign_retry_failed'))
                      .width('100%')
                      .height(40)
                      .fontSize(13)
                      .margin({ top: 10 })
                      .attributeModifier(glassSoftButton)
                      .onClick(() => {
                        this.retryFailedAccounts();
                      })
                  }
                }
                .width('100%')
                .padding(16)
                .attributeModifier(glassCardColumn)
                .alignItems(HorizontalAlign.Start)
                .margin({ top: 12 })
              }
            }
          }
          .width('100%')
          .padding({
            left: this.isReferenceSignFlow() ? 0 : 16,
            right: this.isReferenceSignFlow() ? 0 : 16,
            top: 12,
            bottom: 24
          })
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .layoutWeight(1)
        .backgroundColor(this.isReferenceSignFlow() ? SIGN_REFERENCE_BACKGROUND : $r('app.color.surface'))
        .align(Alignment.TopStart)

        if (this.isReferenceSignFlow()) {
          this.referenceBottomNavigation()
        }
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')

    if (this.captchaVisible) {
      this.captchaOverlay()
    }
    }
    .title(this.titleText())
    .hideTitleBar(this.isReferenceSignFlow())
    .backgroundColor('rgba(255,255,255,0)')
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      const param: SignPageParam = context.pathInfo.param as SignPageParam;
      if (param !== undefined && param.activity !== undefined) {
        const state: AppState = AppState.getInstance();
        const activeProfileKey: string = state.getCourseProfileKey();
        this.currentCloneProfile = activeProfileKey !== 'self' ? state.getProfileByKey(activeProfileKey) : null;
        this.activity = param.activity;
        this.signType = resolveSignType(param.activity.otherId);
        this.initAccountOptions(param.defaultProfileKey !== undefined ? param.defaultProfileKey : 'self');
        this.loadPrimarySigner(param.scannedValue);
      }
    })
  }

  @Builder
  typeSection() {
    if (this.signType === SignType.PASSWORD) {
      Column() {
        Text(I18n.t('sign_type_code_title'))
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .alignSelf(ItemAlign.Start)
        TextInput({ placeholder: I18n.t('sign_type_code_placeholder', this.passwordLength), text: this.signCodeInput })
          .type(InputType.Number)
          .maxLength(this.passwordLength)
          .width('100%')
          .height(46)
          .margin({ top: 8 })
          .attributeModifier(glassInput)
          .onChange((value: string) => {
            this.signCodeInput = value;
          })
      }
      .width('100%')
      .padding(16)
      .attributeModifier(glassCardColumn)
      .alignItems(HorizontalAlign.Start)
      .margin({ bottom: 12 })
    } else if (this.signType === SignType.GESTURE) {
      Column() {
        Text(I18n.t('sign_type_gesture_title'))
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .alignSelf(ItemAlign.Start)
        Text(this.gestureSequenceText())
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
          .margin({ top: 6 })
          .alignSelf(ItemAlign.Start)
        Grid() {
          ForEach(this.gridNumbers, (num: number) => {
            GridItem() {
              Column() {
                Text(this.gestureMarker(num))
                  .fontSize(12)
                  .fontColor($r('app.color.primary'))
                Text(num.toString())
                  .fontSize(20)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
              }
              .width('100%')
              .aspectRatio(1)
              .justifyContent(FlexAlign.Center)
              .backgroundColor($r('app.color.glass_chip'))
              .border({ width: 1, color: $r('app.color.glass_border') })
              .borderRadius(16)
            }
          }, (num: number): string => num.toString())
        }
        .columnsTemplate('1fr 1fr 1fr')
        .rowsGap(8)
        .columnsGap(8)
        .width('100%')
        .constraintSize({ maxWidth: 264 })
        .margin({ top: 12 })
      }
      .width('100%')
      .padding(16)
      .attributeModifier(glassCardColumn)
      .alignItems(HorizontalAlign.Start)
      .margin({ bottom: 12 })
    } else if (this.signType === SignType.LOCATION) {
      Column() {
        Text(I18n.t('sign_type_location_title'))
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .alignSelf(ItemAlign.Start)
        if (this.hasLocationCenter) {
          Text(I18n.t('sign_type_location_center', this.locationCenterLat.toFixed(6), this.locationCenterLng.toFixed(6)))
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
            .margin({ top: 6 })
            .alignSelf(ItemAlign.Start)
          Text(I18n.t('sign_type_location_range', this.locationRange))
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
            .margin({ top: 4 })
            .alignSelf(ItemAlign.Start)
        }
        Text(I18n.t('sign_type_location_confirm'))
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .margin({ top: 6 })
          .alignSelf(ItemAlign.Start)
      }
      .width('100%')
      .padding(16)
      .attributeModifier(glassCardColumn)
      .alignItems(HorizontalAlign.Start)
      .margin({ bottom: 12 })
    } else if (this.signType === SignType.QRCODE) {
      Column() {
        Text(I18n.t('sign_type_qr_title'))
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .alignSelf(ItemAlign.Start)
        if (this.isRefreshQr) {
          Text(I18n.t('sign_type_qr_refresh_hint'))
            .fontSize(12)
            .fontColor($r('app.color.warning'))
            .margin({ top: 6 })
            .alignSelf(ItemAlign.Start)
        }
        Button(I18n.t('sign_type_qr_scan'))
          .width('100%')
          .height(44)
          .fontSize(14)
          .margin({ top: 10 })
          .attributeModifier(glassPrimaryButton)
          .onClick(() => {
            this.scanQrCode();
          })
        TextInput({ placeholder: I18n.t('sign_type_qr_paste_placeholder'), text: this.qrRawInput })
          .width('100%')
          .height(46)
          .margin({ top: 10 })
          .attributeModifier(glassInput)
          .onChange((value: string) => {
            this.qrRawInput = value;
          })
        Button(I18n.t('sign_type_qr_parse'))
          .width('100%')
          .height(40)
          .fontSize(14)
          .margin({ top: 8 })
          .attributeModifier(glassSoftButton)
          .onClick(() => {
            this.parseQr(this.qrRawInput);
          })
        if (this.qrSummary.length > 0) {
          Text(this.qrSummary)
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .margin({ top: 8 })
            .alignSelf(ItemAlign.Start)
        }
        if (this.qrStatusText.length > 0) {
          Text(this.qrStatusText)
            .fontSize(13)
            .fontColor(this.isQrExpired === true ? $r('app.color.danger') : $r('app.color.success'))
            .margin({ top: 6 })
            .alignSelf(ItemAlign.Start)
        }
      }
      .width('100%')
      .padding(16)
      .attributeModifier(glassCardColumn)
      .alignItems(HorizontalAlign.Start)
      .margin({ bottom: 12 })
    } else if (this.signType === SignType.PHOTO) {
      Column() {
        Text(I18n.t('sign_type_photo_title'))
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .alignSelf(ItemAlign.Start)
        if (this.isPhotoRequired) {
          Text(I18n.t('sign_type_photo_pick_hint'))
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
            .margin({ top: 6 })
            .alignSelf(ItemAlign.Start)
          Button(I18n.t('sign_type_photo_pick'))
            .width('100%')
            .height(44)
            .fontSize(14)
            .margin({ top: 10 })
            .attributeModifier(glassPrimaryButton)
            .onClick(() => {
              this.pickPhoto();
            })
          if (this.photoName.length > 0) {
            Text(this.photoName)
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .margin({ top: 8 })
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .alignSelf(ItemAlign.Start)
          }
          if (this.photoPreviewUri.length > 0) {
            Image(this.photoPreviewUri)
              .width(140)
              .height(140)
              .objectFit(ImageFit.Cover)
              .border({ width: 1, color: $r('app.color.glass_border') })
              .borderRadius(18)
              .margin({ top: 8 })
          }
        } else {
          Text(I18n.t('sign_type_photo_not_required'))
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
            .margin({ top: 6 })
            .alignSelf(ItemAlign.Start)
        }
      }
      .width('100%')
      .padding(16)
      .attributeModifier(glassCardColumn)
      .alignItems(HorizontalAlign.Start)
      .margin({ bottom: 12 })
    }
  }

  @Builder
  locationSection() {
    Column() {
      Row() {
        Text(I18n.t('sign_location_title'))
          .layoutWeight(1)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        Button(I18n.t('sign_open_map'))
          .height(34)
          .fontSize(12)
          .padding({ left: 14, right: 14 })
          .attributeModifier(glassSoftButton)
          .onClick(() => {
            this.openLocationPicker();
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      Text(I18n.t('sign_lat'))
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))
        .margin({ top: 10 })
        .alignSelf(ItemAlign.Start)
      TextInput({ placeholder: I18n.t('sign_lat_placeholder'), text: this.locationLatText })
        .type(InputType.NUMBER_DECIMAL)
        .width('100%')
        .height(44)
        .margin({ top: 4 })
        .attributeModifier(glassInput)
        .onChange((value: string) => {
          this.locationLatText = value;
        })
      Text(I18n.t('sign_lng'))
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))
        .margin({ top: 8 })
        .alignSelf(ItemAlign.Start)
      TextInput({ placeholder: I18n.t('sign_lng_placeholder'), text: this.locationLngText })
        .type(InputType.NUMBER_DECIMAL)
        .width('100%')
        .height(44)
        .margin({ top: 4 })
        .attributeModifier(glassInput)
        .onChange((value: string) => {
          this.locationLngText = value;
        })
      Text(I18n.t('sign_address'))
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))
        .margin({ top: 8 })
        .alignSelf(ItemAlign.Start)
      TextInput({ placeholder: I18n.t('sign_address_placeholder'), text: this.locationAddress })
        .width('100%')
        .height(44)
        .margin({ top: 4 })
        .attributeModifier(glassInput)
        .onChange((value: string) => {
          this.locationAddress = value;
        })
    }
    .width('100%')
    .padding(16)
    .attributeModifier(glassCardColumn)
    .alignItems(HorizontalAlign.Start)
    .margin({ bottom: 12 })
  }

  @Builder
  captchaOverlay() {
    Column() {
      Column() {
        Text(I18n.t('sign_captcha_title'))
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Text(I18n.t('sign_captcha_drag'))
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
          .margin({ top: 6 })
        if (this.isCaptchaLoading) {
          LoadingProgress()
            .width(32)
            .height(32)
            .color($r('app.color.primary'))
            .margin({ top: 24, bottom: 24 })
        } else if (this.captchaInfo !== null) {
          Stack({ alignContent: Alignment.TopStart }) {
            Image((this.captchaInfo as CaptchaImageInfo).shadeImage)
              .width('100%')
              .height('100%')
              .objectFit(ImageFit.Cover)
            Image((this.captchaInfo as CaptchaImageInfo).cutoutImage)
              .width(this.captchaImageWidth * 0.175)
              .height('100%')
              .objectFit(ImageFit.Contain)
              .offset({
                x: this.captchaPercent / 100 * (this.captchaImageWidth - this.captchaImageWidth * 0.175),
                y: 0
              })
          }
          .width('100%')
          .constraintSize({ maxWidth: 300 })
          .aspectRatio(2)
          .margin({ top: 12 })
          .border({ width: 1, color: $r('app.color.glass_border') })
          .borderRadius(14)
          .clip(true)
          .onAreaChange((oldValue: Area, newValue: Area) => {
            const measuredWidth: number = Number(newValue.width);
            if (measuredWidth > 0) {
              this.captchaImageWidth = measuredWidth;
            }
          })
        }
        if (this.captchaError.length > 0) {
          Text(this.captchaError)
            .fontSize(12)
            .fontColor($r('app.color.danger'))
            .margin({ top: 8 })
        }
        Slider({ value: this.captchaPercent, min: 0, max: 100, step: 1 })
          .width('100%')
          .constraintSize({ maxWidth: 300 })
          .selectedColor($r('app.color.primary'))
          .trackColor($r('app.color.glass_border'))
          .blockColor($r('app.color.primary'))
          .margin({ top: 12 })
          .enabled(!this.isCaptchaLoading && !this.isVerifyingCaptcha && this.captchaInfo !== null)
          .onChange((value: number, mode: SliderChangeMode) => {
            if (this.isVerifyingCaptcha) {
              return;
            }
            this.captchaPercent = value;
            if (mode === SliderChangeMode.End) {
              this.submitCaptcha();
            }
          })
        Row({ space: 10 }) {
          Button(I18n.t('sign_captcha_refresh'))
            .layoutWeight(1)
            .height(38)
            .fontSize(13)
            .attributeModifier(glassSoftButton)
            .onClick(() => {
              if (!this.isCaptchaLoading && !this.isVerifyingCaptcha) {
                this.loadCaptchaImage();
              }
            })
          Button(I18n.t('sign_captcha_cancel'))
            .layoutWeight(1)
            .height(38)
            .fontSize(13)
            .attributeModifier(glassNeutralButton)
            .onClick(() => {
              this.closeCaptcha();
            })
        }
        .width('100%')
        .constraintSize({ maxWidth: 300 })
        .margin({ top: 12 })
      }
      .width('100%')
      .constraintSize({ maxWidth: 340 })
      .padding({ left: 18, right: 18, top: 20, bottom: 20 })
      .backgroundColor($r('app.color.card_background'))
      .border({ width: 1, color: $r('app.color.glass_border') })
      .borderRadius(24)
      .onClick(() => {
      })
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 16 })
    .backgroundColor($r('app.color.glass_overlay'))
    .justifyContent(FlexAlign.Center)
  }
  @Builder
  private cloneSessionBanner() {
    if (this.currentCloneProfile !== null) {
      Column() {
        Row({ space: 8 }) {
          Stack() {
            Image($r('app.media.ic_square_stack_primary'))
              .width(24)
              .height(24)
          }
          .width(32)
          .height(32)
          Stack() {
            Text((this.currentCloneProfile as SignAccountProfile).displayName.length > 0 ?
              (this.currentCloneProfile as SignAccountProfile).displayName.substring(0, 1) : '?')
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
            if ((this.currentCloneProfile as SignAccountProfile).account.avatarUrl.length > 0) {
              Image((this.currentCloneProfile as SignAccountProfile).account.avatarUrl)
                .width(32)
                .height(32)
                .objectFit(ImageFit.Cover)
            }
          }
          .width(32)
          .height(32)
          .backgroundColor(SIGN_REFERENCE_INFO)
          .borderRadius(5)
          .clip(true)
          Column({ space: 2 }) {
            Text(I18n.t('sign_clone_current_user'))
              .fontSize(13)
              .lineHeight(17)
              .fontColor(Color.Black)
              .maxLines(1)
            Row({ space: 4 }) {
              Text((this.currentCloneProfile as SignAccountProfile).displayName)
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor(SIGN_REFERENCE_PRIMARY)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text((this.currentCloneProfile as SignAccountProfile).account.schoolName.length > 0 ?
                `(${(this.currentCloneProfile as SignAccountProfile).account.schoolName})` : '')
                .fontSize(11)
                .fontColor(SIGN_REFERENCE_MUTED)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
          Button(I18n.t('account_clone_exit'))
            .height(36)
            .fontSize(12)
            .fontColor(Color.White)
            .backgroundColor(SIGN_REFERENCE_PRIMARY)
            .borderRadius(24)
            .padding({ left: 14, right: 14 })
            .onClick(() => {
              AppState.getInstance().endCloneSession();
              this.currentCloneProfile = null;
              this.isSelectingOtherUsers = false;
              this.primaryProfileKey = 'self';
              this.initAccountOptions('self');
              this.loadPrimarySigner();
            })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 9, bottom: 6 })
        Row()
          .width('100%')
          .height(1)
          .backgroundColor('#D7D2CF')
          .margin({ left: 12, right: 12 })
      }
      .width('100%')
      .backgroundColor(SIGN_REFERENCE_BACKGROUND)
    }
  }

  @Builder
  private activityLateWarning() {
    if (this.isActivityLate()) {
      Row({ space: 12 }) {
        Image($r('app.media.ic_clock_alert'))
          .width(40)
          .height(40)
        Text(I18n.t('sign_activity_late_warning', this.formatActivityTime((this.activity as SignActivity).endTime)))
          .fontSize(14)
          .lineHeight(20)
          .fontWeight(FontWeight.Medium)
          .fontColor(Color.Black)
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .backgroundColor(SIGN_REFERENCE_WARNING)
      .borderRadius(28)
      .margin({ left: 8, right: 8, top: 6, bottom: 8 })
    } else if (this.isActivityOlderThanSixHours()) {
      Row({ space: 12 }) {
        Image($r('app.media.ic_clock_fading'))
          .width(36)
          .height(36)
        Text(I18n.t('sign_activity_old_warning', this.formatActivityTime((this.activity as SignActivity).startTime)))
          .fontSize(13)
          .lineHeight(18)
          .fontWeight(FontWeight.Medium)
          .fontColor(Color.Black)
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .backgroundColor(SIGN_REFERENCE_WARNING)
      .borderRadius(28)
      .margin({ left: 8, right: 8, top: 6, bottom: 8 })
    }
  }

  @Builder
  private notReadyNoticeContent() {
    Column({ space: 12 }) {
      Image(this.activityStatus === SignActivityStatus.EXPIRED ?
        $r('app.media.ic_clipboard_x') : $r('app.media.ic_clipboard_check'))
        .width(84)
        .height(84)
      Text(this.activityStatus === SignActivityStatus.EXPIRED ?
        I18n.t('sign_activity_expired_message') : I18n.t('sign_activity_already_signed_message'))
        .width('100%')
        .fontSize(18)
        .lineHeight(26)
        .fontColor(Color.Black)
        .textAlign(TextAlign.Center)
      Button(this.activityStatus === SignActivityStatus.EXPIRED ?
        I18n.t('sign_expired_for_other_users') : I18n.t('sign_for_other_users'))
        .width('100%')
        .height(52)
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(Color.White)
        .backgroundColor(SIGN_REFERENCE_PRIMARY)
        .borderRadius(28)
        .margin({ top: 8 })
        .onClick(() => {
          this.enterOtherUserSelection();
        })
      Button(I18n.t('action_back'))
        .width('100%')
        .height(48)
        .fontSize(15)
        .fontColor(Color.Black)
        .backgroundColor(Color.Transparent)
        .border({ width: 1, color: '#C8C8C8' })
        .borderRadius(26)
        .onClick(() => {
          this.pathStack?.pop();
        })
      if (this.activityStatus === SignActivityStatus.EXPIRED) {
        Button(I18n.t('sign_activity_status_bug_expired'))
          .width('100%')
          .height(44)
          .fontSize(14)
          .fontColor(SIGN_REFERENCE_PRIMARY)
          .backgroundColor(Color.Transparent)
          .onClick(() => {
            this.isOverrideSignedStatus = true;
            this.isSelectingOtherUsers = false;
            this.loadPrimarySigner();
          })
      } else {
        Button(I18n.t('sign_activity_status_bug'))
          .width('100%')
          .height(44)
          .fontSize(14)
          .fontColor(SIGN_REFERENCE_PRIMARY)
          .backgroundColor(Color.Transparent)
          .onClick(() => {
            this.isOverrideSignedStatus = true;
            this.isSelectingOtherUsers = false;
            this.loadPrimarySigner();
          })
      }
    }
    .width('100%')
    .constraintSize({ minHeight: 500 })
    .padding({ left: 28, right: 28, top: 24, bottom: 24 })
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  private otherUserSelectorSection() {
    Column({ space: 8 }) {
      if (this.otherProfileCount() < 2) {
        Row({ space: 12 }) {
          Image($r('app.media.ic_lightbulb'))
            .width(42)
            .height(42)
          Text(I18n.t('sign_other_users_empty_hint'))
            .fontSize(14)
            .lineHeight(20)
            .fontWeight(FontWeight.Medium)
            .fontColor(Color.White)
            .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 14 })
        .backgroundColor(SIGN_REFERENCE_INFO)
        .borderRadius(26)
        .onClick(() => {
          this.openAccountManager();
        })
      }

      Text(I18n.t('sign_other_users_title'))
        .width('100%')
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.Black)
        .margin({ top: 12, bottom: 4 })

      Row({ space: 8 }) {
        Button({ type: ButtonType.Normal }) {
          Row({ space: 6 }) {
            Image($r('app.media.ic_list_checks_muted'))
              .width(18)
              .height(18)
            Text(I18n.t('sign_select_all'))
              .fontSize(13)
              .fontColor(Color.Black)
          }
        }
        .height(40)
        .backgroundColor(Color.Transparent)
        .border({ width: 1.5, color: '#888888' })
        .borderRadius(12)
        .onClick(() => {
          this.selectAllAccounts();
        })

        Button({ type: ButtonType.Normal }) {
          Row({ space: 6 }) {
            Image($r('app.media.ic_tag_plus_outline'))
              .width(18)
              .height(18)
            Text(I18n.t('sign_other_users_add_tags'))
              .fontSize(13)
              .fontColor(Color.Black)
          }
        }
        .height(40)
        .backgroundColor(Color.Transparent)
        .border({ width: 1.5, color: '#888888' })
        .borderRadius(12)
        .onClick(() => {
          this.openAccountManager();
        })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .margin({ bottom: 2 })

      ForEach(this.accountOptions, (option: SignAccountOption) => {
        Row({ space: 12 }) {
          Stack() {
            Text(option.isSelected ? '✓' : '')
              .fontSize(21)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
          }
          .width(28)
          .height(28)
          .backgroundColor(option.isSelected ? SIGN_REFERENCE_PRIMARY : Color.Transparent)
          .border({ width: 2, color: option.isSelected ? SIGN_REFERENCE_PRIMARY : '#555555' })
          .borderRadius(5)

          Stack() {
            Text(option.displayName.length > 0 ? option.displayName.substring(0, 1) : '?')
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)
            if (option.avatarUrl.length > 0) {
              Image(option.avatarUrl)
                .width(44)
                .height(44)
                .objectFit(ImageFit.Cover)
            }
          }
          .width(44)
          .height(44)
          .backgroundColor(SIGN_REFERENCE_INFO)
          .borderRadius(7)
          .clip(true)

          Column({ space: 2 }) {
            Row({ space: 4 }) {
              Text(option.isSelf ? I18n.t('sign_other_users_self') : option.displayName)
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor(Color.Black)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              if (option.isCloneAccount) {
                Image($r('app.media.ic_square_stack_primary'))
                  .width(16)
                  .height(16)
              }
            }
            Text(option.isSelf ? `${option.displayName} (${option.phoneNumber})` : option.phoneNumber)
              .fontSize(12)
              .fontColor(SIGN_REFERENCE_MUTED)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            if (this.isAccountSuccessful(option.key)) {
              Text(this.accountResultMessage(option.key))
                .fontSize(11)
                .fontColor(SIGN_REFERENCE_PRIMARY)
                .maxLines(1)
            } else if (option.isObsoleteSession) {
              Text(I18n.t('account_session_expired'))
                .fontSize(11)
                .fontColor($r('app.color.danger'))
                .maxLines(1)
            }
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .padding({ left: 2, right: 2, top: 7, bottom: 7 })
        .opacity(this.isAccountSuccessful(option.key) || option.isObsoleteSession ? 0.65 : 1)
        .onClick(() => {
          if (!this.isAccountSuccessful(option.key) && !option.isObsoleteSession && !this.isSigning) {
            this.toggleAccount(option.key);
          }
        })
      }, (option: SignAccountOption): string => `other_user_${option.key}_${option.isSelected}`)

      if (this.errorMessage.length > 0) {
        Text(this.errorMessage)
          .width('100%')
          .fontSize(13)
          .fontColor($r('app.color.danger'))
          .margin({ top: 4 })
      }
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 12, bottom: 12 })
  }

  @Builder
  private referenceBottomNavigation() {
    Row() {
      this.referenceNavigationItem(0, $r('app.media.ic_clipboard_pen_line'), $r('app.string.tab_sign'))
      this.referenceNavigationItem(1, $r('app.media.ic_users_round'), $r('app.string.tab_accounts'))
      this.referenceNavigationItem(2, $r('app.media.ic_settings'), $r('app.string.page_settings'))
    }
    .width('100%')
    .height(62)
    .backgroundColor(SIGN_REFERENCE_NAV_BACKGROUND)
  }

  @Builder
  private referenceNavigationItem(index: number, icon: Resource, label: Resource) {
    Column({ space: 1 }) {
      Image(icon)
        .width(28)
        .height(28)
        .opacity(index === 0 ? 1 : 0.62)
      if (index === 0) {
        Text(label)
          .fontSize(12)
          .fontColor(Color.Black)
          .maxLines(1)
      }
    }
    .width('33.3%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      if (index !== 0) {
        this.openAccountManager(index);
      }
    })
  }

  private isReferenceSignFlow(): boolean {
    return this.isNoticeScreenVisible() || this.isSelectingOtherUsers;
  }

  private isNoticeScreenVisible(): boolean {
    return this.activityStatus !== SignActivityStatus.READY_TO_SIGN && !this.isOverrideSignedStatus &&
      !this.isSelectingOtherUsers;
  }

  private isActivityLate(): boolean {
    const activity: SignActivity | null = this.activity;
    return activity !== null && activity.endTime > 0 && Date.now() > activity.endTime;
  }

  private isActivityOlderThanSixHours(): boolean {
    const activity: SignActivity | null = this.activity;
    return activity !== null && activity.startTime > 0 && Date.now() - activity.startTime > 6 * 60 * 60 * 1000;
  }

  private formatActivityTime(timestamp: number): string {
    const date: Date = new Date(timestamp);
    const month: number = date.getMonth() + 1;
    const day: number = date.getDate();
    const hour: number = date.getHours();
    const minute: number = date.getMinutes();
    const second: number = date.getSeconds();
    return `${date.getFullYear()}-${this.formatTwoDigits(month)}-${this.formatTwoDigits(day)} ` +
      `${this.formatTwoDigits(hour)}:${this.formatTwoDigits(minute)}:${this.formatTwoDigits(second)}`;
  }

  private formatTwoDigits(value: number): string {
    return value < 10 ? `0${value}` : value.toString();
  }

  private otherProfileCount(): number {
    let count: number = 0;
    for (const option of this.accountOptions) {
      if (!option.isSelf) {
        count++;
      }
    }
    return count;
  }

  private hasValidLocationInput(): boolean {
    const latitude: number = Number(this.locationLatText);
    const longitude: number = Number(this.locationLngText);
    return this.locationLatText.trim().length > 0 && this.locationLngText.trim().length > 0 &&
      !Number.isNaN(latitude) && !Number.isNaN(longitude) && latitude >= -90 && latitude <= 90 &&
      longitude >= -180 && longitude <= 180;
  }

  private enterOtherUserSelection(): void {
    const signedProfileKey: string = this.primaryProfileKey;
    const isAlreadySigned: boolean = this.activityStatus === SignActivityStatus.ALREADY_SIGNED;
    const signedOption: SignAccountOption | undefined = isAlreadySigned ? this.accountOptions.find(
      (option: SignAccountOption): boolean => option.key === signedProfileKey) : undefined;
    if (signedOption !== undefined && isAlreadySigned) {
      this.alreadySignedProfileKey = signedOption.key;
      this.accountResults = [this.buildResultItem(signedOption, true, I18n.t('sign_result_already'))];
    } else {
      this.alreadySignedProfileKey = '';
      this.accountResults = [];
    }
    this.isCurrentAccountAlreadySigned = isAlreadySigned;
    this.isSelectingOtherUsers = true;
    this.isOverrideSignedStatus = false;
    this.activityStatus = SignActivityStatus.READY_TO_SIGN;
    this.isSigned = false;
    this.errorMessage = '';
    this.noticeMessage = '';
    const next: SignAccountOption[] = this.accountOptions.map((option: SignAccountOption): SignAccountOption => {
      return {
        key: option.key,
        displayName: option.displayName,
        phoneNumber: option.phoneNumber,
        schoolName: option.schoolName,
        avatarUrl: option.avatarUrl,
        isSelf: option.isSelf,
        isCloneAccount: option.isCloneAccount,
        isSelected: (this.alreadySignedProfileKey.length === 0 || option.key !== this.alreadySignedProfileKey) &&
          !option.isObsoleteSession,
        isObsoleteSession: option.isObsoleteSession
      };
    });
    this.accountOptions = next;
    this.persistSelection(next);
    let firstSelectedKey: string = '';
    for (const option of next) {
      if (option.isSelected) {
        firstSelectedKey = option.key;
        break;
      }
    }
    if (firstSelectedKey.length > 0 && firstSelectedKey !== this.primaryProfileKey) {
      this.primaryProfileKey = firstSelectedKey;
      this.loadPrimarySigner();
    }
  }

  private openAccountManager(tabIndex: number = 1): void {
    this.pathStack?.pop();
    this.onSelectTab(tabIndex);
  }

  private titleText(): ResourceStr {
    if (this.signType !== SignType.UNKNOWN) {
      return signTypeName(this.signType);
    }
    return I18n.t('sign_title');
  }

  private shouldShowLocationInputs(): boolean {
    return this.signType === SignType.LOCATION || this.isPositionRequired;
  }

  private gestureSequenceText(): string {
    if (this.gestureCode.length === 0) {
      return I18n.t('sign_type_gesture_empty');
    }
    return this.gestureCode.split('').join(' → ');
  }

  private gestureMarker(num: number): string {
    const index: number = this.gestureCode.indexOf(num.toString());
    if (index >= 0) {
      return (index + 1).toString();
    }
    return '';
  }

  private initAccountOptions(defaultKey: string): void {
    const state: AppState = AppState.getInstance();
    const profiles: SignAccountProfile[] = state.getSignProfiles();
    const activeProfileKey: string = state.getCourseProfileKey();
    const orderedProfiles: SignAccountProfile[] = profiles.slice();
    if (activeProfileKey !== 'self') {
      let cloneIndex: number = -1;
      let selfIndex: number = -1;
      for (let i = 0; i < orderedProfiles.length; i++) {
        if (orderedProfiles[i].key === activeProfileKey) {
          cloneIndex = i;
        }
        if (orderedProfiles[i].key === 'self') {
          selfIndex = i;
        }
      }
      if (cloneIndex >= 0 && selfIndex >= 0 && cloneIndex !== selfIndex + 1) {
        const clonedProfile: SignAccountProfile = orderedProfiles.splice(cloneIndex, 1)[0];
        orderedProfiles.splice(selfIndex + 1, 0, clonedProfile);
      }
    }
    const savedKeys: string[] = state.getSelectedProfileKeys();
    let resolvedKey: string = defaultKey;
    let hasDefault: boolean = false;
    for (let i = 0; i < orderedProfiles.length; i++) {
      if (orderedProfiles[i].key === defaultKey) {
        hasDefault = true;
        break;
      }
    }
    if (!hasDefault && orderedProfiles.length > 0) {
      resolvedKey = orderedProfiles[0].key;
    }
    let hasSavedMatch: boolean = false;
    let isDefaultSaved: boolean = false;
    for (let i = 0; i < orderedProfiles.length; i++) {
      if (savedKeys.indexOf(orderedProfiles[i].key) >= 0) {
        hasSavedMatch = true;
        if (orderedProfiles[i].key === resolvedKey) {
          isDefaultSaved = true;
        }
      }
    }
    const options: SignAccountOption[] = [];
    for (let i = 0; i < orderedProfiles.length; i++) {
      const profile: SignAccountProfile = orderedProfiles[i];
      let isSelected: boolean = false;
      if (hasSavedMatch && isDefaultSaved) {
        isSelected = savedKeys.indexOf(profile.key) >= 0;
      } else {
        isSelected = profile.key === resolvedKey;
      }
      const option: SignAccountOption = {
        key: profile.key,
        displayName: profile.displayName,
        phoneNumber: profile.phoneNumber,
        schoolName: profile.account.schoolName,
        avatarUrl: profile.account.avatarUrl,
        isSelf: profile.isSelf,
        isCloneAccount: profile.key === activeProfileKey && activeProfileKey !== 'self',
        isSelected: isSelected,
        isObsoleteSession: profile.isObsoleteSession
      };
      options.push(option);
    }
    this.accountOptions = options;
    this.primaryProfileKey = resolvedKey;
    this.persistSelection(options);
  }

  private persistSelection(options: SignAccountOption[]): void {
    const keys: string[] = [];
    for (let i = 0; i < options.length; i++) {
      if (options[i].isSelected) {
        keys.push(options[i].key);
      }
    }
    AppState.getInstance().saveSelectedProfileKeys(keys);
  }

  private countSelectedAccounts(): number {
    let selectedCount: number = 0;
    for (const option of this.accountOptions) {
      if (option.isSelected) {
        selectedCount++;
      }
    }
    return selectedCount;
  }

  private selectAllAccounts(): void {
    const next: SignAccountOption[] = [];
    for (let i = 0; i < this.accountOptions.length; i++) {
      const option: SignAccountOption = this.accountOptions[i];
      const updated: SignAccountOption = {
        key: option.key,
        displayName: option.displayName,
        phoneNumber: option.phoneNumber,
        schoolName: option.schoolName,
        avatarUrl: option.avatarUrl,
        isSelf: option.isSelf,
        isCloneAccount: option.isCloneAccount,
        isSelected: this.isSelectingOtherUsers ? !this.isAccountSuccessful(option.key) :
          (option.isSelected || !this.isAccountSuccessful(option.key)),
        isObsoleteSession: option.isObsoleteSession
      };
      next.push(updated);
    }
    this.accountOptions = next;
    this.errorMessage = '';
    this.persistSelection(next);
  }

  private selectSelfAccount(): void {
    if (this.isAccountSuccessful('self')) {
      return;
    }
    let hasSelf: boolean = false;
    for (let i = 0; i < this.accountOptions.length; i++) {
      if (this.accountOptions[i].isSelf) {
        hasSelf = true;
        break;
      }
    }
    if (!hasSelf) {
      return;
    }
    const next: SignAccountOption[] = [];
    for (let i = 0; i < this.accountOptions.length; i++) {
      const option: SignAccountOption = this.accountOptions[i];
      const updated: SignAccountOption = {
        key: option.key,
        displayName: option.displayName,
        phoneNumber: option.phoneNumber,
        schoolName: option.schoolName,
        avatarUrl: option.avatarUrl,
        isSelf: option.isSelf,
        isCloneAccount: option.isCloneAccount,
        isSelected: option.isSelf,
        isObsoleteSession: option.isObsoleteSession
      };
      next.push(updated);
    }
    this.accountOptions = next;
    this.errorMessage = '';
    this.persistSelection(next);
    if (this.primaryProfileKey !== 'self') {
      this.primaryProfileKey = 'self';
      this.loadPrimarySigner();
    }
  }

  private selectPrimaryAccount(): void {
    const previousPrimaryKey: string = this.primaryProfileKey;
    let hasPrimary: boolean = false;
    for (const option of this.accountOptions) {
      if (option.key === this.primaryProfileKey && !this.isAccountSuccessful(option.key)) {
        hasPrimary = true;
        break;
      }
    }
    if (!hasPrimary) {
      for (const option of this.accountOptions) {
        if (!this.isAccountSuccessful(option.key)) {
          this.primaryProfileKey = option.key;
          hasPrimary = true;
          break;
        }
      }
    }
    if (!hasPrimary) {
      return;
    }
    const next: SignAccountOption[] = this.accountOptions.map((option: SignAccountOption): SignAccountOption => {
      return {
        key: option.key,
        displayName: option.displayName,
        phoneNumber: option.phoneNumber,
        schoolName: option.schoolName,
        avatarUrl: option.avatarUrl,
        isSelf: option.isSelf,
        isCloneAccount: option.isCloneAccount,
        isSelected: option.key === this.primaryProfileKey,
        isObsoleteSession: option.isObsoleteSession
      };
    });
    this.accountOptions = next;
    this.errorMessage = '';
    this.persistSelection(next);
    if (previousPrimaryKey !== this.primaryProfileKey) {
      this.loadPrimarySigner();
    }
  }

  private toggleAccount(key: string): void {
    let selectedCount: number = 0;
    let targetIsSelected: boolean = false;
    for (let i = 0; i < this.accountOptions.length; i++) {
      const option: SignAccountOption = this.accountOptions[i];
      if (option.isSelected) {
        selectedCount++;
      }
      if (option.key === key) {
        targetIsSelected = option.isSelected;
      }
    }
    if (this.isAccountSuccessful(key)) {
      return;
    }
    if (!this.isSelectingOtherUsers && targetIsSelected && selectedCount <= 1) {
      this.errorMessage = I18n.t('sign_need_one_account');
      return;
    }
    const next: SignAccountOption[] = [];
    let firstSelectedKey: string = '';
    for (let i = 0; i < this.accountOptions.length; i++) {
      const option: SignAccountOption = this.accountOptions[i];
      const isSelected: boolean = option.key === key ? !option.isSelected : option.isSelected;
      const updated: SignAccountOption = {
        key: option.key,
        displayName: option.displayName,
        phoneNumber: option.phoneNumber,
        schoolName: option.schoolName,
        avatarUrl: option.avatarUrl,
        isSelf: option.isSelf,
        isCloneAccount: option.isCloneAccount,
        isSelected: isSelected,
        isObsoleteSession: option.isObsoleteSession
      };
      next.push(updated);
      if (isSelected && firstSelectedKey.length === 0) {
        firstSelectedKey = option.key;
      }
    }
    this.accountOptions = next;
    this.errorMessage = '';
    this.persistSelection(next);
    if (this.primaryProfileKey === key && targetIsSelected) {
      this.primaryProfileKey = firstSelectedKey;
      this.loadPrimarySigner();
    }
  }

  private accountResultFor(key: string): SignResultItem | null {
    for (const result of this.accountResults) {
      if (result.key === key) {
        return result;
      }
    }
    return null;
  }

  private isAccountSuccessful(key: string): boolean {
    const result: SignResultItem | null = this.accountResultFor(key);
    return result !== null && result.isSuccess;
  }

  private accountResultMessage(key: string): string {
    const result: SignResultItem | null = this.accountResultFor(key);
    return result !== null ? result.message : '';
  }

  private isCaptchaResolvedByModelFor(key: string): boolean {
    const result: SignResultItem | null = this.accountResultFor(key);
    return result !== null && result.isCaptchaResolvedByModel;
  }

  private isAllSelectableAccountsSelected(): boolean {
    let hasSelectableAccount: boolean = false;
    for (const option of this.accountOptions) {
      if (!this.isAccountSuccessful(option.key)) {
        hasSelectableAccount = true;
        if (!option.isSelected) {
          return false;
        }
      }
    }
    return hasSelectableAccount;
  }

  private resetSignOutInfo(): void {
    this.signOutState = SignOutState.COMMON;
    this.signOutTip = '';
    this.signOutButtonText = '';
    this.isSignOutActionEnabled = false;
    this.signOutTargetId = 0;
  }

  private applySignOutInfo(info: SignOutRedirectInfo): void {
    this.signOutState = info.state;
    this.signOutTip = info.tip;
    this.signOutButtonText = info.buttonText;
    this.isSignOutActionEnabled = info.isActionEnabled;
    this.signOutTargetId = info.targetActiveId;
  }

  private isStaleSequence(seq: number): boolean {
    return seq !== this.loadSequence;
  }

  private loadPrimarySigner(scannedValue?: string): void {
    const seq: number = ++this.loadSequence;
    const retainedResults: SignResultItem[] = this.isSelectingOtherUsers && this.alreadySignedProfileKey.length > 0 ?
      this.accountResults.filter((item: SignResultItem): boolean => item.key === this.alreadySignedProfileKey && item.isSuccess) : [];
    this.isLoading = true;
    this.errorMessage = '';
    this.noticeMessage = '';
    this.signSuccessMessage = '';
    this.isSigned = false;
    this.isFaceRequired = false;
    this.isCaptchaRequired = false;
    this.isPositionRequired = false;
    this.isRefreshQr = false;
    this.isPhotoRequired = false;
    this.parsedQr = null;
    this.isQrExpired = null;
    this.qrSummary = '';
    this.qrStatusText = '';
    this.photoBytes = null;
    this.photoName = '';
    this.photoPreviewUri = '';
    this.accountResults = retainedResults;
    this.currentSigningLabel = '';
    this.currentSigningKey = '';
    this.facePhotoCount = 0;
    this.resetSignOutInfo();
    this.signerInstance = null;
    this.primaryProfile = null;
    const activity = this.activity;
    if (activity === null) {
      this.isLoading = false;
      return;
    }
    if (this.signType === SignType.UNKNOWN) {
      this.isLoading = false;
      this.errorMessage = I18n.t('sign_not_supported');
      return;
    }
    const state: AppState = AppState.getInstance();
    const profiles: SignAccountProfile[] = state.getSignProfiles();
    let profile: SignAccountProfile | null = state.getProfileByKey(this.primaryProfileKey);
    if (profile === null && profiles.length > 0) {
      profile = profiles[0];
      this.primaryProfileKey = profile.key;
    }
    if (profile === null) {
      this.isLoading = false;
      this.errorMessage = I18n.t('sign_login_or_add');
      return;
    }
    this.primaryProfile = profile;
    this.facePhotoCount = profile.facePhotos.length;
    const client: HttpClient = state.createClientForProfile(profile);
    const tracker: ProfileFaceTracker = new ProfileFaceTracker(profile.key);
    const signer: ChaoxingSigner | null = createSigner(
      this.signType, client, activity, profile.account, profile.deviceCode, tracker
    );
    if (signer === null) {
      this.isLoading = false;
      this.errorMessage = I18n.t('sign_not_supported');
      return;
    }
    this.signerInstance = signer;
    safeCallOutcome<void>(async (): Promise<void> => {
      await this.prepareSigner(signer, seq);
    }).then((outcome: CallOutcome<void>) => {
      if (this.isStaleSequence(seq)) {
        return;
      }
      this.isLoading = false;
      if (!outcome.isSuccess) {
        this.errorMessage = outcome.error;
      } else if (scannedValue && this.signType === SignType.QRCODE && this.activityStatus === SignActivityStatus.READY_TO_SIGN) {
        this.qrRawInput = scannedValue;
        this.parseQr(scannedValue);
      }
    });
  }

  private async refreshSignOutFromSigner(signer: ChaoxingSigner, isReload: boolean, seq: number): Promise<void> {
    const outcome: CallOutcome<SignInfoData> = await safeCallOutcome<SignInfoData>(async (): Promise<SignInfoData> => {
      if (isReload) {
        return await signer.reloadSignInfo();
      }
      return await signer.getSignInfo();
    });
    if (this.isStaleSequence(seq)) {
      return;
    }
    if (outcome.isSuccess && outcome.data !== null) {
      this.applySignOutInfo(buildSignOutRedirectInfo(outcome.data));
    }
  }

  private async prepareSigner(signer: ChaoxingSigner, seq: number): Promise<void> {
    const status: SignActivityStatus = await signer.prepare();
    if (this.isStaleSequence(seq)) {
      return;
    }
    this.activityStatus = this.isOverrideSignedStatus ? SignActivityStatus.READY_TO_SIGN : status;
    await this.refreshSignOutFromSigner(signer, false, seq);
    if (this.isStaleSequence(seq)) {
      return;
    }
    if (status !== SignActivityStatus.READY_TO_SIGN && !this.isOverrideSignedStatus) {
      if (status === SignActivityStatus.ALREADY_SIGNED) {
        this.isCurrentAccountAlreadySigned = true;
        this.noticeMessage = I18n.t('sign_completed_before');
        this.isSigned = true;
      } else {
        this.isCurrentAccountAlreadySigned = false;
        this.noticeMessage = I18n.t('sign_ended');
      }
      return;
    }
    this.isCurrentAccountAlreadySigned = false;
    this.isPositionRequired = signer.isPositionRequired();
    this.isCaptchaRequired = signer.isCaptchaRequired();
    this.isFaceRequired = signer.isFaceRequired();
    if (this.signType === SignType.PASSWORD) {
      const passwordLength: number = await (signer as PasswordSigner).getPasswordInfo();
      if (!this.isStaleSequence(seq)) {
        this.passwordLength = passwordLength;
      }
    } else if (this.signType === SignType.GESTURE) {
      const gestureCode: string = await (signer as GestureSigner).getGestureSignCode();
      if (!this.isStaleSequence(seq)) {
        this.gestureCode = gestureCode;
      }
    } else if (this.signType === SignType.LOCATION) {
      const center = await (signer as LocationSigner).getLocationCenter();
      if (this.isStaleSequence(seq)) {
        return;
      }
      this.locationCenterLat = center.latitude;
      this.locationCenterLng = center.longitude;
      this.locationRange = center.range;
      this.hasLocationCenter = true;
      this.locationLatText = center.latitude.toFixed(6);
      this.locationLngText = center.longitude.toFixed(6);
      this.locationAddress = I18n.t('sign_address_default');
    } else if (this.signType === SignType.QRCODE) {
      const qrInfo = await (signer as QRCodeSigner).getQRCodeSignInfo();
      if (this.isStaleSequence(seq)) {
        return;
      }
      if (qrInfo.isPositionRequired) {
        this.isPositionRequired = true;
      }
      this.isRefreshQr = qrInfo.isRefresh;
    } else if (this.signType === SignType.PHOTO) {
      this.isPhotoRequired = (signer as PhotoSigner).isPhotoRequired();
    }
  }

  private openLocationPicker(): void {
    if (this.pathStack === null) {
      return;
    }
    let latitude: number = this.hasLocationCenter ? this.locationCenterLat : 39.9042;
    let longitude: number = this.hasLocationCenter ? this.locationCenterLng : 116.4074;
    const inputLatitude: number = Number(this.locationLatText);
    const inputLongitude: number = Number(this.locationLngText);
    const hasValidInput: boolean = this.locationLatText.trim().length > 0 && this.locationLngText.trim().length > 0 &&
      !Number.isNaN(inputLatitude) && !Number.isNaN(inputLongitude) &&
      inputLatitude >= -90 && inputLatitude <= 90 && inputLongitude >= -180 && inputLongitude <= 180;
    if (hasValidInput) {
      latitude = inputLatitude;
      longitude = inputLongitude;
    }
    const param: LocationPickerParam = {
      initialLatitude: latitude,
      initialLongitude: longitude,
      initialAddress: this.locationAddress,
      isTeacherLocationAvailable: this.hasLocationCenter && this.locationRange > 0,
      teacherLatitude: this.locationCenterLat,
      teacherLongitude: this.locationCenterLng,
      teacherRange: this.locationRange,
      onConfirm: (point: LocationPoint): void => {
        this.locationLatText = point.latitude.toFixed(6);
        this.locationLngText = point.longitude.toFixed(6);
        this.locationAddress = point.address;
        this.errorMessage = '';
        this.noticeMessage = I18n.t('sign_map_select_done');
      }
    };
    this.pathStack.pushPath({ name: 'LocationPicker', param: param });
  }

  private parseCoordinate(text: string, emptyMessage: string, formatMessage: string): number {
    const trimmed: string = text.trim();
    requirePredictable(trimmed.length > 0, emptyMessage);
    const value: number = Number(trimmed);
    requirePredictable(!Number.isNaN(value), formatMessage);
    return value;
  }

  private requireLocationPoint(): LocationPoint {
    const latitude: number = this.parseCoordinate(this.locationLatText, I18n.t('sign_enter_lat'), I18n.t('sign_lat_format'));
    const longitude: number = this.parseCoordinate(this.locationLngText, I18n.t('sign_enter_lng'), I18n.t('sign_lng_format'));
    requirePredictable(latitude >= -90 && latitude <= 90, I18n.t('sign_lat_range'));
    requirePredictable(longitude >= -180 && longitude <= 180, I18n.t('sign_lng_range'));
    const address: string = this.locationAddress.trim().length > 0 ? this.locationAddress.trim() : I18n.t('sign_address_default');
    const point: LocationPoint = {
      latitude: latitude,
      longitude: longitude,
      address: address
    };
    return point;
  }

  private buildLocationPointIfRequired(): LocationPoint | null {
    if (this.shouldShowLocationInputs()) {
      return this.requireLocationPoint();
    }
    return null;
  }

  private validateInputs(): void {
    if (this.activity === null) {
      requirePredictable(false, I18n.t('sign_activity_invalid'));
    }
    if (this.signType === SignType.UNKNOWN) {
      requirePredictable(false, I18n.t('sign_not_supported'));
    }
    if (this.signType === SignType.PASSWORD) {
      requirePredictable(this.signCodeInput.trim().length > 0, I18n.t('sign_enter_code'));
    }
    if (this.signType === SignType.GESTURE) {
      requirePredictable(this.gestureCode.length > 0, I18n.t('sign_type_gesture_retry'));
    }
    if (this.signType === SignType.QRCODE) {
      requirePredictable(this.parsedQr !== null, I18n.t('sign_enter_qr'));
      requirePredictable(this.isQrExpired !== true, I18n.t('sign_qr_expired_rescan'));
    }
    if (this.signType === SignType.PHOTO) {
      const primarySigner = this.signerInstance;
      if (primarySigner !== null && (primarySigner as PhotoSigner).isPhotoRequired()) {
        requirePredictable(this.photoBytes !== null, I18n.t('sign_photo_select'));
      }
    }
    if (this.shouldShowLocationInputs()) {
      this.requireLocationPoint();
    }
  }

  private submitSign(): void {
    if (this.isSigning || this.isSigned) {
      return;
    }
    if (this.signerInstance === null) {
      this.errorMessage = I18n.t('sign_info_not_loaded');
      return;
    }
    const selectedOptions: SignAccountOption[] = this.collectSelectedOptions();
    if (selectedOptions.length === 0) {
      this.errorMessage = this.isSelectingOtherUsers ? I18n.t('sign_other_users_select_one') :
        I18n.t('sign_need_one_selected');
      return;
    }
    const validation = runCatching<void>(() => {
      this.validateInputs();
    });
    if (!validation.isSuccess) {
      this.errorMessage = validation.error;
      return;
    }
    this.performSignForOptions(selectedOptions, false);
  }

  private buildResultItem(option: SignAccountOption, isSuccess: boolean, message: string,
    isCaptchaResolvedByModel: boolean = false): SignResultItem {
    const item: SignResultItem = {
      key: option.key,
      displayName: option.displayName,
      isSuccess: isSuccess,
      message: message,
      isCaptchaResolvedByModel: isCaptchaResolvedByModel
    };
    return item;
  }

  private async executeAccountSign(signer: ChaoxingSigner, captchaValidate?: string, gestureCode?: string): Promise<CallOutcome<boolean>> {
    let outcome: CallOutcome<boolean> = await this.executeSign(signer, captchaValidate, gestureCode);
    if (!outcome.isSuccess && outcome.rawError instanceof WrongPositionError) {
      const positionError: WrongPositionError = outcome.rawError as WrongPositionError;
      if (!positionError.isAlreadyDisabled) {
        outcome = await this.executeSign(signer, captchaValidate, gestureCode);
      }
    }
    return outcome;
  }

  private async executeWithDeviceReset(signer: ChaoxingSigner, option: SignAccountOption, captchaValidate?: string, gestureCode?: string): Promise<CallOutcome<boolean>> {
    let outcome: CallOutcome<boolean> = await this.executeAccountSign(signer, captchaValidate, gestureCode);
    if (!outcome.isSuccess && outcome.error === I18n.t('error_same_device')) {
      const newCode: string = AppState.getInstance().resetProfileDeviceCode(option.key);
      if (newCode.length > 0) {
        signer.setDeviceCode(newCode);
        outcome = await this.executeAccountSign(signer, captchaValidate, gestureCode);
      }
    }
    return outcome;
  }

  private async signOneAccount(option: SignAccountOption): Promise<SignResultItem> {
    const state: AppState = AppState.getInstance();
    const profile: SignAccountProfile | null = state.getProfileByKey(option.key);
    if (profile === null) {
      return this.buildResultItem(option, false, I18n.t('sign_result_account_missing'));
    }
    const activity = this.activity;
    if (activity === null) {
      return this.buildResultItem(option, false, I18n.t('sign_activity_invalid'));
    }
    const client: HttpClient = state.createClientForProfile(profile);
    const tracker: ProfileFaceTracker = new ProfileFaceTracker(profile.key);
    const signer: ChaoxingSigner | null = createSigner(
      this.signType, client, activity, profile.account, profile.deviceCode, tracker
    );
    if (signer === null) {
      return this.buildResultItem(option, false, I18n.t('sign_not_supported'));
    }
    const prepareOutcome: CallOutcome<SignActivityStatus> = await safeCallOutcome<SignActivityStatus>(
      async (): Promise<SignActivityStatus> => {
        return await signer.prepare();
      }
    );
    if (!prepareOutcome.isSuccess || prepareOutcome.data === null) {
      return this.buildResultItem(option, false, prepareOutcome.error.length > 0 ? prepareOutcome.error : I18n.t('sign_result_prepare_failed'));
    }
    if (prepareOutcome.data === SignActivityStatus.ALREADY_SIGNED) {
      return this.buildResultItem(option, true, I18n.t('sign_result_already'));
    }
    if (prepareOutcome.data === SignActivityStatus.EXPIRED) {
      return this.buildResultItem(option, false, I18n.t('sign_ended'));
    }
    let accountGestureCode: string | undefined = undefined;
    if (this.signType === SignType.GESTURE) {
      const gestureOutcome: CallOutcome<string> = await safeCallOutcome<string>(async (): Promise<string> => {
        return await (signer as GestureSigner).getGestureSignCode();
      });
      if (!gestureOutcome.isSuccess || gestureOutcome.data === null || gestureOutcome.data.length === 0) {
        return this.buildResultItem(option, false, I18n.t('sign_type_gesture_retry'));
      }
      accountGestureCode = gestureOutcome.data;
    }
    let outcome: CallOutcome<boolean> = await this.executeWithDeviceReset(signer, option, undefined, accountGestureCode);
    if (!outcome.isSuccess) {
      return this.buildResultItem(option, false, outcome.error);
    }
    if (outcome.data === true) {
      const validate: string = await this.requestCaptcha(signer.client, signer.getOriginPreSignUrl());
      const isCaptchaResolvedByModel: boolean = this.isCaptchaResolvedByModel;
      if (validate.length === 0) {
        return this.buildResultItem(option, false, I18n.t('sign_result_captcha_incomplete'));
      }
      outcome = await this.executeWithDeviceReset(signer, option, validate, accountGestureCode);
      if (!outcome.isSuccess) {
        return this.buildResultItem(option, false, outcome.error);
      }
      if (outcome.data === true) {
        return this.buildResultItem(option, false, I18n.t('sign_result_captcha_failed'));
      }
    }
    return this.buildResultItem(option, true, I18n.t('sign_result_success'), this.isCaptchaResolvedByModel);
  }

  private collectSelectedOptions(): SignAccountOption[] {
    const selectedOptions: SignAccountOption[] = [];
    for (let i = 0; i < this.accountOptions.length; i++) {
      if (this.accountOptions[i].isSelected && !this.isAccountSuccessful(this.accountOptions[i].key)) {
        selectedOptions.push(this.accountOptions[i]);
      }
    }
    return selectedOptions;
  }

  private hasFailedResults(): boolean {
    for (let i = 0; i < this.accountResults.length; i++) {
      if (!this.accountResults[i].isSuccess) {
        return true;
      }
    }
    return false;
  }

  private getSuccessCount(): number {
    let count: number = 0;
    for (let i = 0; i < this.accountResults.length; i++) {
      if (this.accountResults[i].isSuccess) {
        count++;
      }
    }
    return count;
  }

  private retryFailedAccounts(): void {
    if (this.isSigning) {
      return;
    }
    const failedKeys: string[] = [];
    for (let i = 0; i < this.accountResults.length; i++) {
      if (!this.accountResults[i].isSuccess) {
        failedKeys.push(this.accountResults[i].key);
      }
    }
    const selectedOptions: SignAccountOption[] = this.collectSelectedOptions();
    const targets: SignAccountOption[] = [];
    for (let i = 0; i < selectedOptions.length; i++) {
      if (failedKeys.indexOf(selectedOptions[i].key) >= 0) {
        targets.push(selectedOptions[i]);
      }
    }
    if (targets.length === 0) {
      return;
    }
    this.performSignForOptions(targets, true);
  }

  private updateSignSummary(): void {
    const results: SignResultItem[] = this.accountResults;
    let successCount: number = 0;
    let failedCount: number = 0;
    for (let i = 0; i < results.length; i++) {
      if (results[i].isSuccess) {
        successCount++;
      } else {
        failedCount++;
      }
    }
    this.signSuccessMessage = '';
    this.noticeMessage = '';
    this.errorMessage = '';
    if (results.length === 0) {
      this.isSigned = false;
      return;
    }
    if (failedCount === 0) {
      this.isSigned = !this.isSelectingOtherUsers;
      this.signSuccessMessage = results.length > 1
        ? I18n.t('sign_result_success_multi', results.length)
        : I18n.t('sign_result_success');
      return;
    }
    this.isSigned = false;
    if (successCount > 0) {
      this.noticeMessage = I18n.t('sign_result_partial', successCount, failedCount);
      this.errorMessage = I18n.t('sign_result_failed_some', failedCount);
    } else if (results.length === 1) {
      this.errorMessage = results[0].message;
    } else {
      this.errorMessage = I18n.t('sign_result_all_failed');
    }
  }

  private async performSignForOptions(targetOptions: SignAccountOption[], isRetry: boolean): Promise<void> {
    if (targetOptions.length === 0) {
      return;
    }
    this.isSigning = true;
    this.errorMessage = '';
    this.noticeMessage = '';
    this.signSuccessMessage = '';
    if (!isRetry) {
      this.accountResults = [];
    }
    const results: SignResultItem[] = this.accountResults.slice();
    for (let i = 0; i < targetOptions.length; i++) {
      const option: SignAccountOption = targetOptions[i];
      this.currentSigningLabel = I18n.t('sign_result_signing_account', option.displayName);
      this.currentSigningKey = option.key;
      const result: SignResultItem = await this.signOneAccount(option);
      if (result.isSuccess) {
        AppState.getInstance().recordSuccessfulSign(this.signType, option.key !== 'self');
      }
      let existingIndex: number = -1;
      for (let j = 0; j < results.length; j++) {
        if (results[j].key === option.key) {
          existingIndex = j;
          break;
        }
      }
      if (existingIndex >= 0) {
        results[existingIndex] = result;
      } else {
        results.push(result);
      }
      this.accountResults = results.slice();
    }
    this.isSigning = false;
    this.currentSigningLabel = '';
    this.currentSigningKey = '';
    this.updateSignSummary();
    if (this.getSuccessCount() > 0) {
      const primarySigner: ChaoxingSigner | null = this.signerInstance;
      if (primarySigner !== null) {
        const targetSigner: ChaoxingSigner = primarySigner;
        safeCallOutcome<SignInfoData>(async (): Promise<SignInfoData> => {
          return await targetSigner.reloadSignInfo();
        }).then((outcome: CallOutcome<SignInfoData>) => {
          if (outcome.isSuccess && outcome.data !== null) {
            this.applySignOutInfo(buildSignOutRedirectInfo(outcome.data));
          }
        });
      }
    }
  }

  private async executeSign(signer: ChaoxingSigner, captchaValidate?: string, gestureCodeOverride?: string): Promise<CallOutcome<boolean>> {
    return await safeCallOutcome<boolean>(async (): Promise<boolean> => {
      if (this.signType === SignType.PASSWORD) {
        const code: string = this.signCodeInput.trim();
        requirePredictable(code.length > 0, I18n.t('sign_enter_code'));
        const location: LocationPoint | null = this.buildLocationPointIfRequired();
        await (signer as PasswordSigner).checkSignCode(code);
        return await (signer as PasswordSigner).sign(code, location, captchaValidate);
      }
      if (this.signType === SignType.GESTURE) {
        const gestureCode: string = gestureCodeOverride !== undefined ? gestureCodeOverride : this.gestureCode;
        requirePredictable(gestureCode.length > 0, I18n.t('sign_type_gesture_retry'));
        const location: LocationPoint | null = this.buildLocationPointIfRequired();
        await (signer as GestureSigner).checkSignGesture(gestureCode);
        return await (signer as GestureSigner).sign(gestureCode, location, captchaValidate);
      }
      if (this.signType === SignType.LOCATION) {
        const location: LocationPoint = this.requireLocationPoint();
        return await (signer as LocationSigner).sign(location, captchaValidate);
      }
      if (this.signType === SignType.QRCODE) {
        requirePredictable(this.parsedQr !== null, I18n.t('sign_enter_qr'));
        requirePredictable(this.isQrExpired !== true, I18n.t('sign_qr_expired_rescan'));
        const location: LocationPoint | null = this.buildLocationPointIfRequired();
        return await (signer as QRCodeSigner).sign(this.parsedQr as QRCodeParsed, location, captchaValidate);
      }
      if (this.signType === SignType.PHOTO) {
        const photoSigner: PhotoSigner = signer as PhotoSigner;
        if (photoSigner.isPhotoRequired()) {
          requirePredictable(this.photoBytes !== null, I18n.t('sign_photo_select'));
          const objectId: string = await photoSigner.uploadImage(this.photoBytes as Uint8Array);
          return await photoSigner.signByImage(objectId, captchaValidate);
        }
        return await photoSigner.signByClick(captchaValidate);
      }
      requirePredictable(false, I18n.t('sign_not_supported'));
      return false;
    });
  }

  private jumpSignOut(): void {
    if (this.isJumpingSignOut || this.signOutTargetId <= 0) {
      return;
    }
    const signer: ChaoxingSigner | null = this.signerInstance;
    const activity: SignActivity | null = this.activity;
    if (signer === null || activity === null) {
      this.errorMessage = I18n.t('sign_info_not_loaded');
      return;
    }
    this.isJumpingSignOut = true;
    this.errorMessage = '';
    fetchSignOutTargetActivity(signer.client, activity, this.signOutTargetId).then((outcome) => {
      this.isJumpingSignOut = false;
      if (!outcome.isSuccess || outcome.data === null) {
        this.errorMessage = outcome.error.length > 0 ? outcome.error : I18n.t('error_redirect_failed');
        return;
      }
      if (this.pathStack === null) {
        return;
      }
      const param: SignPageParam = {
        activity: outcome.data,
        defaultProfileKey: this.primaryProfileKey
      };
      this.pathStack.pushPath({ name: 'SignPage', param: param });
    });
  }

  private scanQrCode(): void {
    const context: common.Context = this.getUIContext().getHostContext() as common.Context;
    scanQrValue(context).then((outcome: CallOutcome<string>) => {
      if (outcome.isSuccess && outcome.data !== null) {
        this.qrRawInput = outcome.data;
        this.parseQr(outcome.data);
      } else if (!outcome.isSuccess && !isScanCancelError(outcome.rawError)) {
        this.errorMessage = I18n.t('sign_scan_failed', outcome.error);
      }
    });
  }

  private parseQr(raw: string): void {
    const trimmed: string = raw.trim();
    if (trimmed.length === 0) {
      this.errorMessage = I18n.t('error_qr_empty');
      return;
    }
    const signer = this.signerInstance;
    this.errorMessage = '';
    this.qrSummary = '';
    this.qrStatusText = '';
    this.parsedQr = null;
    this.isQrExpired = null;
    safeCallOutcome<boolean | null>(async (): Promise<boolean | null> => {
      const parsed: QRCodeParsed = QRCodeSigner.parseQRCode(trimmed);
      this.parsedQr = parsed;
      const aidText: string = parsed.aid !== null ? parsed.aid.toString() : '-';
      const encText: string = parsed.enc.length > 0 ? I18n.t('sign_qr_has_enc') : I18n.t('sign_qr_no_enc');
      this.qrSummary = I18n.t('sign_qr_summary', aidText, parsed.code, encText);
      if (signer === null || this.signType !== SignType.QRCODE) {
        return null;
      }
      return await (signer as QRCodeSigner).isQRCodeExpired(parsed);
    }).then((outcome: CallOutcome<boolean | null>) => {
      if (!outcome.isSuccess) {
        this.parsedQr = null;
        this.qrSummary = '';
        this.qrStatusText = '';
        this.errorMessage = outcome.error;
        return;
      }
      this.isQrExpired = outcome.data;
      if (outcome.data === true) {
        this.qrStatusText = I18n.t('sign_qr_expired_rescan');
      } else if (outcome.data === false) {
        this.qrStatusText = I18n.t('sign_qr_valid');
      } else {
        this.qrStatusText = I18n.t('sign_qr_unknown');
      }
    });
  }

  private pickPhoto(): void {
    safeCallOutcome<photoAccessHelper.PhotoSelectResult>(async (): Promise<photoAccessHelper.PhotoSelectResult> => {
      const picker: photoAccessHelper.PhotoViewPicker = new photoAccessHelper.PhotoViewPicker();
      const options: photoAccessHelper.PhotoSelectOptions = new photoAccessHelper.PhotoSelectOptions();
      options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      options.maxSelectNumber = 1;
      return await picker.select(options);
    }).then((pickOutcome: CallOutcome<photoAccessHelper.PhotoSelectResult>) => {
      if (!pickOutcome.isSuccess || pickOutcome.data === null) {
        if (!pickOutcome.isSuccess) {
          this.errorMessage = I18n.t('sign_photo_pick_failed', pickOutcome.error);
        }
        return;
      }
      const uris: string[] = pickOutcome.data.photoUris;
      if (uris.length === 0) {
        return;
      }
      this.loadPhoto(uris[0]);
    });
  }

  private loadPhoto(uri: string): void {
    safeCallOutcome<Uint8Array>(async (): Promise<Uint8Array> => {
      return await compressImage(uri);
    }).then((outcome: CallOutcome<Uint8Array>) => {
      if (!outcome.isSuccess || outcome.data === null) {
        this.errorMessage = I18n.t('sign_photo_read_failed', outcome.error);
        return;
      }
      this.photoBytes = outcome.data;
      this.photoPreviewUri = uri;
      this.photoName = uri.substring(uri.lastIndexOf('/') + 1);
      this.errorMessage = '';
    });
  }

  private requestCaptcha(client: HttpClient, origin: string): Promise<string> {
    return new Promise<string>((resolve: (validate: string) => void) => {
      this.captchaResolver = (validate: string): void => {
        this.captchaResolver = null;
        resolve(validate);
      };
      this.captchaClient = client;
      this.captchaOrigin = origin;
      this.captchaVisible = true;
      this.captchaPercent = 0;
      this.captchaError = '';
      this.captchaInfo = null;
      this.loadCaptchaImage();
    });
  }

  private closeCaptcha(): void {
    this.captchaVisible = false;
    this.isVerifyingCaptcha = false;
    const resolver = this.captchaResolver;
    this.captchaResolver = null;
    if (resolver !== null) {
      resolver('');
    }
  }

  private async loadCaptchaImage(): Promise<void> {
    this.isCaptchaLoading = true;
    this.captchaError = '';
    this.captchaPercent = 0;
    const client: HttpClient = this.captchaClient !== null ? this.captchaClient : AppState.getInstance().api.client;
    const origin: string = this.captchaOrigin;
    const result = await fetchCaptchaImage(client, origin);
    this.isCaptchaLoading = false;
    if (result.isSuccess && result.data !== null) {
      this.captchaInfo = result.data;
    } else if (!result.isSuccess) {
      this.captchaError = result.error;
    }
  }

  private async submitCaptcha(): Promise<void> {
    const info = this.captchaInfo;
    if (info === null || this.isVerifyingCaptcha) {
      return;
    }
    this.isVerifyingCaptcha = true;
    this.captchaError = '';
    const x: number = Math.max(0, Math.min(272, Math.round(this.captchaPercent / 100 * 280 - 8)));
    const client: HttpClient = this.captchaClient !== null ? this.captchaClient : AppState.getInstance().api.client;
    const origin: string = this.captchaOrigin;
    const result = await verifyCaptcha(client, info, x, origin);
    if (result.isSuccess && result.data !== null) {
      const validate: string = result.data;
      const resolver = this.captchaResolver;
      this.captchaResolver = null;
      this.captchaVisible = false;
      this.isVerifyingCaptcha = false;
      if (resolver !== null) {
        resolver(validate);
      }
      return;
    }
    const message: string = result.error.length > 0 ? result.error : I18n.t('error_captcha_retry');
    this.isVerifyingCaptcha = false;
    this.captchaPercent = 0;
    await this.loadCaptchaImage();
    this.captchaError = message;
  }
}
