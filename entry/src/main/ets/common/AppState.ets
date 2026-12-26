import { common } from '@kit.AbilityKit';
import { Account, ActivityOpenRecord, ActivityViewStatus, AppSettings, ClassLesson, ClassSchedule, ClientConfiguration, Course, FacePhoto, FavoriteLocation, OtherUser, SchoolUnit, SignAccountProfile, SignActivity, SignStatistics } from '../model/Entities';
import { ChaoxingApi, TRANSFER_KEY } from '../network/ChaoxingApi';
import { PreferencesStore } from './PreferencesStore';
import { Result, requirePredictable, runCatching, safeCall } from './Result';
import { aesEncryptBase64, randomDeviceCode } from './CryptoUtil';
import { buildUserAgent, CLIENT_APP_PROFILES, ClientDeviceProfile, createUniqueId, randomDeviceModel } from '../network/ChaoxingDeviceInfo';
import { HttpClient } from '../network/HttpClient';
import { CookieJar } from '../network/CookieJar';
import { buildShareLink, parseShareLink, ShareLinkData } from './ShareLink';
import { I18n } from './I18n';
import { coursesForCurrentLessons, fetchClassSchedule } from '../network/LessonScheduleService';
import { SignType } from '../model/SignModels';

const ACCOUNT_KEY: string = 'account_json';
const OTHER_USERS_KEY: string = 'other_users_json';
const SELF_FACE_KEY: string = 'self_face_photos';
const PREFERRED_KEY_PREFIX: string = 'preferred_class_ids_';
const LEGACY_PREFERRED_CLASS_KEY: string = 'preferred_class_ids';
const LEGACY_PREFERRED_COURSE_KEY: string = 'preferred_course_ids';
const FAVORITE_LOCATIONS_KEY: string = 'favorite_locations_json';
const CLASS_SCHEDULE_KEY_PREFIX: string = 'class_schedule_';
const CLASS_SCHEDULE_CACHE_DURATION_MS: number = 7 * 24 * 60 * 60 * 1000;
const ACTIVITY_OPEN_RECORDS_KEY_PREFIX: string = 'activity_open_records_';
const ACTIVITY_OPEN_RECORD_LIMIT: number = 500;
const SIGN_STATISTICS_KEY_PREFIX: string = 'sign_statistics_';
const CLIENT_CONFIGURATION_PREFIX: string = 'client_configuration_';
const SETTINGS_REMINDER_KEY: string = 'is_reminder_enabled';
const SETTINGS_IM_REMINDER_KEY: string = 'is_im_reminder_enabled';
const SETTINGS_PREFERRED_ONLY_KEY: string = 'is_preferred_only';
const SETTINGS_INTERVAL_KEY: string = 'refresh_interval_minutes';
const SETTINGS_DEVICE_CODE_TIP_HIDDEN_KEY: string = 'is_device_code_tip_hidden';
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
  private cloneProfileKey: string = '';

  static getInstance(): AppState {
    if (AppState.instance === null) {
      AppState.instance = new AppState();
    }
    return AppState.instance as AppState;
  }

  get api(): ChaoxingApi {
    if (this.apiInstance === null) {
      const profile: ClientDeviceProfile = this.getSelfDeviceIdentity();
      const account: Account | null = this.getAccount();
      const client: HttpClient = new HttpClient(new CookieJar(SELF_COOKIE_KEY),
        this.configuredUserAgent('self', profile.deviceModel, profile.uniqueId));
      if (account !== null) {
        client.cookieJar.updateFid(account.fid);
      }
      this.apiInstance = new ChaoxingApi(client, profile);
    }
    return this.apiInstance;
  }

  init(context: common.Context): void {
    PreferencesStore.init(context);
  }

  private clientConfigurationStorageKey(profileKey: string): string {
    let phoneNumber: string = profileKey;
    if (profileKey === 'self') {
      const raw: string = PreferencesStore.readString(ACCOUNT_KEY, '');
      const parsed = runCatching<Account>((): Account => JSON.parse(raw) as Account);
      phoneNumber = parsed.isSuccess && parsed.data !== null ? parsed.data.username : 'self';
    } else if (profileKey.startsWith('other:')) {
      phoneNumber = profileKey.substring(6);
    }
    return CLIENT_CONFIGURATION_PREFIX + phoneNumber;
  }

  getClientConfiguration(profileKey: string): ClientConfiguration {
    const raw: string = PreferencesStore.readString(this.clientConfigurationStorageKey(profileKey), '');
    const parsed = runCatching<ClientConfiguration>((): ClientConfiguration => JSON.parse(raw) as ClientConfiguration);
    const saved: ClientConfiguration | null = parsed.isSuccess ? parsed.data : null;
    let appProfileId: string = 'default';
    if (saved !== null && typeof saved === 'object') {
      for (const profile of CLIENT_APP_PROFILES) {
        if (profile.id === saved.appProfileId) {
          appProfileId = profile.id;
        }
      }
    }
    return {
      fid: saved !== null && Number.isInteger(saved.fid) && saved.fid > 0 ? saved.fid : 0,
      appProfileId: appProfileId,
      customUserAgent: saved !== null && typeof saved === 'object' && typeof saved.customUserAgent === 'string' ?
        saved.customUserAgent : '',
      customPackageName: saved !== null && typeof saved === 'object' && typeof saved.customPackageName === 'string' ?
        saved.customPackageName : ''
    };
  }

  saveClientConfiguration(profileKey: string, configuration: ClientConfiguration): void {
    const normalized: ClientConfiguration = {
      fid: Number.isInteger(configuration.fid) && configuration.fid > 0 ? configuration.fid : 0,
      appProfileId: CLIENT_APP_PROFILES.some((profile): boolean => profile.id === configuration.appProfileId) ?
        configuration.appProfileId : 'default',
      customUserAgent: configuration.customUserAgent.trim(),
      customPackageName: configuration.customPackageName.trim()
    };
    PreferencesStore.writeString(this.clientConfigurationStorageKey(profileKey), JSON.stringify(normalized));
    if (profileKey === 'self') {
      this.apiInstance = null;
      this.resetCourseData();
      const account: Account | null = this.getAccount();
      if (account !== null) {
        this.api.client.cookieJar.updateFid(normalized.fid > 0 ? normalized.fid : account.fid);
      }
    }
  }

  private configuredFid(profileKey: string, defaultFid: number): number {
    const configuredFid: number = this.getClientConfiguration(profileKey).fid;
    return configuredFid > 0 ? configuredFid : defaultFid;
  }

  private configuredUserAgent(profileKey: string, deviceModel: string, uniqueId: string): string {
    const configuration: ClientConfiguration = this.getClientConfiguration(profileKey);
    if (configuration.customUserAgent.length > 0) {
      return configuration.customUserAgent.replace(/\{model\}/g, deviceModel).replace(/\{uniqueId\}/g, uniqueId);
    }
    return buildUserAgent(deviceModel, uniqueId, configuration.appProfileId, configuration.customPackageName);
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
      uid: raw.uid ?? '',
      schoolUnits: this.normalizeSchoolUnits(raw.schoolUnits)
    };
  }

  private normalizeSchoolUnits(raw: SchoolUnit[] | undefined): SchoolUnit[] {
    if (raw === undefined || !Array.isArray(raw)) {
      return [];
    }
    const units: SchoolUnit[] = [];
    for (const item of raw) {
      if (item !== null && item !== undefined && Number.isInteger(item.fid) && item.fid > 0) {
        units.push({ fid: item.fid, schoolName: typeof item.schoolName === 'string' ? item.schoolName : '' });
      }
    }
    return units;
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
    const account: Account = this.normalizeAccount(parsed.data);
    account.fid = this.configuredFid('self', account.fid);
    return account;
  }

  getCourseProfileKey(): string {
    if (this.cloneProfileKey.length > 0 && this.getProfileByKey(this.cloneProfileKey) !== null) {
      return this.cloneProfileKey;
    }
    this.cloneProfileKey = '';
    return 'self';
  }

  startCloneSession(phoneNumber: string): Result<void> {
    const user: OtherUser | null = this.getOtherUserByPhone(phoneNumber);
    if (user === null || user.isObsoleteSession) {
      return Result.failure<void>(I18n.t('account_clone_unavailable'));
    }
    this.cloneProfileKey = 'other:' + user.phoneNumber;
    return Result.ok<void>(undefined);
  }

  endCloneSession(): void {
    this.cloneProfileKey = '';
  }

  getSettings(): AppSettings {
    return {
      isReminderEnabled: PreferencesStore.readBoolean(SETTINGS_REMINDER_KEY, true),
      isImReminderEnabled: PreferencesStore.readBoolean(SETTINGS_IM_REMINDER_KEY, true),
      isPreferredOnly: PreferencesStore.readBoolean(SETTINGS_PREFERRED_ONLY_KEY, false),
      refreshIntervalMinutes: PreferencesStore.readNumber(SETTINGS_INTERVAL_KEY, 15)
    };
  }

  saveSettings(settings: AppSettings): void {
    PreferencesStore.writeBoolean(SETTINGS_REMINDER_KEY, settings.isReminderEnabled);
    PreferencesStore.writeBoolean(SETTINGS_IM_REMINDER_KEY, settings.isImReminderEnabled);
    PreferencesStore.writeBoolean(SETTINGS_PREFERRED_ONLY_KEY, settings.isPreferredOnly);
    PreferencesStore.writeNumber(SETTINGS_INTERVAL_KEY, settings.refreshIntervalMinutes);
  }

  isDeviceCodeTipHidden(): boolean {
    return PreferencesStore.readBoolean(SETTINGS_DEVICE_CODE_TIP_HIDDEN_KEY, false);
  }

  setDeviceCodeTipHidden(isHidden: boolean): void {
    PreferencesStore.writeBoolean(SETTINGS_DEVICE_CODE_TIP_HIDDEN_KEY, isHidden);
  }

  getFavoriteLocations(): FavoriteLocation[] {
    const raw: string = PreferencesStore.readString(FAVORITE_LOCATIONS_KEY, '');
    if (raw.length === 0) {
      return [];
    }
    const parsed = runCatching<FavoriteLocation[]>((): FavoriteLocation[] => JSON.parse(raw) as FavoriteLocation[]);
    if (!parsed.isSuccess || parsed.data === null || !Array.isArray(parsed.data)) {
      return [];
    }
    const locations: FavoriteLocation[] = [];
    for (const item of parsed.data) {
      if (item === null || item === undefined || !Number.isFinite(item.latitude) || !Number.isFinite(item.longitude) ||
        item.latitude < -90 || item.latitude > 90 || item.longitude < -180 || item.longitude > 180) {
        continue;
      }
      locations.push({
        label: item.label ?? '',
        latitude: item.latitude,
        longitude: item.longitude,
        address: item.address ?? ''
      });
    }
    return locations;
  }

  addFavoriteLocation(location: FavoriteLocation): FavoriteLocation[] {
    const locations: FavoriteLocation[] = this.getFavoriteLocations();
    const isExisting: boolean = locations.some((item: FavoriteLocation): boolean =>
      Math.abs(item.latitude - location.latitude) < 0.000001 &&
      Math.abs(item.longitude - location.longitude) < 0.000001);
    if (!isExisting) {
      locations.push(location);
      PreferencesStore.writeString(FAVORITE_LOCATIONS_KEY, JSON.stringify(locations));
    }
    return locations;
  }

  removeFavoriteLocation(latitude: number, longitude: number): FavoriteLocation[] {
    const locations: FavoriteLocation[] = this.getFavoriteLocations().filter((item: FavoriteLocation): boolean =>
      Math.abs(item.latitude - latitude) >= 0.000001 || Math.abs(item.longitude - longitude) >= 0.000001);
    PreferencesStore.writeString(FAVORITE_LOCATIONS_KEY, JSON.stringify(locations));
    return locations;
  }

  private profilePhoneNumber(profileKey: string): string {
    if (profileKey === 'self') {
      const account: Account | null = this.getAccount();
      return account !== null ? account.username : 'self';
    }
    return profileKey.startsWith('other:') ? profileKey.substring(6) : profileKey;
  }

  private classScheduleStorageKey(profileKey: string = 'self'): string {
    return CLASS_SCHEDULE_KEY_PREFIX + this.profilePhoneNumber(profileKey);
  }

  private readClassSchedule(profileKey: string = 'self'): ClassSchedule | null {
    const raw: string = PreferencesStore.readString(this.classScheduleStorageKey(profileKey), '');
    if (raw.length === 0) {
      return null;
    }
    const parsed = runCatching<ClassSchedule>((): ClassSchedule => JSON.parse(raw) as ClassSchedule);
    if (!parsed.isSuccess || parsed.data === null || !Array.isArray(parsed.data.lessons)) {
      return null;
    }
    const lessons: ClassLesson[] = [];
    for (const lesson of parsed.data.lessons) {
      if (lesson !== null && lesson !== undefined && Number.isInteger(lesson.dayOfWeek) &&
        lesson.dayOfWeek >= 1 && lesson.dayOfWeek <= 7 && Number.isFinite(lesson.startMinuteOfDay) &&
        Number.isFinite(lesson.endMinuteOfDay) && typeof lesson.courseName === 'string') {
        lessons.push({
          courseId: Number.isInteger(lesson.courseId) ? lesson.courseId : 0,
          classId: Number.isInteger(lesson.classId) ? lesson.classId : 0,
          courseName: lesson.courseName,
          teacherName: typeof lesson.teacherName === 'string' ? lesson.teacherName : '',
          location: typeof lesson.location === 'string' ? lesson.location : '',
          dayOfWeek: lesson.dayOfWeek,
          startMinuteOfDay: lesson.startMinuteOfDay,
          endMinuteOfDay: lesson.endMinuteOfDay,
          weeks: typeof lesson.weeks === 'string' ? lesson.weeks : ''
        });
      }
    }
    const firstWeekDate: number = Number(parsed.data.firstWeekDate);
    const fetchedAt: number = Number(parsed.data.fetchedAt);
    return {
      firstWeekDate: Number.isFinite(firstWeekDate) && firstWeekDate > 0 ? firstWeekDate : 0,
      fetchedAt: Number.isFinite(fetchedAt) && fetchedAt > 0 ? fetchedAt : 0,
      lessons: lessons
    };
  }

  async loadClassSchedule(isForceRefresh: boolean = false, profileKey: string = 'self'): Promise<Result<ClassSchedule>> {
    const cached: ClassSchedule | null = this.readClassSchedule(profileKey);
    if (!isForceRefresh && cached !== null && Date.now() - cached.fetchedAt < CLASS_SCHEDULE_CACHE_DURATION_MS) {
      return Result.ok<ClassSchedule>(cached);
    }
    const api: ChaoxingApi | null = this.createApiForProfile(profileKey);
    if (api === null) {
      return Result.failure<ClassSchedule>(I18n.t('error_user_not_found'));
    }
    const result: Result<ClassSchedule> = await fetchClassSchedule(api.client);
    if (result.isSuccess && result.data !== null) {
      PreferencesStore.writeString(this.classScheduleStorageKey(profileKey), JSON.stringify(result.data));
      return result;
    }
    if (cached !== null && cached.lessons.length > 0) {
      return Result.ok<ClassSchedule>(cached);
    }
    return result;
  }

  coursesForCurrentLessons(schedule: ClassSchedule, courses: Course[], timestamp: number = Date.now()): Course[] {
    return coursesForCurrentLessons(schedule, courses, timestamp);
  }

  recordActivityOpen(activity: SignActivity, timestamp: number = Date.now(), profileKey: string = 'self'): void {
    const profile: SignAccountProfile | null = this.getProfileByKey(profileKey);
    if (profile === null || activity.classId <= 0 || activity.courseId <= 0) {
      return;
    }
    const key: string = ACTIVITY_OPEN_RECORDS_KEY_PREFIX + profile.phoneNumber;
    const raw: string = PreferencesStore.readString(key, '');
    const parsed = runCatching<ActivityOpenRecord[]>((): ActivityOpenRecord[] => JSON.parse(raw) as ActivityOpenRecord[]);
    const records: ActivityOpenRecord[] = parsed.isSuccess && parsed.data !== null && Array.isArray(parsed.data) ?
      parsed.data : [];
    records.push({ classId: activity.classId, courseId: activity.courseId, timestamp: timestamp });
    const retained: ActivityOpenRecord[] = records.filter((item: ActivityOpenRecord): boolean =>
      item !== null && item !== undefined && Number.isInteger(item.classId) && item.classId > 0 &&
      Number.isInteger(item.courseId) && item.courseId > 0 && Number.isFinite(item.timestamp) &&
      timestamp - item.timestamp <= 84 * 24 * 60 * 60 * 1000);
    while (retained.length > ACTIVITY_OPEN_RECORD_LIMIT) {
      retained.shift();
    }
    PreferencesStore.writeString(key, JSON.stringify(retained));
  }

  getRecommendedActivityClassIds(timestamp: number = Date.now(), profileKey: string = 'self'): Set<number> {
    const profile: SignAccountProfile | null = this.getProfileByKey(profileKey);
    if (profile === null) {
      return new Set<number>();
    }
    const raw: string = PreferencesStore.readString(ACTIVITY_OPEN_RECORDS_KEY_PREFIX + profile.phoneNumber, '');
    const parsed = runCatching<ActivityOpenRecord[]>((): ActivityOpenRecord[] => JSON.parse(raw) as ActivityOpenRecord[]);
    if (!parsed.isSuccess || parsed.data === null || !Array.isArray(parsed.data)) {
      return new Set<number>();
    }
    const recent: ActivityOpenRecord[] = parsed.data.filter((item: ActivityOpenRecord): boolean =>
      item !== null && item !== undefined && Number.isInteger(item.classId) && item.classId > 0 &&
      Number.isFinite(item.timestamp) && timestamp - item.timestamp >= 0 &&
      timestamp - item.timestamp <= 84 * 24 * 60 * 60 * 1000);
    const now: Date = new Date(timestamp);
    const currentDay: number = now.getDay() === 0 ? 7 : now.getDay();
    const currentMinute: number = now.getHours() * 60 + now.getMinutes();
    const classIds: Set<number> = new Set<number>();
    for (const item of recent) {
      const date: Date = new Date(item.timestamp);
      const day: number = date.getDay() === 0 ? 7 : date.getDay();
      const minute: number = date.getHours() * 60 + date.getMinutes();
      if (day !== currentDay || Math.abs(minute - currentMinute) > 15) {
        continue;
      }
      let matchingCount: number = 0;
      for (const comparison of recent) {
        if (comparison.classId !== item.classId) {
          continue;
        }
        const comparisonDate: Date = new Date(comparison.timestamp);
        const comparisonDay: number = comparisonDate.getDay() === 0 ? 7 : comparisonDate.getDay();
        const comparisonMinute: number = comparisonDate.getHours() * 60 + comparisonDate.getMinutes();
        if (comparisonDay === day && Math.abs(comparisonMinute - minute) <= 5) {
          matchingCount++;
        }
      }
      if (matchingCount >= 2) {
        classIds.add(item.classId);
      }
    }
    return classIds;
  }

  getSignStatistics(): SignStatistics {
    const defaultStatistics: SignStatistics = {
      passwordCount: 0,
      locationCount: 0,
      qrCodeCount: 0,
      photoCount: 0,
      gestureCount: 0,
      otherAccountCount: 0
    };
    const account: Account | null = this.getAccount();
    if (account === null) {
      return defaultStatistics;
    }
    const raw: string = PreferencesStore.readString(SIGN_STATISTICS_KEY_PREFIX + account.username, '');
    const parsed = runCatching<SignStatistics>((): SignStatistics => JSON.parse(raw) as SignStatistics);
    if (!parsed.isSuccess || parsed.data === null) {
      return defaultStatistics;
    }
    const saved: SignStatistics = parsed.data;
    return {
      passwordCount: this.normalizedStatisticsCount(saved.passwordCount),
      locationCount: this.normalizedStatisticsCount(saved.locationCount),
      qrCodeCount: this.normalizedStatisticsCount(saved.qrCodeCount),
      photoCount: this.normalizedStatisticsCount(saved.photoCount),
      gestureCount: this.normalizedStatisticsCount(saved.gestureCount),
      otherAccountCount: this.normalizedStatisticsCount(saved.otherAccountCount)
    };
  }

  recordSuccessfulSign(signType: SignType, isOtherAccount: boolean): void {
    const account: Account | null = this.getAccount();
    if (account === null) {
      return;
    }
    const statistics: SignStatistics = this.getSignStatistics();
    if (signType === SignType.PASSWORD) {
      statistics.passwordCount++;
    } else if (signType === SignType.LOCATION) {
      statistics.locationCount++;
    } else if (signType === SignType.QRCODE) {
      statistics.qrCodeCount++;
    } else if (signType === SignType.PHOTO) {
      statistics.photoCount++;
    } else if (signType === SignType.GESTURE) {
      statistics.gestureCount++;
    }
    if (isOtherAccount) {
      statistics.otherAccountCount++;
    }
    PreferencesStore.writeString(SIGN_STATISTICS_KEY_PREFIX + account.username, JSON.stringify(statistics));
  }

  private normalizedStatisticsCount(value: number): number {
    return Number.isInteger(value) && value >= 0 ? value : 0;
  }

  async login(username: string, password: string): Promise<Result<Account>> {
    const trimmedUsername: string = username.trim();
    const profileKey: string = 'other:' + trimmedUsername;
    const identity: ClientDeviceProfile = this.getSelfDeviceIdentity();
    const userAgent: string = this.configuredUserAgent(profileKey, identity.deviceModel, identity.uniqueId);
    const configuration: ClientConfiguration = this.getClientConfiguration(profileKey);
    const device: ClientDeviceProfile = {
      deviceCode: identity.deviceCode,
      uniqueId: identity.uniqueId,
      deviceModel: identity.deviceModel,
      userAgent: userAgent,
      appProfileId: configuration.appProfileId,
      packageName: this.configuredPackageName(profileKey)
    };
    const client: HttpClient = new HttpClient(new CookieJar(SELF_COOKIE_KEY), userAgent);
    if (configuration.fid > 0) {
      client.cookieJar.updateFid(configuration.fid);
    }
    const loginApi: ChaoxingApi = new ChaoxingApi(client, device);
    const result: Result<Account> = await loginApi.login(trimmedUsername, password);
    if (result.isSuccess && result.data !== null) {
      const account: Account = result.data;
      account.fid = this.configuredFid(profileKey, account.fid);
      loginApi.client.cookieJar.updateFid(account.fid);
      PreferencesStore.writeString(ACCOUNT_KEY, JSON.stringify(account));
      PreferencesStore.writeString(SELF_ENCRYPTED_PASSWORD_KEY, aesEncryptBase64(password, TRANSFER_KEY));
      this.apiInstance = null;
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
      updated.fid = this.configuredFid('self', updated.fid);
      this.api.client.cookieJar.updateFid(updated.fid);
      return updated;
    });
  }

  logout(): void {
    this.endCloneSession();
    this.api.logout();
    this.apiInstance = null;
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
    PreferencesStore.clear();
    this.apiInstance = null;
    this.resetCourseData();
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
      userAgent: this.configuredUserAgent('self', deviceModel, uniqueId),
      appProfileId: this.getClientConfiguration('self').appProfileId,
      packageName: this.configuredPackageName('self')
    };
  }

  private configuredPackageName(profileKey: string): string {
    const configuration: ClientConfiguration = this.getClientConfiguration(profileKey);
    if (configuration.customPackageName.length > 0) {
      return configuration.customPackageName;
    }
    for (const profile of CLIENT_APP_PROFILES) {
      if (profile.id === configuration.appProfileId) {
        return profile.packageName;
      }
    }
    return CLIENT_APP_PROFILES[0].packageName;
  }

  getPreferredIds(profileKey: string = 'self'): Set<number> {
    const raw: string = PreferencesStore.readString(this.preferredStorageKey(profileKey), '');
    const ids: Set<number> = new Set<number>();
    if (raw.length === 0) {
      return ids;
    }
    const parts: string[] = raw.split(',');
    for (const part of parts) {
      if (part.trim().length === 0) {
        continue;
      }
      const value: number = Number(part);
      if (Number.isInteger(value) && value > 0) {
        ids.add(value);
      }
    }
    return ids;
  }

  private preferredStorageKey(profileKey: string = 'self'): string {
    let phoneNumber: string = 'self';
    if (profileKey === 'self') {
      const account: Account | null = this.getAccount();
      phoneNumber = account !== null ? account.username : 'self';
    } else if (profileKey.startsWith('other:')) {
      phoneNumber = profileKey.substring(6);
    }
    return PREFERRED_KEY_PREFIX + phoneNumber;
  }

  togglePreferred(classIds: number[], profileKey: string = 'self'): void {
    if (classIds.length === 0) {
      return;
    }
    const validClassIds: number[] = classIds.filter((classId: number): boolean =>
      Number.isInteger(classId) && classId > 0);
    if (validClassIds.length === 0) {
      return;
    }
    const ids: Set<number> = this.getPreferredIds(profileKey);
    let isAnyClassPreferred: boolean = false;
    for (const classId of validClassIds) {
      if (ids.has(classId)) {
        isAnyClassPreferred = true;
        break;
      }
    }
    if (isAnyClassPreferred) {
      for (const classId of validClassIds) {
        ids.delete(classId);
      }
    } else {
      for (const classId of validClassIds) {
        ids.add(classId);
      }
    }
    const parts: string[] = [];
    ids.forEach((value: number): void => {
      parts.push(value.toString());
    });
    PreferencesStore.writeString(this.preferredStorageKey(profileKey), parts.join(','));
    if (this.coursesCache !== null) {
      for (const course of this.coursesCache) {
        if (validClassIds.includes(course.classId)) {
          course.isPreferred = ids.has(course.classId);
        }
      }
    }
  }

  private migratePreferredCourseIds(courses: Course[], profileKey: string = 'self'): Set<number> {
    const preferredClassIds: Set<number> = this.getPreferredIds(profileKey);
    const rawLegacyClassIds: string = PreferencesStore.readString(LEGACY_PREFERRED_CLASS_KEY, '');
    for (const part of rawLegacyClassIds.split(',')) {
      const value: number = Number(part);
      if (part.trim().length > 0 && Number.isInteger(value)) {
        preferredClassIds.add(value);
      }
    }
    const rawLegacy: string = PreferencesStore.readString(LEGACY_PREFERRED_COURSE_KEY, '');
    if (rawLegacy.length === 0 && rawLegacyClassIds.length === 0) {
      return preferredClassIds;
    }
    const legacyCourseIds: Set<number> = new Set<number>();
    for (const part of rawLegacy.split(',')) {
      if (part.trim().length === 0) {
        continue;
      }
      const value: number = Number(part);
      if (!Number.isNaN(value) && Number.isInteger(value)) {
        legacyCourseIds.add(value);
      }
    }
    for (const course of courses) {
      if (course.classId > 0 && legacyCourseIds.has(course.courseId)) {
        preferredClassIds.add(course.classId);
      }
    }
    const preferredParts: string[] = [];
    preferredClassIds.forEach((value: number): void => {
      preferredParts.push(value.toString());
    });
    PreferencesStore.writeString(this.preferredStorageKey(profileKey), preferredParts.join(','));
    PreferencesStore.writeString(LEGACY_PREFERRED_CLASS_KEY, '');
    PreferencesStore.writeString(LEGACY_PREFERRED_COURSE_KEY, '');
    return preferredClassIds;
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
      isObsoleteSession: raw.isObsoleteSession ?? false,
      schoolUnits: this.normalizeSchoolUnits(raw.schoolUnits)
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
      fid: this.configuredFid('other:' + user.phoneNumber, user.fid),
      schoolName: user.schoolName,
      avatarUrl: user.avatarUrl,
      clientId: user.clientId,
      imEncryptedPassword: user.imEncryptedPassword,
      uid: user.uid,
      schoolUnits: user.schoolUnits ?? []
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
      isSelf: false,
      isObsoleteSession: user.isObsoleteSession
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
        isSelf: true,
        isObsoleteSession: false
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
    const httpClient: HttpClient = new HttpClient(jar,
      this.configuredUserAgent(profile.key, profile.deviceModel, profile.uniqueId));
    httpClient.cookieJar.updateFid(profile.account.fid);
    return httpClient;
  }

  createApiForProfile(profileKey: string): ChaoxingApi | null {
    if (profileKey === 'self') {
      return this.api;
    }
    if (!profileKey.startsWith('other:')) {
      return null;
    }
    const user: OtherUser | null = this.getOtherUserByPhone(profileKey.substring(6));
    return user !== null ? this.createOtherApi(user) : null;
  }

  createOtherApi(user: OtherUser): ChaoxingApi {
    const profile: SignAccountProfile = this.otherUserToProfile(user);
    const client: HttpClient = this.createClientForProfile(profile);
    const device: ClientDeviceProfile = {
      deviceCode: user.deviceCode,
      uniqueId: user.uniqueId,
      deviceModel: user.deviceModel,
      userAgent: this.configuredUserAgent(profile.key, user.deviceModel, user.uniqueId),
      appProfileId: this.getClientConfiguration(profile.key).appProfileId,
      packageName: this.configuredPackageName(profile.key)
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
      const profileKey: string = 'other:' + trimmedPhone;
      const userAgent: string = this.configuredUserAgent(profileKey, deviceModel, uniqueId);
      const client: HttpClient = new HttpClient(jar, userAgent);
      const device: ClientDeviceProfile = {
        deviceCode: deviceCode,
        uniqueId: uniqueId,
        deviceModel: deviceModel,
        userAgent: userAgent,
        appProfileId: this.getClientConfiguration(profileKey).appProfileId,
        packageName: this.configuredPackageName(profileKey)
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
        isObsoleteSession: false,
        schoolUnits: account.schoolUnits ?? []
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
      const profileKey: string = 'other:' + link.phoneNumber;
      const userAgent: string = this.configuredUserAgent(profileKey, deviceModel, uniqueId);
      const client: HttpClient = new HttpClient(jar, userAgent);
      const device: ClientDeviceProfile = {
        deviceCode: deviceCode,
        uniqueId: uniqueId,
        deviceModel: deviceModel,
        userAgent: userAgent,
        appProfileId: this.getClientConfiguration(profileKey).appProfileId,
        packageName: this.configuredPackageName(profileKey)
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
        isObsoleteSession: false,
        schoolUnits: account.schoolUnits ?? []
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
      api.client.cookieJar.updateFid(this.configuredFid('other:' + phoneNumber, account.fid));
      user.displayName = account.displayName;
      user.puid = account.puid;
      user.fid = account.fid;
      user.schoolName = account.schoolName;
      user.avatarUrl = account.avatarUrl;
      user.clientId = account.clientId;
      user.imEncryptedPassword = account.imEncryptedPassword;
      user.uid = account.uid;
      user.schoolUnits = account.schoolUnits ?? [];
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
    if (this.cloneProfileKey === 'other:' + phoneNumber) {
      this.endCloneSession();
    }
    const users: OtherUser[] = this.getOtherUsers();
    const kept: OtherUser[] = [];
    for (const user of users) {
      if (user.phoneNumber !== phoneNumber) {
        kept.push(user);
      }
    }
    this.saveOtherUsers(kept);
    PreferencesStore.writeString(cookieKeyForPhone(phoneNumber), '');
    PreferencesStore.writeString(this.clientConfigurationStorageKey('other:' + phoneNumber), '');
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

  async loadCourses(isForceRefresh: boolean = false, profileKey: string = 'self'): Promise<Result<Course[]>> {
    if (profileKey !== 'self') {
      return this.loadCoursesForProfile(profileKey);
    }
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

  private async loadCoursesForProfile(profileKey: string): Promise<Result<Course[]>> {
    const api: ChaoxingApi | null = this.createApiForProfile(profileKey);
    if (api === null) {
      return Result.failure<Course[]>(I18n.t('error_user_not_found'));
    }
    const result: Result<Course[]> = await safeCall<Course[]>(async (): Promise<Course[]> => {
      const response: Result<Course[]> = await api.fetchCourses();
      requirePredictable(response.isSuccess && response.data !== null, response.error);
      const courses: Course[] = response.data as Course[];
      const preferredIds: Set<number> = this.migratePreferredCourseIds(courses, profileKey);
      for (const course of courses) {
        course.isPreferred = preferredIds.has(course.classId);
      }
      return courses;
    });
    return result.isSuccess && result.data !== null ? Result.ok<Course[]>(this.copyCourses(result.data)) : result;
  }

  private async requestCourses(version: number): Promise<Result<Course[]>> {
    const result: Result<Course[]> = await safeCall<Course[]>(async (): Promise<Course[]> => {
      const response: Result<Course[]> = await this.api.fetchCourses();
      requirePredictable(response.isSuccess && response.data !== null, response.error);
      const courses: Course[] = response.data as Course[];
      const preferredIds: Set<number> = this.migratePreferredCourseIds(courses, 'self');
      for (const course of courses) {
        course.isPreferred = preferredIds.has(course.classId);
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

  async loadActivities(courses: Course[], profileKey: string = 'self'): Promise<Result<SignActivity[]>> {
    const results: Result<SignActivity[]>[] = courses.map((): Result<SignActivity[]> => Result.failure<SignActivity[]>(''));
    const api: ChaoxingApi | null = this.createApiForProfile(profileKey);
    if (api === null) {
      return Result.failure<SignActivity[]>(I18n.t('error_user_not_found'));
    }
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
