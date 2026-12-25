import { fileIo } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { MAX_FACE_PHOTOS, AppState } from '../common/AppState';
import { I18n } from '../common/I18n';
import { CallOutcome, requirePredictable, safeCallOutcome } from '../common/Result';
import { ErrorBanner } from '../components/CommonComponents';
import {
  glassCardColumn,
  glassDangerButton,
  glassNeutralButton,
  glassPrimaryButton,
  glassSmallRow,
  glassSoftButton
} from '../common/GlassTheme';
import { FacePhoto, SignAccountProfile } from '../model/Entities';
import { facePhotoUrl, fetchDefaultFaceObjectId, uploadFacePhoto } from '../network/FacePhotoService';

@Component
export struct FacePhotoManagerPage {
  @State profiles: SignAccountProfile[] = [];
  @State selectedKey: string = '';
  @State photos: FacePhoto[] = [];
  @State errorMessage: string = '';
  @State noticeMessage: string = '';
  @State isLoading: boolean = false;
  @State isConfirmingClear: boolean = false;
  private initialProfileKey: string = 'self';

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
            Text(I18n.t('face_select_account'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
              .margin({ bottom: 8 })
              .alignSelf(ItemAlign.Start)

            Scroll() {
              Row({ space: 8 }) {
                ForEach(this.profiles, (profile: SignAccountProfile) => {
                  Text((profile.isSelf ? I18n.t('account_self_prefix') : '') + profile.displayName)
                    .fontSize(13)
                    .fontColor(this.selectedKey === profile.key ? '#FFFFFF' : $r('app.color.text_primary'))
                    .backgroundColor(this.selectedKey === profile.key ? '#1A73E8' : $r('app.color.glass_chip'))
                    .border({
                      width: 1,
                      color: this.selectedKey === profile.key ? 'rgba(255,255,255,0.55)' : $r('app.color.glass_border')
                    })
                    .padding({ left: 14, right: 14, top: 8, bottom: 8 })
                    .borderRadius(18)
                    .onClick(() => {
                      this.selectProfile(profile.key);
                    })
                }, (profile: SignAccountProfile): string => profile.key)
              }
              .padding({ top: 2, bottom: 2 })
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .width('100%')
            .margin({ bottom: 12 })

            Row({ space: 10 }) {
              Button(I18n.t('face_upload_album'))
                .layoutWeight(1)
                .height(44)
                .fontSize(14)
                .attributeModifier(glassPrimaryButton)
                .enabled(!this.isLoading && this.selectedKey.length > 0 && this.photos.length < MAX_FACE_PHOTOS)
                .onClick(() => {
                  this.pickPhoto();
                })
              Button(I18n.t('face_use_default'))
                .layoutWeight(1)
                .height(44)
                .fontSize(14)
                .attributeModifier(glassSoftButton)
                .enabled(!this.isLoading && this.selectedKey.length > 0 && this.photos.length < MAX_FACE_PHOTOS)
                .onClick(() => {
                  this.addDefaultPhoto();
                })
            }
            .width('100%')
            .margin({ bottom: 8 })

            Text(I18n.t('face_limit_hint', MAX_FACE_PHOTOS))
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')
          }
          .width('100%')
          .padding(16)
          .attributeModifier(glassCardColumn)
          .alignItems(HorizontalAlign.Start)
          .margin({ bottom: 12 })

          if (this.isLoading) {
            LoadingProgress()
              .width(32)
              .height(32)
              .color($r('app.color.primary'))
              .margin({ top: 12, bottom: 12 })
              .alignSelf(ItemAlign.Center)
          }

          if (this.photos.length === 0 && !this.isLoading) {
            Text(I18n.t('face_no_photos'))
              .width('100%')
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
              .padding({ top: 24, bottom: 24 })
              .textAlign(TextAlign.Center)
              .backgroundColor($r('app.color.glass_chip'))
              .backgroundBlurStyle(BlurStyle.Thin)
              .border({ width: 1, color: $r('app.color.glass_border') })
              .borderRadius(16)
          } else {
            Column({ space: 10 }) {
              ForEach(this.photos, (photo: FacePhoto) => {
                Row() {
                  Image(facePhotoUrl(photo.objectId))
                    .width(64)
                    .height(64)
                    .objectFit(ImageFit.Cover)
                    .borderRadius(14)
                    .backgroundColor($r('app.color.glass_chip'))
                    .border({ width: 1, color: $r('app.color.glass_border') })
                  Column() {
                    Text(photo.objectId)
                      .fontSize(11)
                      .fontColor($r('app.color.text_primary'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(I18n.t('face_used_count', photo.useCount))
                      .fontSize(12)
                      .fontColor($r('app.color.text_secondary'))
                      .margin({ top: 4 })
                    if (photo.isFailureBefore) {
                      Text(I18n.t('face_failed_before'))
                        .fontSize(11)
                        .fontColor('#B3261E')
                        .margin({ top: 4 })
                    }
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)
                  .margin({ left: 10 })

                  Button(I18n.t('action_delete'))
                    .height(32)
                    .fontSize(12)
                    .padding({ left: 10, right: 10 })
                    .attributeModifier(glassSoftButton)
                    .onClick(() => {
                      this.deletePhoto(photo.objectId);
                    })
                }
                .width('100%')
                .padding(10)
                .attributeModifier(glassSmallRow)
              }, (photo: FacePhoto): string => photo.objectId)
            }
            .width('100%')

            if (this.photos.length > 0) {
              if (this.isConfirmingClear) {
                Row() {
                  Text(I18n.t('face_clear_confirm'))
                    .fontSize(13)
                    .fontColor($r('app.color.text_primary'))
                    .layoutWeight(1)
                  Button(I18n.t('action_cancel'))
                    .height(32)
                    .fontSize(12)
                    .attributeModifier(glassNeutralButton)
                    .onClick(() => {
                      this.isConfirmingClear = false;
                    })
                  Button(I18n.t('face_clear_all'))
                    .height(32)
                    .fontSize(12)
                    .margin({ left: 8 })
                    .attributeModifier(glassDangerButton)
                    .onClick(() => {
                      this.clearPhotos();
                    })
                }
                .width('100%')
                .margin({ top: 12 })
              } else {
                Button(I18n.t('face_clear_btn'))
                  .width('100%')
                  .height(44)
                  .fontSize(14)
                  .attributeModifier(glassDangerButton)
                  .margin({ top: 12 })
                  .onClick(() => {
                    this.isConfirmingClear = true;
                  })
              }
            }
          }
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
    .title(I18n.t('page_face_photos'))
    .backgroundColor('rgba(255,255,255,0)')
    .onReady((context: NavDestinationContext) => {
      const param: string = context.pathInfo.param as string;
      if (param !== undefined && param !== null && param.length > 0) {
        this.initialProfileKey = param;
      }
      this.loadProfiles();
    })
  }
  private loadProfiles(): void {
    const state: AppState = AppState.getInstance();
    const profiles: SignAccountProfile[] = state.getSignProfiles();
    this.profiles = profiles;
    let found: boolean = false;
    for (const profile of profiles) {
      if (profile.key === this.selectedKey) {
        found = true;
        break;
      }
    }
    if (!found) {
      let nextKey: string = profiles.length > 0 ? profiles[0].key : '';
      for (const profile of profiles) {
        if (profile.key === this.initialProfileKey) {
          nextKey = profile.key;
          break;
        }
      }
      this.selectedKey = nextKey;
    }
    this.refreshPhotos();
  }

  private selectProfile(key: string): void {
    if (this.isLoading) {
      return;
    }
    this.selectedKey = key;
    this.errorMessage = '';
    this.noticeMessage = '';
    this.isConfirmingClear = false;
    this.refreshPhotos();
  }

  private refreshPhotos(): void {
    if (this.selectedKey.length === 0) {
      this.photos = [];
      return;
    }
    this.photos = AppState.getInstance().getFacePhotos(this.selectedKey);
  }

  private getSelectedProfile(): SignAccountProfile | null {
    const state: AppState = AppState.getInstance();
    const profile: SignAccountProfile | null = state.getProfileByKey(this.selectedKey);
    if (profile === null) {
      this.errorMessage = I18n.t('face_not_found');
    }
    return profile;
  }

  private pickPhoto(): void {
    if (this.photos.length >= MAX_FACE_PHOTOS) {
      this.errorMessage = I18n.t('face_max_reached', MAX_FACE_PHOTOS);
      return;
    }
    safeCallOutcome<photoAccessHelper.PhotoSelectResult>(async (): Promise<photoAccessHelper.PhotoSelectResult> => {
      const picker: photoAccessHelper.PhotoViewPicker = new photoAccessHelper.PhotoViewPicker();
      const options: photoAccessHelper.PhotoSelectOptions = new photoAccessHelper.PhotoSelectOptions();
      options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      options.maxSelectNumber = 1;
      return await picker.select(options);
    }).then((pickOutcome: CallOutcome<photoAccessHelper.PhotoSelectResult>) => {
      if (!pickOutcome.isSuccess || pickOutcome.data === null) {
        if (!pickOutcome.isSuccess) {
          this.errorMessage = I18n.t('face_pick_failed', pickOutcome.error);
        }
        return;
      }
      const uris: string[] = pickOutcome.data.photoUris;
      if (uris.length === 0) {
        return;
      }
      this.uploadPhotoFromUri(uris[0]);
    });
  }

  private uploadPhotoFromUri(uri: string): void {
    const profile: SignAccountProfile | null = this.getSelectedProfile();
    if (profile === null) {
      return;
    }
    const targetProfile: SignAccountProfile = profile;
    this.isLoading = true;
    this.errorMessage = '';
    this.noticeMessage = '';
    safeCallOutcome<FacePhoto[]>(async (): Promise<FacePhoto[]> => {
      const bytes: Uint8Array = await this.compressPhoto(uri);
      const state: AppState = AppState.getInstance();
      const client = state.createClientForProfile(targetProfile);
      const uploaded = await uploadFacePhoto(client, targetProfile.account.puid, bytes);
      requirePredictable(uploaded.isSuccess && uploaded.data !== null,
        uploaded.error.length > 0 ? uploaded.error : I18n.t('face_upload_failed'));
      return state.addFacePhotos(targetProfile.key, [uploaded.data as string]);
    }).then((outcome: CallOutcome<FacePhoto[]>) => {
      this.isLoading = false;
      if (!outcome.isSuccess || outcome.data === null) {
        this.errorMessage = outcome.error;
        return;
      }
      this.photos = outcome.data;
      this.noticeMessage = I18n.t('face_added');
    });
  }

  private addDefaultPhoto(): void {
    if (this.photos.length >= MAX_FACE_PHOTOS) {
      this.errorMessage = I18n.t('face_max_reached', MAX_FACE_PHOTOS);
      return;
    }
    const profile: SignAccountProfile | null = this.getSelectedProfile();
    if (profile === null) {
      return;
    }
    const targetProfile: SignAccountProfile = profile;
    this.isLoading = true;
    this.errorMessage = '';
    this.noticeMessage = '';
    safeCallOutcome<FacePhoto[]>(async (): Promise<FacePhoto[]> => {
      const state: AppState = AppState.getInstance();
      const client = state.createClientForProfile(targetProfile);
      const result = await fetchDefaultFaceObjectId(client);
      requirePredictable(result.isSuccess && result.data !== null,
        result.error.length > 0 ? result.error : I18n.t('face_default_failed'));
      return state.addFacePhotos(targetProfile.key, [result.data as string]);
    }).then((outcome: CallOutcome<FacePhoto[]>) => {
      this.isLoading = false;
      if (!outcome.isSuccess || outcome.data === null) {
        this.errorMessage = outcome.error;
        return;
      }
      this.photos = outcome.data;
      this.noticeMessage = I18n.t('face_default_added');
    });
  }

  private deletePhoto(objectId: string): void {
    const state: AppState = AppState.getInstance();
    const kept: FacePhoto[] = [];
    for (const photo of this.photos) {
      if (photo.objectId !== objectId) {
        kept.push(photo);
      }
    }
    state.saveFacePhotos(this.selectedKey, kept);
    this.photos = kept;
    this.noticeMessage = I18n.t('face_deleted');
  }

  private clearPhotos(): void {
    if (this.selectedKey.length === 0) {
      return;
    }
    AppState.getInstance().saveFacePhotos(this.selectedKey, []);
    this.photos = [];
    this.isConfirmingClear = false;
    this.noticeMessage = I18n.t('face_cleared');
  }

  private async compressPhoto(uri: string): Promise<Uint8Array> {
    const file: fileIo.File = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
    const source: image.ImageSource = image.createImageSource(file.fd);
    const pixelMap: image.PixelMap = await source.createPixelMap();
    const packer: image.ImagePacker = image.createImagePacker();
    const packed: ArrayBuffer = await packer.packing(pixelMap, { format: 'image/jpeg', quality: 50 });
    fileIo.closeSync(file);
    return new Uint8Array(packed);
  }
}