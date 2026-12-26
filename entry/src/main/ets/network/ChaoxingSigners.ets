import { http } from '@kit.NetworkKit';
import { HttpClient, MultipartFile, RawResponse } from './HttpClient';
import { Account, FacePhoto, SignActivity } from '../model/Entities';
import {
  FacePhotoBlockedError,
  FormField,
  LocationCenter,
  LocationPoint,
  QRCodeParsed,
  QRCodeSignInfo,
  SignActivityStatus,
  SignInfoData,
  WrongPositionError
} from '../model/SignModels';
import { ChaoxingPredictableException, requirePredictable, Result, runCatching, safeCallOutcome } from '../common/Result';
import { formatCoordinate, md5Hex, randomBetweenRange, randomUuid, rsaDecryptBase64 } from '../common/CryptoUtil';
import { I18n } from '../common/I18n';

const URL_PERSIGN_DATA_HOST: string = 'https://data-xxt.aichaoxing.com/newsign/preSign';
const URL_PERSIGN_ORIGIN: string = 'https://mobilelearn.chaoxing.com/newsign/preSign';
const URL_SIGN_INFO: string = 'https://mobilelearn.chaoxing.com/v2/apis/active/getPPTActiveInfo';
const URL_SIGN_NO_PARAMETER: string = 'https://mobilelearn.chaoxing.com/pptSign/stuSignajax';
const URL_CHECK_SIGN_CODE: string = 'https://mobilelearn.chaoxing.com/widget/sign/pcStuSignController/checkSignCode';
const URL_GESTURE_PRE_SIGN: string = 'https://mobilewx.chaoxing.com/widget/weixin/sign/stuSignController/preSign';
const URL_SIGN_DETAIL: string = 'https://mobilelearn.chaoxing.com/newsign/signDetail';
const URL_CLOUD_TOKEN: string = 'https://pan-yz.chaoxing.com/api/token/uservalid';
const URL_CLOUD_UPLOAD: string = 'https://pan-yz.chaoxing.com/upload?_from=mobilelearn&_token=';
const URL_CHECK_FACE_RESULT: string = 'https://mobilelearn.chaoxing.com/pptSign/check-face-result';
const URL_DEFAULT_FACE_PHOTO: string = 'https://mobilelearn.chaoxing.com/v2/apis/sign/collectionfilephotoEnc?DB_STRATEGY=DEFAULT';
const INITIAL_LOCATION_RANGE: number = 0.00005;
const TIGHTENED_LOCATION_RANGE: number = 0.00001;
const SIGNED_STATUSES: number[] = [1, 2, 3, 9];
const PRIMARY_ATTEND_PATTERN: RegExp = /"primaryAttend"\s*:\s*\{[^{}]*?"status"\s*:\s*(\d+)/;
const SIGN_STATUS_PATTERN: RegExp = /signstatus\s*=\s*(\d+)/;
const GESTURE_CODE_PATTERN: RegExp = /id="signCode"\s+value="([^"]+)"/;
const SIGNIN_QR_PREFIX: string = 'SIGNIN:';

interface RawSignInfoData {
  ifNeedVCode?: number | string;
  openCheckFaceFlag?: number | string;
  ifopenAddress?: number | string;
  signInId?: number | string;
  signOutId?: number | string;
  signOutPublishTimeStamp?: number | string;
  locationLatitude?: number | string;
  locationLongitude?: number | string;
  locationRange?: number | string;
  numberCount?: number | string;
  ifphoto?: number | string;
  ifrefreshewm?: number | string;
  otherId?: number | string;
  starttime?: number | string;
  endTime?: number | string;
}

interface FaceCheckResponse {
  code?: string;
  enc?: string;
  status?: number;
}

interface FaceDefaultPhotoData {
  oldObjectId?: string;
}

interface FaceDefaultPhotoResponse {
  data?: FaceDefaultPhotoData;
}

interface FaceClientIdentity {
  cid?: string;
  sc?: string;
}

export interface FacePhotoTracker {
  getPhotos(): FacePhoto[];
  recordResult(objectId: string, isSuccess: boolean): void;
}

interface SignInfoEnvelope {
  data: RawSignInfoData;
}

interface CheckSignCodeResponse {
  result: number;
}

interface QRCodeDetailResponse {
  isOver: number;
  signCode?: string;
}

interface CloudTokenResponse {
  _token: string;
}

interface CloudUploadResponse {
  objectId: string;
}

interface MockDataPayload {
  strategy: number;
  probability: number;
}

interface LocationPayload {
  result: number;
  latitude: number;
  longitude: number;
  address: string;
  mockData?: MockDataPayload;
}

interface RandomizedCoordinate {
  latitude: number;
  longitude: number;
  latitudeText: string;
  longitudeText: string;
}

function toNumber(value: number | string | undefined, fallback: number): number {
  if (value === undefined || value === null) {
    return fallback;
  }
  const parsed: number = Number(value);
  return Number.isNaN(parsed) ? fallback : parsed;
}

function safeDecode(value: string): string {
  const result: Result<string> = runCatching<string>((): string => decodeURIComponent(value));
  return result.isSuccess && result.data !== null ? result.data as string : value;
}

function parseQueryParams(query: string): Map<string, string> {
  const params: Map<string, string> = new Map<string, string>();
  if (query.length === 0) {
    return params;
  }
  const pairs: string[] = query.split('&');
  for (const pair of pairs) {
    const index: number = pair.indexOf('=');
    if (index <= 0) {
      continue;
    }
    const key: string = safeDecode(pair.substring(0, index)).trim().toLowerCase();
    const value: string = safeDecode(pair.substring(index + 1)).trim();
    if (key.length > 0) {
      params.set(key, value);
    }
  }
  return params;
}

function parseLongOrNull(value: string | undefined): number | null {
  if (value === undefined || value.length === 0) {
    return null;
  }
  const parsed: number = Number(value);
  if (Number.isNaN(parsed)) {
    return null;
  }
  return parsed;
}

export abstract class ChaoxingSigner {
  readonly client: HttpClient;
  readonly activity: SignActivity;
  readonly account: Account;
  protected deviceCode: string;
  protected signInfo: SignInfoData | null = null;
  protected signEnc2: string | null = null;
  protected isRandomizationTightened: boolean = false;
  protected facePhotoId: string | null = null;
  protected faceEnc: string | null = null;
  protected faceCode: string | null = null;
  protected faceFailCode: string | null = null;
  protected faceFailConfirmed: string = '0';
  private facePhotoTracker: FacePhotoTracker | null;

  constructor(
    client: HttpClient,
    activity: SignActivity,
    account: Account,
    deviceCode: string,
    facePhotoTracker?: FacePhotoTracker
  ) {
    this.client = client;
    this.activity = activity;
    this.account = account;
    this.deviceCode = deviceCode;
    this.facePhotoTracker = facePhotoTracker !== undefined ? facePhotoTracker : null;
  }

  setDeviceCode(deviceCode: string): void {
    this.deviceCode = deviceCode;
  }

  get activeId(): number {
    return this.activity.id;
  }

  getOriginPreSignUrl(): string {
    return URL_PERSIGN_ORIGIN;
  }

  async prepare(): Promise<SignActivityStatus> {
    const status: SignActivityStatus = await this.preSign();
    if (status === SignActivityStatus.READY_TO_SIGN) {
      await this.getSignInfo();
    }
    return status;
  }

  async getSignInfo(): Promise<SignInfoData> {
    if (this.signInfo !== null) {
      return this.signInfo;
    }
    const raw: Result<string> = await this.client.get(`${URL_SIGN_INFO}?activeId=${this.activeId}`);
    requirePredictable(raw.isSuccess && raw.data !== null, raw.error);
    const parsed = runCatching<SignInfoEnvelope>((): SignInfoEnvelope =>
      JSON.parse(raw.data as string) as SignInfoEnvelope);
    requirePredictable(parsed.isSuccess && parsed.data !== null, I18n.t('error_sign_info'));
    const envelope: SignInfoEnvelope = parsed.data as SignInfoEnvelope;
    requirePredictable(envelope.data !== undefined && envelope.data !== null, I18n.t('error_sign_info'));
    const data: RawSignInfoData = envelope.data;
    const info: SignInfoData = {
      ifNeedVCode: toNumber(data.ifNeedVCode, 0),
      openCheckFaceFlag: toNumber(data.openCheckFaceFlag, 0),
      ifopenAddress: toNumber(data.ifopenAddress, 0),
      signInId: toNumber(data.signInId, 0),
      signOutId: toNumber(data.signOutId, 0),
      signOutPublishTimeStamp: toNumber(data.signOutPublishTimeStamp, 0),
      locationLatitude: toNumber(data.locationLatitude, 0),
      locationLongitude: toNumber(data.locationLongitude, 0),
      locationRange: toNumber(data.locationRange, 0),
      numberCount: toNumber(data.numberCount, 0),
      ifphoto: toNumber(data.ifphoto, 0),
      ifrefreshewm: toNumber(data.ifrefreshewm, 0),
      otherId: data.otherId !== undefined && data.otherId !== null ? String(data.otherId) : '',
      starttime: toNumber(data.starttime, 0),
      endTime: toNumber(data.endTime, 0)
    };
    this.signInfo = info;
    return info;
  }

  async reloadSignInfo(): Promise<SignInfoData> {
    this.signInfo = null;
    return this.getSignInfo();
  }

  isPositionRequired(): boolean {
    return this.signInfo !== null && this.signInfo.ifopenAddress === 1;
  }

  isCaptchaRequired(): boolean {
    return this.signInfo !== null && this.signInfo.ifNeedVCode === 1;
  }

  isFaceRequired(): boolean {
    return this.signInfo !== null && this.signInfo.openCheckFaceFlag === 1;
  }

  private buildPreSignUrl(useDataHost: boolean): string {
    const baseUrl: string = useDataHost ? URL_PERSIGN_DATA_HOST : URL_PERSIGN_ORIGIN;
    return `${baseUrl}?courseId=${this.activity.courseId}&classId=${this.activity.classId}` +
      `&activePrimaryId=${this.activity.id}&general=1&sys=1&ls=1&appType=15&uid=${this.account.puid}` +
      `&isTeacherViewOpen=0`;
  }

  protected async preSign(): Promise<SignActivityStatus> {
    this.signEnc2 = null;
    const extContent: string = this.activity.ext !== undefined && this.activity.ext !== null ? this.activity.ext : '';
    const body: string = `ext=${extContent}`;
    const refererHeaders: Record<string, string> = {
      'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
      'Referer': this.getOriginPreSignUrl()
    };
    const dataHostHeaders: Record<string, string> = {
      'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
      'Referer': this.getOriginPreSignUrl(),
      'Host': 'mobilelearn.chaoxing.com'
    };
    let rawResponse: RawResponse | null = null;
    const first: Result<RawResponse> = await this.client.requestRaw(
      this.buildPreSignUrl(true),
      http.RequestMethod.POST,
      body,
      dataHostHeaders
    );
    if (first.isSuccess && first.data !== null && first.data.statusCode !== 404) {
      rawResponse = first.data;
    } else {
      const second: Result<RawResponse> = await this.client.requestRaw(
        this.buildPreSignUrl(false),
        http.RequestMethod.POST,
        body,
        refererHeaders
      );
      requirePredictable(second.isSuccess && second.data !== null, second.error);
      rawResponse = second.data as RawResponse;
    }
    const response: RawResponse = rawResponse as RawResponse;
    if (response.statusCode === 403) {
      throw new ChaoxingPredictableException(I18n.t('error_session_expired'));
    }
    if (response.statusCode === 302 || response.body.includes('校验失败，未查询到活动数据')) {
      throw new ChaoxingPredictableException(I18n.t('error_not_in_class'));
    }
    requirePredictable(response.statusCode >= 200 && response.statusCode < 300,
      I18n.t('error_http_status', response.statusCode));
    if (response.body.includes('下次早点哦')) {
      return SignActivityStatus.EXPIRED;
    }
    let statusValue: string = '';
    const primaryMatch: RegExpExecArray | null = PRIMARY_ATTEND_PATTERN.exec(response.body);
    if (primaryMatch !== null) {
      statusValue = primaryMatch[1];
    } else {
      const signStatusMatch: RegExpExecArray | null = SIGN_STATUS_PATTERN.exec(response.body);
      if (signStatusMatch !== null) {
        statusValue = signStatusMatch[1];
      }
    }
    if (statusValue.length > 0 && SIGNED_STATUSES.indexOf(Number(statusValue)) >= 0) {
      return SignActivityStatus.ALREADY_SIGNED;
    }
    return SignActivityStatus.READY_TO_SIGN;
  }

  protected toRandomizedCoordinate(point: LocationPoint): RandomizedCoordinate {
    const range: number = this.isRandomizationTightened ? TIGHTENED_LOCATION_RANGE : INITIAL_LOCATION_RANGE;
    const latitude: number = Number(formatCoordinate(randomBetweenRange(point.latitude, range)));
    const longitude: number = Number(formatCoordinate(randomBetweenRange(point.longitude, range)));
    return {
      latitude: latitude,
      longitude: longitude,
      latitudeText: String(latitude),
      longitudeText: String(longitude)
    };
  }

  protected buildLocationJson(point: LocationPoint, coordinate: RandomizedCoordinate, withMock: boolean): string {
    const payload: LocationPayload = {
      result: 1,
      latitude: coordinate.latitude,
      longitude: coordinate.longitude,
      address: point.address
    };
    if (withMock) {
      payload.mockData = { strategy: 0, probability: -1 };
    }
    return JSON.stringify(payload);
  }

  protected appendSecurityFields(fields: FormField[], captchaValidate?: string): void {
    if (this.signEnc2 !== null && this.signEnc2.length > 0) {
      fields.push({ key: 'enc2', value: this.signEnc2 });
    }
    fields.push({ key: 'validate', value: captchaValidate !== undefined ? captchaValidate : '' });
  }

  private recordFace(objectId: string, isSuccess: boolean): void {
    if (this.facePhotoTracker !== null && objectId.length > 0) {
      this.facePhotoTracker.recordResult(objectId, isSuccess);
    }
  }

  private selectInitialFacePhoto(): string {
    const photos: FacePhoto[] = this.facePhotoTracker !== null ? this.facePhotoTracker.getPhotos() : [];
    let best: FacePhoto | null = null;
    for (const photo of photos) {
      if (photo.isFailureBefore) {
        continue;
      }
      if (best === null || photo.useCount < best.useCount) {
        best = photo;
      }
    }
    return best !== null ? best.objectId : '';
  }

  private async fetchDefaultFaceObjectId(): Promise<string> {
    const raw: Result<string> = await this.client.get(URL_DEFAULT_FACE_PHOTO);
    requirePredictable(raw.isSuccess && raw.data !== null, I18n.t('error_face_photo_id'));
    const parsed = runCatching<FaceDefaultPhotoResponse>((): FaceDefaultPhotoResponse =>
      JSON.parse(raw.data as string) as FaceDefaultPhotoResponse);
    requirePredictable(parsed.isSuccess && parsed.data !== null, I18n.t('error_face_photo_id'));
    const payload: FaceDefaultPhotoResponse = parsed.data as FaceDefaultPhotoResponse;
    const data: FaceDefaultPhotoData | undefined = payload.data;
    const objectId: string = data !== undefined && data !== null && data.oldObjectId !== undefined ? data.oldObjectId : '';
    requirePredictable(objectId.length > 0, I18n.t('error_face_photo_id'));
    return objectId;
  }

  private async runFaceCheck(objectId: string): Promise<void> {
    const clientId: string = this.account.clientId !== undefined ? this.account.clientId : '';
    requirePredictable(clientId.length > 0, I18n.t('error_face_client_id_missing'));
    const decrypted: string | null = rsaDecryptBase64(clientId);
    requirePredictable(decrypted !== null && decrypted.length > 0, I18n.t('error_face_credential_parse'));
    const parsed = runCatching<FaceClientIdentity>((): FaceClientIdentity =>
      JSON.parse(decrypted as string) as FaceClientIdentity);
    requirePredictable(parsed.isSuccess && parsed.data !== null, I18n.t('error_face_credential_parse'));
    const identity: FaceClientIdentity = parsed.data as FaceClientIdentity;
    const cid: string = identity.cid !== undefined ? identity.cid : '';
    requirePredictable(cid.length > 0, I18n.t('error_face_missing_cid'));
    const sc: string = identity.sc !== undefined ? identity.sc : '';
    requirePredictable(sc.length > 0, I18n.t('error_face_missing_sc'));
    const cxtime: string = Date.now().toString();
    const signToken: string = md5Hex('LiveDetectionStatus' + '1' + 'collectStatus' + '1' +
      'currentFaceId' + objectId + 'cxcid' + cid + 'cxtime' + cxtime + sc);
    const facePayload: Record<string, Object> = {
      'currentFaceId': objectId,
      'LiveDetectionStatus': 1,
      'collectStatus': 1,
      'cxtime': cxtime,
      'cxcid': cid,
      'signToken': signToken
    };
    const url: string = URL_CHECK_FACE_RESULT + '?DB_STRATEGY=PRIMARY_KEY&STRATEGY_PARA=activeId&activeId=' +
      this.activeId + '&faceResult=' + encodeURIComponent(JSON.stringify(facePayload));
    const raw: Result<string> = await this.client.get(url, { 'Referer': this.getOriginPreSignUrl() });
    requirePredictable(raw.isSuccess && raw.data !== null, raw.error);
    const responseParsed = runCatching<FaceCheckResponse>((): FaceCheckResponse =>
      JSON.parse(raw.data as string) as FaceCheckResponse);
    requirePredictable(responseParsed.isSuccess && responseParsed.data !== null,
      I18n.t('error_face_no_credential', I18n.t('error_unknown_code')));
    const response: FaceCheckResponse = responseParsed.data as FaceCheckResponse;
    const responseCode: string = response.code !== undefined ? response.code : '';
    requirePredictable(responseCode !== 'CFR002', I18n.t('error_face_cfr002'));
    requirePredictable(Number(response.status) === 1 && response.enc !== undefined && response.enc.length > 0,
      I18n.t('error_face_no_credential', responseCode.length > 0 ? responseCode : I18n.t('error_unknown_code')));
    this.facePhotoId = objectId;
    this.faceEnc = response.enc as string;
    this.faceCode = responseCode;
  }

  async prepareFaceVerification(): Promise<void> {
    if (!this.isFaceRequired()) {
      return;
    }
    if (this.facePhotoId !== null && this.faceEnc !== null && this.faceCode !== null) {
      return;
    }
    let objectId: string = this.selectInitialFacePhoto();
    if (objectId.length === 0) {
      objectId = await this.fetchDefaultFaceObjectId();
    }
    this.faceFailCode = null;
    this.faceFailConfirmed = '0';
    await this.runFaceCheck(objectId);
  }

  private async trySwitchFacePhoto(): Promise<boolean> {
    const photos: FacePhoto[] = this.facePhotoTracker !== null ? this.facePhotoTracker.getPhotos() : [];
    const current: string = this.facePhotoId !== null ? this.facePhotoId : '';
    let best: FacePhoto | null = null;
    for (const photo of photos) {
      if (photo.objectId === current || photo.isFailureBefore) {
        continue;
      }
      if (best === null || photo.useCount < best.useCount) {
        best = photo;
      }
    }
    if (best === null) {
      for (const photo of photos) {
        if (photo.objectId === current) {
          continue;
        }
        if (best === null || photo.useCount < best.useCount) {
          best = photo;
        }
      }
    }
    if (best === null) {
      return false;
    }
    if (current.length > 0) {
      this.recordFace(current, false);
    }
    this.faceFailCode = null;
    this.faceFailConfirmed = '0';
    this.facePhotoId = null;
    this.faceEnc = null;
    this.faceCode = null;
    await this.runFaceCheck(best.objectId);
    return true;
  }

  private appendFaceFields(fields: FormField[]): void {
    if (!this.isFaceRequired()) {
      return;
    }
    requirePredictable(this.facePhotoId !== null && this.faceEnc !== null && this.faceCode !== null,
      I18n.t('error_face_not_prepared'));
    fields.push({ key: 'currentFaceId', value: this.facePhotoId as string });
    fields.push({ key: 'ifCFP', value: '0' });
    fields.push({ key: 'faceEnc', value: this.faceEnc as string });
    fields.push({ key: 'faceCode', value: this.faceCode as string });
    fields.push({ key: 'faceFailConfirmed', value: this.faceFailConfirmed });
    if (this.faceFailCode !== null && this.faceFailCode.length > 0) {
      fields.push({ key: 'faceFailCode', value: this.faceFailCode });
    }
  }

  private async sendSignRequest(body: string): Promise<RawResponse> {
    const headers: Record<string, string> = {
      'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
      'X-Requested-With': 'XMLHttpRequest',
      'Origin': 'https://mobilelearn.chaoxing.com',
      'Referer': this.getOriginPreSignUrl()
    };
    const response: Result<RawResponse> = await this.client.requestRaw(
      URL_SIGN_NO_PARAMETER,
      http.RequestMethod.POST,
      body,
      headers
    );
    requirePredictable(response.isSuccess && response.data !== null, response.error);
    const raw: RawResponse = response.data as RawResponse;
    requirePredictable(raw.statusCode >= 200 && raw.statusCode < 300,
      I18n.t('error_http_status', raw.statusCode));
    return raw;
  }

  protected async submitSignForm(fields: FormField[], captchaValidate?: string): Promise<boolean> {
    const hasValidate: boolean = captchaValidate !== undefined && captchaValidate.trim().length > 0;
    if (this.isFaceRequired()) {
      await this.prepareFaceVerification();
    }
    let isFaceEnvRetried: boolean = false;
    let isFaceFailRetried: boolean = false;
    while (true) {
      const payload: FormField[] = [];
      for (const field of fields) {
        payload.push({ key: field.key, value: field.value });
      }
      this.appendFaceFields(payload);
      const parts: string[] = [];
      for (const field of payload) {
        parts.push(encodeURIComponent(field.key) + '=' + encodeURIComponent(field.value));
      }
      const raw: RawResponse = await this.sendSignRequest(parts.join('&'));
      const trimmedBody: string = raw.body.trim();
      if (this.isFaceRequired() && trimmedBody === '签到环境异常，请重新进入签到页') {
        let isSwitched: boolean = false;
        if (!isFaceEnvRetried) {
          isSwitched = await this.trySwitchFacePhoto();
        }
        if (isSwitched) {
          isFaceEnvRetried = true;
          isFaceFailRetried = false;
          continue;
        }
        if (this.facePhotoId !== null) {
          this.recordFace(this.facePhotoId, false);
        }
        throw new FacePhotoBlockedError();
      }
      if (this.isFaceRequired() && trimmedBody.startsWith('faceFail_')) {
        const code: string = trimmedBody.substring('faceFail_'.length);
        if (this.faceFailCode === null && !isFaceFailRetried && code.length > 0) {
          this.faceFailCode = code;
          this.faceFailConfirmed = '1';
          isFaceFailRetried = true;
          continue;
        }
        if (this.facePhotoId !== null) {
          this.recordFace(this.facePhotoId, false);
        }
        throw new ChaoxingPredictableException(code === '2' ? I18n.t('error_face_liveness_failed') : I18n.t('error_face_failed'));
      }
      const outcome = await safeCallOutcome<boolean>(async (): Promise<boolean> =>
        this.checkSignResult(raw.body, hasValidate));
      if (outcome.isSuccess) {
        const isNeedCaptcha: boolean = outcome.data === true;
        if (!isNeedCaptcha && this.isFaceRequired() && this.facePhotoId !== null) {
          this.recordFace(this.facePhotoId, true);
        }
        return isNeedCaptcha;
      }
      const message: string = outcome.error;
      if (this.isFaceRequired() &&
        (message.startsWith(I18n.t('error_face_verify_failed')) ||
          message === I18n.t('error_face_liveness_failed') || message === I18n.t('error_face_failed'))) {
        if (this.facePhotoId !== null) {
          this.recordFace(this.facePhotoId, false);
        }
      }
      if (outcome.rawError !== null) {
        throw outcome.rawError;
      }
      throw new ChaoxingPredictableException(message);
    }
  }

  protected async getText(url: string, headers?: Record<string, string>): Promise<string> {
    const raw: Result<string> = await this.client.get(url, headers);
    requirePredictable(raw.isSuccess && raw.data !== null, raw.error);
    return raw.data as string;
  }

  protected async checkSignCodeValue(signCode: string): Promise<void> {
    const raw: string = await this.getText(
      `${URL_CHECK_SIGN_CODE}?activeId=${this.activeId}&signCode=${encodeURIComponent(signCode)}`
    );
    const parsedResult = runCatching<CheckSignCodeResponse>((): CheckSignCodeResponse =>
      JSON.parse(raw) as CheckSignCodeResponse);
    requirePredictable(parsedResult.isSuccess && parsedResult.data !== null, I18n.t('error_sign_code_wrong'));
    const parsed: CheckSignCodeResponse = parsedResult.data as CheckSignCodeResponse;
    requirePredictable(parsed.result === 1, I18n.t('error_sign_code_wrong'));
  }

  private checkSignResult(body: string, hasValidate: boolean): boolean {
    const result: string = body.trim();
    if (result === '签到环境异常，请重新进入签到页') {
      throw new ChaoxingPredictableException(I18n.t('error_face_env_abnormal'));
    }
    if (result.startsWith('[face]')) {
      const suffix: string = result.substring('[face]'.length).trim();
      throw new ChaoxingPredictableException(suffix.length > 0 ? I18n.t('error_face_verify_failed_suffix', suffix) : I18n.t('error_face_verify_failed'));
    }
    if (result === 'success2') {
      throw new ChaoxingPredictableException(I18n.t('error_late_or_ended'));
    }
    if (result === 'fail-need-qrcode') {
      throw new ChaoxingPredictableException(I18n.t('error_qr_need_enc'));
    }
    if (result === '签到失败，请重新扫描。') {
      throw new ChaoxingPredictableException(I18n.t('error_qr_expired'));
    }
    if (result.startsWith('checkFace_')) {
      const suffix: string = result.substring('checkFace_'.length);
      this.signEnc2 = suffix.length > 0 ? suffix : null;
      throw new ChaoxingPredictableException(I18n.t('error_face_check_retry'));
    }
    if (result.startsWith('errorLocation')) {
      const segments: string[] = result.split('_');
      const distance: number = segments.length > 1 ? toNumber(segments[1], 0) : 0;
      const wasTightened: boolean = this.isRandomizationTightened;
      this.isRandomizationTightened = true;
      throw new WrongPositionError(distance, wasTightened);
    }
    if (result === '您已签到过了') {
      throw new ChaoxingPredictableException(I18n.t('error_already_signed'));
    }
    if (result.includes('同一设备不允许重复签到')) {
      throw new ChaoxingPredictableException(I18n.t('error_same_device'));
    }
    if (result === 'validate' || result.startsWith('validate_')) {
      if (hasValidate) {
        throw new ChaoxingPredictableException(I18n.t('error_captcha_rejected'));
      }
      if (result.startsWith('validate_')) {
        const suffix: string = result.substring('validate_'.length).trim();
        this.signEnc2 = suffix.length > 0 ? suffix : null;
      } else {
        this.signEnc2 = null;
      }
      return true;
    }
    if (result.startsWith('faceFail_')) {
      throw new ChaoxingPredictableException(I18n.t('error_face_failed'));
    }
    if (result !== 'success') {
      throw new ChaoxingPredictableException(result.length > 0
        ? I18n.t('error_sign_failed_detail', result) : I18n.t('error_sign_failed'));
    }
    return false;
  }
}

export class PasswordSigner extends ChaoxingSigner {
  async getPasswordInfo(): Promise<number> {
    const info: SignInfoData = await this.getSignInfo();
    return info.numberCount > 0 ? info.numberCount : 4;
  }

  async checkSignCode(signCode: string): Promise<void> {
    await this.checkSignCodeValue(signCode);
  }

  async sign(signCode: string, location: LocationPoint | null, captchaValidate?: string): Promise<boolean> {
    const fields: FormField[] = [
      { key: 'activeId', value: String(this.activeId) },
      { key: 'courseId', value: String(this.activity.courseId) },
      { key: 'uid', value: String(this.account.puid) },
      { key: 'clientip', value: '' },
      { key: 'latitude', value: '-1' },
      { key: 'longitude', value: '-1' },
      { key: 'appType', value: '15' },
      { key: 'fid', value: String(this.account.fid) },
      { key: 'name', value: this.account.displayName },
      { key: 'signCode', value: signCode },
      { key: 'deviceCode', value: this.deviceCode }
    ];
    if (location !== null) {
      const coordinate: RandomizedCoordinate = this.toRandomizedCoordinate(location);
      fields[4].value = coordinate.latitudeText;
      fields[5].value = coordinate.longitudeText;
      fields.push({ key: 'location', value: this.buildLocationJson(location, coordinate, false) });
      fields.push({ key: 'locationResult', value: this.buildLocationJson(location, coordinate, true) });
    }
    this.appendSecurityFields(fields, captchaValidate);
    return this.submitSignForm(fields, captchaValidate);
  }
}

export class GestureSigner extends ChaoxingSigner {
  async getGestureSignCode(): Promise<string> {
    const html: string = await this.getText(
      `${URL_GESTURE_PRE_SIGN}?activeId=${this.activeId}&puid=${this.account.puid}`
    );
    const match: RegExpExecArray | null = GESTURE_CODE_PATTERN.exec(html);
    requirePredictable(match !== null && match[1].length > 0, I18n.t('error_gesture_code'));
    return (match as RegExpExecArray)[1];
  }

  async checkSignGesture(gestureCode: string): Promise<void> {
    await this.checkSignCodeValue(gestureCode);
  }

  async sign(gestureCode: string, location: LocationPoint | null, captchaValidate?: string): Promise<boolean> {
    const fields: FormField[] = [
      { key: 'activeId', value: String(this.activeId) },
      { key: 'courseId', value: String(this.activity.courseId) },
      { key: 'uid', value: String(this.account.puid) },
      { key: 'clientip', value: '' },
      { key: 'latitude', value: '-1' },
      { key: 'longitude', value: '-1' },
      { key: 'appType', value: '15' },
      { key: 'fid', value: String(this.account.fid) },
      { key: 'name', value: this.account.displayName },
      { key: 'signCode', value: gestureCode },
      { key: 'deviceCode', value: this.deviceCode }
    ];
    if (location !== null) {
      const coordinate: RandomizedCoordinate = this.toRandomizedCoordinate(location);
      fields[4].value = coordinate.latitudeText;
      fields[5].value = coordinate.longitudeText;
      fields.push({ key: 'location', value: this.buildLocationJson(location, coordinate, false) });
      fields.push({ key: 'locationResult', value: this.buildLocationJson(location, coordinate, true) });
    }
    this.appendSecurityFields(fields, captchaValidate);
    return this.submitSignForm(fields, captchaValidate);
  }
}

export class LocationSigner extends ChaoxingSigner {
  async getLocationCenter(): Promise<LocationCenter> {
    const info: SignInfoData = await this.getSignInfo();
    return {
      latitude: info.locationLatitude,
      longitude: info.locationLongitude,
      range: info.locationRange
    };
  }

  async sign(location: LocationPoint, captchaValidate?: string): Promise<boolean> {
    const coordinate: RandomizedCoordinate = this.toRandomizedCoordinate(location);
    const fields: FormField[] = [
      { key: 'name', value: this.account.displayName },
      { key: 'address', value: location.address },
      { key: 'activeId', value: String(this.activeId) },
      { key: 'courseId', value: String(this.activity.courseId) },
      { key: 'uid', value: String(this.account.puid) },
      { key: 'clientip', value: '' },
      { key: 'latitude', value: coordinate.latitudeText },
      { key: 'longitude', value: coordinate.longitudeText },
      { key: 'fid', value: String(this.account.fid) },
      { key: 'appType', value: '15' },
      { key: 'ifTiJiao', value: '1' },
      { key: 'deviceCode', value: this.deviceCode },
      { key: 'vpProbability', value: '-1' },
      { key: 'vpStrategy', value: '' },
      { key: 'locationResult', value: this.buildLocationJson(location, coordinate, true) }
    ];
    this.appendSecurityFields(fields, captchaValidate);
    return this.submitSignForm(fields, captchaValidate);
  }
}

export class QRCodeSigner extends ChaoxingSigner {
  static parseQRCode(raw: string): QRCodeParsed {
    const trimmed: string = raw.trim();
    requirePredictable(trimmed.length > 0, I18n.t('error_qr_empty'));
    if (trimmed.startsWith(SIGNIN_QR_PREFIX)) {
      let content: string = trimmed.substring(SIGNIN_QR_PREFIX.length);
      const dashIndex: number = content.indexOf('-');
      if (dashIndex >= 0) {
        content = content.substring(0, dashIndex);
      }
      const params: Map<string, string> = parseQueryParams(content);
      const enc: string = params.get('enc') !== undefined ? params.get('enc') as string : '';
      let code: string = '';
      if (params.get('code') !== undefined) {
        code = params.get('code') as string;
      } else if (params.get('c') !== undefined) {
        code = params.get('c') as string;
      }
      requirePredictable(enc.length > 0 || code.length > 0, I18n.t('error_qr_invalid'));
      let aid: number | null = null;
      if (params.get('aid') !== undefined) {
        aid = parseLongOrNull(params.get('aid') as string);
      }
      if (aid === null && params.get('id') !== undefined) {
        aid = parseLongOrNull(params.get('id') as string);
      }
      return { aid: aid, code: code, enc: enc };
    }
    let urlPart: string = trimmed;
    const hashIndex: number = urlPart.indexOf('#');
    if (hashIndex >= 0) {
      urlPart = urlPart.substring(0, hashIndex);
    }
    const queryIndex: number = urlPart.indexOf('?');
    const query: string = queryIndex >= 0 ? urlPart.substring(queryIndex + 1) : '';
    const queryParams: Map<string, string> = parseQueryParams(query);
    const encValue: string = queryParams.get('enc') !== undefined ? queryParams.get('enc') as string : '';
    requirePredictable(encValue.length > 0, I18n.t('error_qr_invalid'));
    let aid: number | null = null;
    if (queryParams.get('id') !== undefined) {
      aid = parseLongOrNull(queryParams.get('id') as string);
    }
    if (aid === null && queryParams.get('aid') !== undefined) {
      aid = parseLongOrNull(queryParams.get('aid') as string);
    }
    const code: string = queryParams.get('c') !== undefined ? queryParams.get('c') as string : '';
    return { aid: aid, code: code, enc: encValue };
  }

  async getQRCodeSignInfo(): Promise<QRCodeSignInfo> {
    const info: SignInfoData = await this.getSignInfo();
    return {
      isPositionRequired: info.ifopenAddress === 1,
      isRefresh: info.ifrefreshewm === 1
    };
  }

  async isQRCodeExpired(parsed: QRCodeParsed): Promise<boolean | null> {
    if (parsed.code.length === 0) {
      return null;
    }
    const activeId: number = parsed.aid !== null ? parsed.aid : this.activeId;
    const raw: Result<string> = await this.client.get(
      `${URL_SIGN_DETAIL}?activePrimaryId=${activeId}&type=1&msg=${encodeURIComponent(parsed.code)}`
    );
    if (!raw.isSuccess || raw.data === null) {
      return null;
    }
    const parsedResult: Result<QRCodeDetailResponse> = runCatching<QRCodeDetailResponse>((): QRCodeDetailResponse => {
      return JSON.parse(raw.data as string) as QRCodeDetailResponse;
    });
    if (!parsedResult.isSuccess || parsedResult.data === null) {
      return null;
    }
    const detail: QRCodeDetailResponse = parsedResult.data as QRCodeDetailResponse;
    if (detail.isOver === 1) {
      return true;
    }
    if (detail.signCode !== undefined && detail.signCode.length > 0 && detail.signCode !== parsed.code) {
      return true;
    }
    return false;
  }

  async sign(parsed: QRCodeParsed, location: LocationPoint | null, captchaValidate?: string): Promise<boolean> {
    const fields: FormField[] = [];
    if (parsed.enc.length > 0) {
      fields.push({ key: 'enc', value: parsed.enc });
    }
    fields.push({ key: 'name', value: this.account.displayName });
    fields.push({ key: 'activeId', value: String(parsed.aid !== null ? parsed.aid : this.activeId) });
    fields.push({ key: 'uid', value: String(this.account.puid) });
    fields.push({ key: 'clientip', value: '' });
    let coordinate: RandomizedCoordinate | null = null;
    if (location !== null) {
      coordinate = this.toRandomizedCoordinate(location);
      fields.push({ key: 'location', value: this.buildLocationJson(location, coordinate, false) });
    }
    fields.push({ key: 'latitude', value: '-1' });
    fields.push({ key: 'longitude', value: '-1' });
    fields.push({ key: 'fid', value: String(this.account.fid) });
    fields.push({ key: 'appType', value: '15' });
    fields.push({ key: 'deviceCode', value: this.deviceCode });
    fields.push({ key: 'vpProbability', value: '-1' });
    fields.push({ key: 'vpStrategy', value: '' });
    fields.push({ key: 'courseId', value: String(this.activity.courseId) });
    if (location !== null && coordinate !== null) {
      fields.push({ key: 'locationResult', value: this.buildLocationJson(location, coordinate, true) });
    }
    this.appendSecurityFields(fields, captchaValidate);
    return this.submitSignForm(fields, captchaValidate);
  }
}

export class PhotoSigner extends ChaoxingSigner {
  isPhotoRequired(): boolean {
    return this.signInfo !== null && this.signInfo.ifphoto === 1;
  }

  private async getCloudToken(): Promise<string> {
    const raw: string = await this.getText(URL_CLOUD_TOKEN);
    const parsed: CloudTokenResponse = JSON.parse(raw) as CloudTokenResponse;
    requirePredictable(parsed._token !== undefined && parsed._token.length > 0, I18n.t('error_cloud_token'));
    return parsed._token;
  }

  async uploadImage(jpegBytes: Uint8Array): Promise<string> {
    const token: string = await this.getCloudToken();
    const file: MultipartFile = {
      fieldName: 'file',
      fileName: `${randomUuid()}.jpg`,
      contentType: 'image/jpeg',
      data: jpegBytes
    };
    const response: Result<RawResponse> = await this.client.postMultipart(
      `${URL_CLOUD_UPLOAD}${token}`,
      { 'puid': String(this.account.puid) },
      file
    );
    requirePredictable(response.isSuccess && response.data !== null, response.error);
    const raw: RawResponse = response.data as RawResponse;
    requirePredictable(raw.statusCode >= 200 && raw.statusCode < 300, `HTTP ${raw.statusCode}`);
    const parsed: CloudUploadResponse = JSON.parse(raw.body) as CloudUploadResponse;
    requirePredictable(parsed.objectId !== undefined && parsed.objectId.length > 0, I18n.t('error_upload_image'));
    return parsed.objectId;
  }

  private buildPhotoFields(objectId: string | null, captchaValidate?: string): FormField[] {
    const fields: FormField[] = [
      { key: 'activeId', value: String(this.activeId) },
      { key: 'courseId', value: String(this.activity.courseId) },
      { key: 'uid', value: String(this.account.puid) },
      { key: 'clientip', value: '' },
      { key: 'useragent', value: '' },
      { key: 'latitude', value: '-1' },
      { key: 'longitude', value: '-1' },
      { key: 'appType', value: '15' },
      { key: 'fid', value: String(this.account.fid) }
    ];
    if (objectId !== null) {
      fields.push({ key: 'objectId', value: objectId });
    }
    fields.push({ key: 'name', value: this.account.displayName });
    fields.push({ key: 'deviceCode', value: this.deviceCode });
    this.appendSecurityFields(fields, captchaValidate);
    return fields;
  }

  async signByClick(captchaValidate?: string): Promise<boolean> {
    const fields: FormField[] = this.buildPhotoFields(null, captchaValidate);
    return this.submitSignForm(fields, captchaValidate);
  }

  async signByImage(objectId: string, captchaValidate?: string): Promise<boolean> {
    const fields: FormField[] = this.buildPhotoFields(objectId, captchaValidate);
    return this.submitSignForm(fields, captchaValidate);
  }
}

export function createSigner(
  signType: number,
  client: HttpClient,
  activity: SignActivity,
  account: Account,
  deviceCode: string,
  facePhotoTracker?: FacePhotoTracker
): ChaoxingSigner | null {
  if (signType === 1) {
    return new PasswordSigner(client, activity, account, deviceCode, facePhotoTracker);
  }
  if (signType === 2) {
    return new LocationSigner(client, activity, account, deviceCode, facePhotoTracker);
  }
  if (signType === 3) {
    return new QRCodeSigner(client, activity, account, deviceCode, facePhotoTracker);
  }
  if (signType === 4) {
    return new PhotoSigner(client, activity, account, deviceCode, facePhotoTracker);
  }
  if (signType === 5) {
    return new GestureSigner(client, activity, account, deviceCode, facePhotoTracker);
  }
  return null;
}