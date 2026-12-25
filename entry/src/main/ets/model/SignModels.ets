import { I18n } from '../common/I18n';

export enum SignActivityStatus {
  READY_TO_SIGN,
  ALREADY_SIGNED,
  EXPIRED
}

export enum SignType {
  UNKNOWN,
  PASSWORD,
  LOCATION,
  QRCODE,
  PHOTO,
  GESTURE
}

export function resolveSignType(otherId: string): SignType {
  if (otherId === '5') {
    return SignType.PASSWORD;
  }
  if (otherId === '4') {
    return SignType.LOCATION;
  }
  if (otherId === '2') {
    return SignType.QRCODE;
  }
  if (otherId === '0') {
    return SignType.PHOTO;
  }
  if (otherId === '3') {
    return SignType.GESTURE;
  }
  return SignType.UNKNOWN;
}

export function signTypeName(signType: SignType): string {
  if (signType === SignType.PASSWORD) {
    return I18n.t('sign_type_password');
  }
  if (signType === SignType.LOCATION) {
    return I18n.t('sign_type_location');
  }
  if (signType === SignType.QRCODE) {
    return I18n.t('sign_type_qrcode');
  }
  if (signType === SignType.PHOTO) {
    return I18n.t('sign_type_photo');
  }
  if (signType === SignType.GESTURE) {
    return I18n.t('sign_type_gesture');
  }
  return I18n.t('sign_type_unsupported');
}

export interface SignInfoData {
  ifNeedVCode: number;
  openCheckFaceFlag: number;
  ifopenAddress: number;
  signInId: number;
  signOutId: number;
  signOutPublishTimeStamp: number;
  locationLatitude: number;
  locationLongitude: number;
  locationRange: number;
  numberCount: number;
  ifphoto: number;
  ifrefreshewm: number;
  otherId?: string;
  starttime?: number;
  endTime?: number;
}

export interface LocationPoint {
  latitude: number;
  longitude: number;
  address: string;
}

export interface LocationCenter {
  latitude: number;
  longitude: number;
  range: number;
}

export interface QRCodeSignInfo {
  isPositionRequired: boolean;
  isRefresh: boolean;
}

export interface QRCodeParsed {
  aid: number | null;
  code: string;
  enc: string;
}

export interface CaptchaImageInfo {
  captchaKey: string;
  token: string;
  iv: string;
  shadeImage: string;
  cutoutImage: string;
}

export interface FormField {
  key: string;
  value: string;
}

export interface SignLoadResult {
  status: SignActivityStatus;
  isPositionRequired: boolean;
  isCaptchaRequired: boolean;
  isFaceRequired: boolean;
  passwordLength: number;
  gestureCode: string;
  locationCenter: LocationCenter;
  isPhotoRequired: boolean;
  qrCodeInfo: QRCodeSignInfo;
}

export interface FaceCheckCredential {
  faceEnc: string;
  faceCode: string;
}

export class WrongPositionError extends Error {
  readonly distance: number;
  readonly isAlreadyDisabled: boolean;

  constructor(distance: number, isAlreadyDisabled: boolean) {
    super(isAlreadyDisabled
      ? I18n.t('error_wrong_position_retry')
      : I18n.t('error_wrong_position_range', distance));
    this.name = 'WrongPositionError';
    this.distance = distance;
    this.isAlreadyDisabled = isAlreadyDisabled;
  }
}

export class FacePhotoBlockedError extends Error {
  constructor() {
    super(I18n.t('error_face_photo_blocked'));
    this.name = 'FacePhotoBlockedError';
  }
}

export class FaceRetryNeededError extends Error {
  readonly faceFailCode: string;

  constructor(faceFailCode: string) {
    super(I18n.t('error_face_retry_needed'));
    this.name = 'FaceRetryNeededError';
    this.faceFailCode = faceFailCode;
  }
}
