import { common } from '@kit.AbilityKit';
import { Account, ActivityViewStatus, AppSettings, Course, FacePhoto, OtherUser, SignAccountProfile, SignActivity } from '../model/Entities';
import { ChaoxingApi, TRANSFER_KEY } from '../network/ChaoxingApi';
import { PreferencesStore } from './PreferencesStore';
import { Result, requirePredictable, runCatching, safeCall } from './Result';
import { aesEncryptBase64, randomDeviceCode } from './CryptoUtil';
import { buildUserAgent, ClientDeviceProfile, createUniqueId, randomDeviceModel } from '../network/ChaoxingDeviceInfo';
import { HttpClient } from '../network/HttpClient';
import { CookieJar } from '../network/CookieJar';
import { buildShareLink, parseShareLink, ShareLinkData } from './ShareLink';
import { I18n } from './I18n';

const ACCOUNT_KEY: string = 'account_json';
const OTHER_USERS_KEY: string = 'other_users_json';
const SELF_FACE_KEY: string = 'self_face_photos';
const PREFERRED_KEY: string = 'preferred_course_ids';
const SETTINGS_REMINDER_KEY: string = 'is_reminder_enabled';
const SETTINGS_PREFERRED_ONLY_KEY: string = 'is_preferred_only';
const SETTINGS_INTERVAL_KEY: string = 'refresh_interval_minutes';
const ACTIVE_WINDOW_MS: number = 20 * 60 * 1000;
const DEVICE_CODE_KEY: string = 'device_code';
const DEVICE_UNIQUE_ID_KEY: string = 'device_unique_id';
const DEVICE_MODEL_KEY: string = 'device_model';
const SELF_COOKIE_KEY: string = 'session_cookies';
const SELF_ENCRYPTED_PASSWORD_KEY: string = 'self_encrypted_password';
const SELECTED_PROFILES_KEY: string = 'selected_profile_keys';
const ACTIVITY_REQUEST_CONCURRENCY: number = 3;
const COURSE_CACHE_DURATION_MS: number = 30000;

export const MAX_FACE_PHOTOS: number = 15;

export function cookieKeyForPhone(phoneNumber: string): string {
  if (phoneNumber.length === 0) {
    return SELF_COOKIE_KEY;
  }
  return 'session_cookies_' + phoneNumber;
}

export function resolveActivityStatus(activity: SignActivity): ActivityViewStatus {
  if (activity.userStatus === 1) {
    return ActivityViewStatus.SIGNED;
  }
  const now: number = Date.now();
  if (activity.status === 1 && now >= activity.startTime - 10 * 60 * 1000 && now <= activity.startTime + ACTIVE_WINDOW_MS) {
    return ActivityViewStatus.READY;
  }
  return ActivityViewStatus.ENDED;
}

export class AppState {
  private static instance: AppState | null = null;
  private apiInstance: ChaoxingApi | null = null;
  private coursesCache: Course[] | null = null;
  private coursesCacheTime: number = 0;
  private coursesRequest: Promise<Result<Course[]>> | null = null;
  private coursesVersion: number = 0;

  static getInstance(): AppState {
    if (AppState.instance === null) {
      AppState.instance = new AppState();
    }
    return AppState.instance as AppState;
  }

  get api(): ChaoxingApi {
    if (this.apiInstance === null) {
      const profile: ClientDeviceProfile = this.getSelfDeviceIdentity();
      const client: HttpClient = new HttpClient(new CookieJar(SELF_COOKIE_KEY), profile.userAgent);
      this.apiInstance = new ChaoxingApi(client, profile);
    }
    return this.apiInstance;
  }

  init(context: common.Context): void {
    PreferencesStore.init(context);
  }

  private normalizeAccount(raw: Account): Account {
    return {
      username: raw.username ?? '',
      displayName: raw.displayName ?? raw.username ?? '',
      puid: raw.puid ?? 0,
      fid: raw.fid ?? 0,
      schoolName: raw.schoolName ?? I18n.t('common_unknown_school'),
      avatarUrl: raw.avatarUrl ?? '',
      clientId: raw.clientId ?? '',
      imEncryptedPassword: raw.imEncryptedPassword ?? '',
      uid: raw.uid ?? ''
    };
  }

  getAccount(): Account | null {
    const raw: string = PreferencesStore.readString(ACCOUNT_KEY, '');
    if (raw.length === 0) {
      return null;
    }
    const parsed: Result<Account> = runCatching<Account>((): Account => JSON.parse(raw) as Account);
    if (!parsed.isSuccess || parsed.data === null) {
      return null;
    }
    return this.normalizeAccount(parsed.data);
  }

  getSettings(): AppSettings {
    return {
      isReminderEnabled: PreferencesStore.readBoolean(SETTINGS_REMINDER_KEY, true),
      isPreferredOnly: PreferencesStore.readBoolean(SETTINGS_PREFERRED_ONLY_KEY, false),
      refreshIntervalMinutes: PreferencesStore.readNumber(SETTINGS_INTERVAL_KEY, 15)
    };
  }

  saveSettings(settings: AppSettings): void {
    PreferencesStore.writeBoolean(SETTINGS_REMINDER_KEY, settings.isReminderEnabled);
    PreferencesStore.writeBoolean(SETTINGS_PREFERRED_ONLY_KEY, settings.isPreferredOnly);
    PreferencesStore.writeNumber(SETTINGS_INTERVAL_KEY, settings.refreshIntervalMinutes);
  }

  async login(username: string, password: string): Promise<Result<Account>> {
    const result: Result<Account> = await this.api.login(username, password);
    if (result.isSuccess && result.data !== null) {
      PreferencesStore.writeString(ACCOUNT_KEY, JSON.stringify(result.data));
      PreferencesStore.writeString(SELF_ENCRYPTED_PASSWORD_KEY, aesEncryptBase64(password, TRANSFER_KEY));
      this.resetCourseData();
    }
    return result;
  }

  async refreshMainAccount(): Promise<Result<Account>> {
    return safeCall<Account>(async (): Promise<Account> => {
      const current: Account | null = this.getAccount();
      requirePredictable(current !== null, I18n.t('error_login_first'));
      const account: Account = current as Account;
      const updated: Account = await this.api.fetchAccount(account.username);
      PreferencesStore.writeString(ACCOUNT_KEY, JSON.stringify(updated));
      return updated;
    });
  }

  logout(): void {
    this.api.logout();
    PreferencesStore.writeString(ACCOUNT_KEY, '');
    PreferencesStore.writeString(SELF_ENCRYPTED_PASSWORD_KEY, '');
    PreferencesStore.writeString(SELF_FACE_KEY, '');
    this.resetCourseData();
  }

  private resetCourseData(): void {
    this.coursesVersion++;
    this.coursesCache = null;
    this.coursesCacheTime = 0;
    this.coursesRequest = null;
  }

  clearLocalData(): void {
    this.logout();
    const others: OtherUser[] = this.getOtherUsers();
    for (const user of others) {
      PreferencesStore.writeString(cookieKeyForPhone(user.phoneNumber), '');
    }
    PreferencesStore.writeString(OTHER_USERS_KEY, '');
    PreferencesStore.writeString(PREFERRED_KEY, '');
    PreferencesStore.writeString(DEVICE_CODE_KEY, '');
    PreferencesStore.writeString(DEVICE_UNIQUE_ID_KEY, '');
    PreferencesStore.writeString(DEVICE_MODEL_KEY, '');
  }

  getDeviceCode(): string {
    return this.ensureDeviceCode();
  }

  private ensureDeviceCode(): string {
    const stored: string = PreferencesStore.readString(DEVICE_CODE_KEY, '');
    if (stored.length > 0) {
      return stored;
    }
    const generated: string = randomDeviceCode();
    PreferencesStore.writeString(DEVICE_CODE_KEY, generated);
    return generated;
  }

  resetDeviceCode(): string {
    const generated: string = randomDeviceCode();
    PreferencesStore.writeString(DEVICE_CODE_KEY, generated);
    return generated;
  }

  resetProfileDeviceCode(profileKey: string): string {
    if (profileKey === 'self') {
      const generated: string = this.resetDeviceCode();
      this.apiInstance = null;
      return generated;
    }
    const phoneNumber: string = profileKey.startsWith('other:') ? profileKey.substring(6) : profileKey;
    const users: OtherUser[] = this.getOtherUsers();
    for (const user of users) {
      if (user.phoneNumber === phoneNumber) {
        const generated: string = randomDeviceCode();
        user.deviceCode = generated;
        this.saveOtherUsers(users);
        return generated;
      }
    }
    return '';
  }

  getSelectedProfileKeys(): string[] {
    const raw: string = PreferencesStore.readString(SELECTED_PROFILES_KEY, '');
    if (raw.length === 0) {
      return [];
    }
    const parsed = runCatching<string[]>((): string[] => JSON.parse(raw) as string[]);
    if (!parsed.isSuccess || parsed.data === null) {
      return [];
    }
    return parsed.data;
  }

  saveSelectedProfileKeys(keys: string[]): void {
    PreferencesStore.writeString(SELECTED_PROFILES_KEY, JSON.stringify(keys));
  }

  getSelfDeviceIdentity(): ClientDeviceProfile {
    const deviceCode: string = this.ensureDeviceCode();
    let uniqueId: string = PreferencesStore.readString(DEVICE_UNIQUE_ID_KEY, '');
    if (uniqueId.length === 0) {
      uniqueId = createUniqueId();
      PreferencesStore.writeString(DEVICE_UNIQUE_ID_KEY, uniqueId);
    }
    let deviceModel: string = PreferencesStore.readString(DEVICE_MODEL_KEY, '');
    if (deviceModel.length === 0) {
      deviceModel = randomDeviceModel();
      PreferencesStore.writeString(DEVICE_MODEL_KEY, deviceModel);
    }
    return {
      deviceCode: deviceCode,
      uniqueId: uniqueId,
      deviceModel: deviceModel,
      userAgent: buildUserAgent(deviceModel, uniqueId)
    };
  }

  getPreferredIds(): Set<number> {
    const raw: string = PreferencesStore.readString(PREFERRED_KEY, '');
    const ids: Set<number> = new Set<number>();
    if (raw.length === 0) {
      return ids;
    }
    const parts: string[] = raw.split(',');
    for (const part of parts) {
      const value: number = Number(part);
      if (!Number.isNaN(value)) {
        ids.add(value);
      }
    }
    return ids;
  }

  togglePreferred(courseId: number): void {
    const ids: Set<number> = this.getPreferredIds();
    if (ids.has(courseId)) {
      ids.delete(courseId);
    } else {
      ids.add(courseId);
    }
    const parts: string[] = [];
    ids.forEach((value: number): void => {
      parts.push(value.toString());
    });
    PreferencesStore.writeString(PREFERRED_KEY, parts.join(','));
    if (this.coursesCache !== null) {
      for (const course of this.coursesCache) {
        if (course.courseId === courseId) {
          course.isPreferred = ids.has(courseId);
        }
      }
    }
  }

  private normalizeFacePhoto(raw: FacePhoto): FacePhoto {
    return {
      objectId: raw.objectId ?? '',
      useCount: raw.useCount ?? 0,
      isFailureBefore: raw.isFailureBefore ?? false
    };
  }

  private parseFacePhotos(raw: string): FacePhoto[] {
    if (raw.length === 0) {
      return [];
    }
    const parsed = runCatching<FacePhoto[]>((): FacePhoto[] => JSON.parse(raw) as FacePhoto[]);
    if (!parsed.isSuccess || parsed.data === null) {
      return [];
    }
    const photos: FacePhoto[] = [];
    for (const item of parsed.data) {
      if (item !== null && item !== undefined && item.objectId !== undefined && item.objectId.length > 0) {
        photos.push(this.normalizeFacePhoto(item));
      }
    }
    return photos;
  }

  private normalizeOtherUser(raw: OtherUser): OtherUser {
    const photos: FacePhoto[] = [];
    if (raw.facePhotos !== undefined && raw.facePhotos !== null) {
      for (const item of raw.facePhotos) {
        if (item !== null && item !== undefined && item.objectId !== undefined && item.objectId.length > 0) {
          photos.push(this.normalizeFacePhoto(item));
        }
      }
    }
    return {
      phoneNumber: raw.phoneNumber ?? '',
      encryptedPassword: raw.encryptedPassword ?? '',
      displayName: raw.displayName ?? raw.phoneNumber ?? '',
      puid: raw.puid ?? 0,
      fid: raw.fid ?? 0,
      schoolName: raw.schoolName ?? I18n.t('common_unknown_school'),
      avatarUrl: raw.avatarUrl ?? '',
      clientId: raw.clientId ?? '',
      imEncryptedPassword: raw.imEncryptedPassword ?? '',
      uid: raw.uid ?? '',
      deviceCode: raw.deviceCode ?? '',
      uniqueId: raw.uniqueId ?? '',
      deviceModel: raw.deviceModel ?? '',
      facePhotos: photos,
      isObsoleteSession: raw.isObsoleteSession ?? false
    };
  }

  private saveOtherUsers(users: OtherUser[]): void {
    PreferencesStore.writeString(OTHER_USERS_KEY, JSON.stringify(users));
  }

  getOtherUsers(): OtherUser[] {
    const raw: string = PreferencesStore.readString(OTHER_USERS_KEY, '');
    if (raw.length === 0) {
      return [];
    }
    const parsed = runCatching<OtherUser[]>((): OtherUser[] => JSON.parse(raw) as OtherUser[]);
    if (!parsed.isSuccess || parsed.data === null) {
      return [];
    }
    const users: OtherUser[] = [];
    for (const item of parsed.data) {
      if (item !== null && item !== undefined) {
        users.push(this.normalizeOtherUser(item));
      }
    }
    return users;
  }

  private getOtherUserByPhone(phoneNumber: string): OtherUser | null {
    for (const user of this.getOtherUsers()) {
      if (user.phoneNumber === phoneNumber) {
        return user;
      }
    }
    return null;
  }

  private otherUserToProfile(user: OtherUser): SignAccountProfile {
    const account: Account = {
      username: user.phoneNumber,
      displayName: user.displayName,
      puid: user.puid,
      fid: user.fid,
      schoolName: user.schoolName,
      avatarUrl: user.avatarUrl,
      clientId: user.clientId,
      imEncryptedPassword: user.imEncryptedPassword,
      uid: user.uid
    };
    return {
      key: 'other:' + user.phoneNumber,
      phoneNumber: user.phoneNumber,
      displayName: user.displayName,
      account: account,
      deviceCode: user.deviceCode,
      uniqueId: user.uniqueId,
      deviceModel: user.deviceModel,
      facePhotos: user.facePhotos,
      isSelf: false
    };
  }

  getSignProfiles(): SignAccountProfile[] {
    const profiles: SignAccountProfile[] = [];
    const selfAccount: Account | null = this.getAccount();
    if (selfAccount !== null) {
      const identity: ClientDeviceProfile = this.getSelfDeviceIdentity();
      profiles.push({
        key: 'self',
        phoneNumber: selfAccount.username,
        displayName: selfAccount.displayName,
        account: selfAccount,
        deviceCode: identity.deviceCode,
        uniqueId: identity.uniqueId,
        deviceModel: identity.deviceModel,
        facePhotos: this.getSelfFacePhotos(),
        isSelf: true
      });
    }
    for (const user of this.getOtherUsers()) {
      profiles.push(this.otherUserToProfile(user));
    }
    return profiles;
  }

  getProfileByKey(key: string): SignAccountProfile | null {
    for (const profile of this.getSignProfiles()) {
      if (profile.key === key) {
        return profile;
      }
    }
    return null;
  }

  createClientForProfile(profile: SignAccountProfile): HttpClient {
    const jarKey: string = profile.isSelf ? SELF_COOKIE_KEY : cookieKeyForPhone(profile.phoneNumber);
    const jar: CookieJar = new CookieJar(jarKey);
    return new HttpClient(jar, buildUserAgent(profile.deviceModel, profile.uniqueId));
  }

  createOtherApi(user: OtherUser): ChaoxingApi {
    const profile: SignAccountProfile = this.otherUserToProfile(user);
    const client: HttpClient = this.createClientForProfile(profile);
    const device: ClientDeviceProfile = {
      deviceCode: user.deviceCode,
      uniqueId: user.uniqueId,
      deviceModel: user.deviceModel,
      userAgent: buildUserAgent(user.deviceModel, user.uniqueId)
    };
    return new ChaoxingApi(client, device);
  }

  getSelfFacePhotos(): FacePhoto[] {
    return this.parseFacePhotos(PreferencesStore.readString(SELF_FACE_KEY, ''));
  }

  getFacePhotos(profileKey: string): FacePhoto[] {
    if (profileKey === 'self') {
      return this.getSelfFacePhotos();
    }
    const phoneNumber: string = profileKey.startsWith('other:') ? profileKey.substring(6) : profileKey;
    const user: OtherUser | null = this.getOtherUserByPhone(phoneNumber);
    return user !== null ? user.facePhotos : [];
  }

  saveFacePhotos(profileKey: string, photos: FacePhoto[]): void {
    if (profileKey === 'self') {
      PreferencesStore.writeString(SELF_FACE_KEY, JSON.stringify(photos));
      return;
    }
    const phoneNumber: string = profileKey.startsWith('other:') ? profileKey.substring(6) : profileKey;
    const users: OtherUser[] = this.getOtherUsers();
    for (const user of users) {
      if (user.phoneNumber === phoneNumber) {
        user.facePhotos = photos;
      }
    }
    this.saveOtherUsers(users);
  }

  addFacePhotos(profileKey: string, objectIds: string[]): FacePhoto[] {
    const photos: FacePhoto[] = this.getFacePhotos(profileKey);
    for (const objectId of objectIds) {
      const trimmed: string = objectId.trim();
      if (trimmed.length === 0 || photos.length >= MAX_FACE_PHOTOS) {
        continue;
      }
      let isExisting: boolean = false;
      for (const photo of photos) {
        if (photo.objectId === trimmed) {
          isExisting = true;
          break;
        }
      }
      if (!isExisting) {
        photos.push({ objectId: trimmed, useCount: 0, isFailureBefore: false });
      }
    }
    this.saveFacePhotos(profileKey, photos);
    return photos;
  }

  recordFacePhotoResult(profileKey: string, objectId: string, isSuccess: boolean): void {
    if (objectId.length === 0) {
      return;
    }
    const photos: FacePhoto[] = this.getFacePhotos(profileKey);
    for (const photo of photos) {
      if (photo.objectId === objectId) {
        photo.useCount = photo.useCount + 1;
        if (!isSuccess) {
          photo.isFailureBefore = true;
        }
        break;
      }
    }
    this.saveFacePhotos(profileKey, photos);
  }

  private upsertOtherUser(users: OtherUser[], user: OtherUser): void {
    let isReplaced: boolean = false;
    for (let index = 0; index < users.length; index++) {
      if (users[index].phoneNumber === user.phoneNumber) {
        users[index] = user;
        isReplaced = true;
        break;
      }
    }
    if (!isReplaced) {
      users.push(user);
    }
    this.saveOtherUsers(users);
  }

  async addOtherUserByPassword(phoneNumber: string, password: string): Promise<Result<OtherUser>> {
    return safeCall<OtherUser>(async (): Promise<OtherUser> => {
      const trimmedPhone: string = phoneNumber.trim();
      requirePredictable(trimmedPhone.length > 0, I18n.t('error_enter_phone'));
      requirePredictable(password.length > 0, I18n.t('error_enter_password'));
      const self: Account | null = this.getAccount();
      requirePredictable(self !== null, I18n.t('error_login_first'));
      requirePredictable((self as Account).username !== trimmedPhone, I18n.t('error_cannot_add_self'));
      const users: OtherUser[] = this.getOtherUsers();
      let existing: OtherUser | null = null;
      for (const user of users) {
        if (user.phoneNumber === trimmedPhone) {
          existing = user;
          break;
        }
      }
      if (existing !== null) {
        const existingEncrypted: string = aesEncryptBase64(password, TRANSFER_KEY);
        requirePredictable(existing.encryptedPassword !== existingEncrypted,
          I18n.t('error_user_exists', existing.displayName, trimmedPhone));
      }
      const deviceCode: string = existing !== null && existing.deviceCode.length > 0 ? existing.deviceCode : randomDeviceCode();
      const uniqueId: string = existing !== null && existing.uniqueId.length > 0 ? existing.uniqueId : createUniqueId();
      const deviceModel: string = existing !== null && existing.deviceModel.length > 0 ? existing.deviceModel : randomDeviceModel();
      const jar: CookieJar = new CookieJar(cookieKeyForPhone(trimmedPhone));
      const client: HttpClient = new HttpClient(jar, buildUserAgent(deviceModel, uniqueId));
      const device: ClientDeviceProfile = {
        deviceCode: deviceCode,
        uniqueId: uniqueId,
        deviceModel: deviceModel,
        userAgent: buildUserAgent(deviceModel, uniqueId)
      };
      const api: ChaoxingApi = new ChaoxingApi(client, device);
      const loginResult: Result<Account> = await api.login(trimmedPhone, password);
      requirePredictable(loginResult.isSuccess && loginResult.data !== null,
        loginResult.error.length > 0 ? loginResult.error : I18n.t('error_login_failed'));
      const account: Account = loginResult.data as Account;
      const encryptedPassword: string = aesEncryptBase64(password, TRANSFER_KEY);
      const user: OtherUser = {
        phoneNumber: trimmedPhone,
        encryptedPassword: encryptedPassword,
        displayName: account.displayName,
        puid: account.puid,
        fid: account.fid,
        schoolName: account.schoolName,
        avatarUrl: account.avatarUrl,
        clientId: account.clientId,
        imEncryptedPassword: account.imEncryptedPassword,
        uid: account.uid,
        deviceCode: deviceCode,
        uniqueId: uniqueId,
        deviceModel: deviceModel,
        facePhotos: existing !== null ? existing.facePhotos : [],
        isObsoleteSession: false
      };
      this.upsertOtherUser(users, user);
      return user;
    });
  }

  async addOtherUserFromShareLink(raw: string, isFromQr: boolean = false): Promise<Result<OtherUser>> {
    return safeCall<OtherUser>(async (): Promise<OtherUser> => {
      const linkResult: Result<ShareLinkData> = parseShareLink(raw, isFromQr);
      requirePredictable(linkResult.isSuccess && linkResult.data !== null, linkResult.error);
      const link: ShareLinkData = linkResult.data as ShareLinkData;
      const self: Account | null = this.getAccount();
      requirePredictable(self !== null, I18n.t('error_login_first'));
      requirePredictable((self as Account).username !== link.phoneNumber, I18n.t('error_cannot_add_self'));
      const users: OtherUser[] = this.getOtherUsers();
      let existing: OtherUser | null = null;
      for (const user of users) {
        if (user.phoneNumber === link.phoneNumber) {
          existing = user;
          break;
        }
      }
      requirePredictable(existing === null || existing.encryptedPassword !== link.encryptedPassword,
        I18n.t('error_user_exists', link.displayName, link.phoneNumber));
      const deviceCode: string = link.deviceCode.length > 0 ? link.deviceCode
        : (existing !== null && existing.deviceCode.length > 0 ? existing.deviceCode : randomDeviceCode());
      const uniqueId: string = link.uniqueId.length > 0 ? link.uniqueId
        : (existing !== null && existing.uniqueId.length > 0 ? existing.uniqueId : createUniqueId());
      const deviceModel: string = link.deviceModel.length > 0 ? link.deviceModel
        : (existing !== null && existing.deviceModel.length > 0 ? existing.deviceModel : randomDeviceModel());
      const jar: CookieJar = new CookieJar(cookieKeyForPhone(link.phoneNumber));
      const client: HttpClient = new HttpClient(jar, buildUserAgent(deviceModel, uniqueId));
      const device: ClientDeviceProfile = {
        deviceCode: deviceCode,
        uniqueId: uniqueId,
        deviceModel: deviceModel,
        userAgent: buildUserAgent(deviceModel, uniqueId)
      };
      const api: ChaoxingApi = new ChaoxingApi(client, device);
      const loginResult: Result<Account> = await api.loginWithEncryptedPassword(link.phoneNumber, link.encryptedPassword);
      requirePredictable(loginResult.isSuccess && loginResult.data !== null,
        loginResult.error.length > 0 ? loginResult.error : I18n.t('error_login_failed'));
      const account: Account = loginResult.data as Account;
      const facePhotos: FacePhoto[] = existing !== null ? existing.facePhotos.slice() : [];
      for (const objectId of link.faceIds) {
        let isExistingFace: boolean = false;
        for (const photo of facePhotos) {
          if (photo.objectId === objectId) {
            isExistingFace = true;
            break;
          }
        }
        if (!isExistingFace && facePhotos.length < MAX_FACE_PHOTOS) {
          facePhotos.push({ objectId: objectId, useCount: 0, isFailureBefore: false });
        }
      }
      const user: OtherUser = {
        phoneNumber: link.phoneNumber,
        encryptedPassword: link.encryptedPassword,
        displayName: account.displayName.length > 0 ? account.displayName : link.displayName,
        puid: account.puid,
        fid: account.fid,
        schoolName: account.schoolName,
        avatarUrl: account.avatarUrl,
        clientId: account.clientId,
        imEncryptedPassword: account.imEncryptedPassword,
        uid: account.uid,
        deviceCode: deviceCode,
        uniqueId: uniqueId,
        deviceModel: deviceModel,
        facePhotos: facePhotos,
        isObsoleteSession: false
      };
      this.upsertOtherUser(users, user);
      return user;
    });
  }

  async refreshOtherUser(phoneNumber: string): Promise<Result<OtherUser>> {
    return safeCall<OtherUser>(async (): Promise<OtherUser> => {
      const users: OtherUser[] = this.getOtherUsers();
      let existing: OtherUser | null = null;
      for (const user of users) {
        if (user.phoneNumber === phoneNumber) {
          existing = user;
          break;
        }
      }
      requirePredictable(existing !== null, I18n.t('error_user_not_found'));
      const user: OtherUser = existing as OtherUser;
      const api: ChaoxingApi = this.createOtherApi(user);
      const loginResult: Result<Account> = await api.loginWithEncryptedPassword(user.phoneNumber, user.encryptedPassword);
      if (!loginResult.isSuccess || loginResult.data === null) {
        user.isObsoleteSession = true;
        this.saveOtherUsers(users);
        requirePredictable(false, loginResult.error.length > 0 ? loginResult.error : I18n.t('error_relogin_failed'));
      }
      const account: Account = loginResult.data as Account;
      user.displayName = account.displayName;
      user.puid = account.puid;
      user.fid = account.fid;
      user.schoolName = account.schoolName;
      user.avatarUrl = account.avatarUrl;
      user.clientId = account.clientId;
      user.imEncryptedPassword = account.imEncryptedPassword;
      user.uid = account.uid;
      user.isObsoleteSession = false;
      this.saveOtherUsers(users);
      return user;
    });
  }

  markOtherUserObsolete(phoneNumber: string, isObsolete: boolean): void {
    const users: OtherUser[] = this.getOtherUsers();
    for (const user of users) {
      if (user.phoneNumber === phoneNumber) {
        user.isObsoleteSession = isObsolete;
      }
    }
    this.saveOtherUsers(users);
  }

  removeOtherUser(phoneNumber: string): void {
    const users: OtherUser[] = this.getOtherUsers();
    const kept: OtherUser[] = [];
    for (const user of users) {
      if (user.phoneNumber !== phoneNumber) {
        kept.push(user);
      }
    }
    this.saveOtherUsers(kept);
    PreferencesStore.writeString(cookieKeyForPhone(phoneNumber), '');
  }

  buildShareLinkForUser(phoneNumber: string): string {
    const user: OtherUser | null = this.getOtherUserByPhone(phoneNumber);
    if (user === null) {
      return '';
    }
    const faceIds: string[] = [];
    for (const photo of user.facePhotos) {
      faceIds.push(photo.objectId);
    }
    return buildShareLink(user.phoneNumber, user.encryptedPassword, user.displayName, faceIds,
      user.deviceCode, user.uniqueId, user.deviceModel);
  }

  buildShareLinkForSelf(): string {
    const account: Account | null = this.getAccount();
    if (account === null) {
      return '';
    }
    const encryptedPassword: string = PreferencesStore.readString(SELF_ENCRYPTED_PASSWORD_KEY, '');
    if (encryptedPassword.length === 0) {
      return '';
    }
    const faceIds: string[] = [];
    for (const photo of this.getSelfFacePhotos()) {
      faceIds.push(photo.objectId);
    }
    const identity: ClientDeviceProfile = this.getSelfDeviceIdentity();
    return buildShareLink(account.username, encryptedPassword, account.displayName, faceIds,
      identity.deviceCode, identity.uniqueId, identity.deviceModel);
  }

  async loadCourses(isForceRefresh: boolean = false): Promise<Result<Course[]>> {
    const now: number = Date.now();
    if (!isForceRefresh && this.coursesCache !== null && now - this.coursesCacheTime < COURSE_CACHE_DURATION_MS) {
      return Result.ok<Course[]>(this.copyCourses(this.coursesCache));
    }
    if (this.coursesRequest !== null) {
      return this.coursesRequest;
    }
    const version: number = this.coursesVersion;
    const request: Promise<Result<Course[]>> = this.requestCourses(version);
    this.coursesRequest = request;
    const result: Result<Course[]> = await request;
    if (this.coursesVersion === version && this.coursesRequest === request) {
      this.coursesRequest = null;
    }
    return result;
  }

  private async requestCourses(version: number): Promise<Result<Course[]>> {
    const result: Result<Course[]> = await safeCall<Course[]>(async (): Promise<Course[]> => {
      const response: Result<Course[]> = await this.api.fetchCourses();
      requirePredictable(response.isSuccess && response.data !== null, response.error);
      const preferredIds: Set<number> = this.getPreferredIds();
      const courses: Course[] = response.data as Course[];
      for (const course of courses) {
        course.isPreferred = preferredIds.has(course.courseId);
      }
      return courses;
    });
    if (result.isSuccess && result.data !== null) {
      if (this.coursesVersion === version) {
        this.coursesCache = this.copyCourses(result.data);
        this.coursesCacheTime = Date.now();
      }
      return Result.ok<Course[]>(this.copyCourses(result.data));
    }
    return result;
  }

  private copyCourses(courses: Course[]): Course[] {
    return courses.map((course: Course): Course => {
      return {
        courseId: course.courseId,
        classId: course.classId,
        courseName: course.courseName,
        teacherName: course.teacherName,
        className: course.className,
        imageUrl: course.imageUrl,
        schools: course.schools,
        isPreferred: course.isPreferred
      };
    });
  }

  async loadActivities(courses: Course[]): Promise<Result<SignActivity[]>> {
    const results: Result<SignActivity[]>[] = courses.map((): Result<SignActivity[]> => Result.failure<SignActivity[]>(''));
    const api: ChaoxingApi = this.api;
    let nextIndex: number = 0;
    const loadNext = async (): Promise<void> => {
      while (nextIndex < courses.length) {
        const index: number = nextIndex;
        nextIndex++;
        const course: Course = courses[index];
        results[index] = await api.fetchActivities(course.courseId, course.classId, course.courseName);
      }
    };
    const workers: Promise<void>[] = [];
    const workerCount: number = Math.min(ACTIVITY_REQUEST_CONCURRENCY, courses.length);
    for (let i = 0; i < workerCount; i++) {
      workers.push(loadNext());
    }
    await Promise.all(workers);
    const activities: SignActivity[] = [];
    let firstError: string = '';
    for (const result of results) {
      if (result.isSuccess && result.data !== null) {
        activities.push(...result.data);
      } else if (firstError.length === 0) {
        firstError = result.error;
      }
    }
    if (firstError.length > 0 && activities.length === 0 && courses.length > 0) {
      return Result.failure<SignActivity[]>(firstError);
    }
    activities.sort((left: SignActivity, right: SignActivity): number => right.startTime - left.startTime);
    return Result.ok<SignActivity[]>(activities);
  }
}