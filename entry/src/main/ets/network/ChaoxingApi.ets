import { HttpClient } from './HttpClient';
import { aesEncryptBase64 } from '../common/CryptoUtil';
import { Account, Course, SchoolUnit, SignActivity } from '../model/Entities';
import { Result, requirePredictable, runCatching, safeCall } from '../common/Result';
import { buildEncryptedDeviceInfo, ClientDeviceProfile } from './ChaoxingDeviceInfo';
import { I18n } from '../common/I18n';
import { Logger } from '../common/Logger';

export const TRANSFER_KEY: string = 'u2oh6Vu^HWe4_AES';
const URL_LOGIN: string = 'https://passport2.chaoxing.com/fanyalogin';
const URL_USER_INFO: string = 'https://sso.chaoxing.com/apis/login/userLogin4Uname.do';
const URL_COURSE_LIST: string = 'https://mooc1-api.chaoxing.com/mycourse/backclazzdata?view=json&rss=1';
const URL_ACTIVITY_LIST: string = 'https://mobilelearn.chaoxing.com/v2/apis/active/student/activelist?fid=0&showNotStartedActive=0';

interface LoginResponse {
  status: boolean;
  msg2: string;
  error: string;
}

interface UnitConfigInfo {
  fid: number;
  schoolname: string;
}

interface ImAccountInfo {
  username?: string;
  password?: string;
}

interface AccountInfo {
  imAccount?: ImAccountInfo;
}

interface UserInfoResponse {
  fid: number;
  schoolname: string;
  name: string;
  puid: number;
  uid?: string;
  clientId?: string;
  pic?: string;
  unitConfigInfos?: UnitConfigInfo[];
  accountInfo: AccountInfo;
}

interface UserInfoEnvelope {
  msg: UserInfoResponse;
}

interface ClientIdResponse {
  clientId?: string;
  msg?: ClientIdHolder;
}

interface ClientIdHolder {
  clientId?: string;
}

interface CourseDataItem {
  id: number;
  name: string;
  teacherfactor?: string;
  imageurl?: string;
  schools?: string;
}

interface CourseDataContainer {
  data?: CourseDataItem[];
}

interface CourseContent {
  id: number;
  course?: CourseDataContainer;
}

interface CourseChannel {
  cataName?: string;
  content?: CourseContent;
}

interface CourseListResponse {
  result: number;
  channelList?: CourseChannel[];
}

interface ActivityItem {
  id: number;
  nameOne: string;
  startTime: number;
  endTime: number;
  status: number;
  userStatus: number;
  type: number;
  activeType: number;
  otherId: string | number;
  nameFour: string;
}

interface ActivityListData {
  activeList: ActivityItem[];
  ext: string;
}

interface ActivityListResponse {
  data: ActivityListData;
}

export class ChaoxingApi {
  readonly client: HttpClient;
  private readonly deviceProfile: ClientDeviceProfile | null;

  constructor(client?: HttpClient, deviceProfile?: ClientDeviceProfile) {
    this.client = client !== undefined ? client : new HttpClient();
    this.deviceProfile = deviceProfile !== undefined ? deviceProfile : null;
  }

  async login(username: string, password: string): Promise<Result<Account>> {
    return this.performLogin(username, password, false);
  }

  async loginWithEncryptedPassword(username: string, encryptedPassword: string): Promise<Result<Account>> {
    return this.performLogin(username, encryptedPassword, true);
  }

  private async performLogin(username: string, passwordValue: string, isPasswordEncrypted: boolean): Promise<Result<Account>> {
    return safeCall<Account>(async (): Promise<Account> => {
      const trimmedUsername: string = username.trim();
      requirePredictable(trimmedUsername.length > 0, I18n.t('error_enter_username'));
      requirePredictable(passwordValue.length > 0, I18n.t('error_enter_password'));
      const encryptedUsername: string = aesEncryptBase64(trimmedUsername, TRANSFER_KEY);
      const encryptedPassword: string = isPasswordEncrypted
        ? passwordValue
        : aesEncryptBase64(passwordValue, TRANSFER_KEY);
      const form: Record<string, string> = {
        'fid': '-1',
        'uname': encryptedUsername,
        'password': encryptedPassword,
        'refer': 'https://i.chaoxing.com',
        't': 'true',
        'forbidotherlogin': '0',
        'validate': '',
        'doubleFactorLogin': '0',
        'independentId': '0',
        'independentNameId': '0'
      };
      const raw: Result<string> = await this.client.postForm(URL_LOGIN, form);
      requirePredictable(raw.isSuccess, raw.error);
      const parsedLogin = runCatching<LoginResponse>((): LoginResponse => JSON.parse(raw.data as string) as LoginResponse);
      requirePredictable(parsedLogin.isSuccess && parsedLogin.data !== null, I18n.t('error_login_parse'));
      const response: LoginResponse = parsedLogin.data as LoginResponse;
      const isMsg2Present: boolean = typeof response.msg2 === 'string' && response.msg2.length > 0;
      const isErrorPresent: boolean = typeof response.error === 'string' && response.error.length > 0;
      const message: string = isMsg2Present
        ? response.msg2
        : (isErrorPresent ? response.error : I18n.t('error_login_failed'));
      requirePredictable(response.status === true, message);
      return this.fetchAccount(trimmedUsername);
    });
  }

  async fetchAccount(username: string): Promise<Account> {
    const raw: Result<string> = await this.client.get(URL_USER_INFO);
    requirePredictable(raw.isSuccess, raw.error);
    const parsedEnvelope = runCatching<UserInfoEnvelope>((): UserInfoEnvelope =>
      JSON.parse(raw.data as string) as UserInfoEnvelope);
    requirePredictable(parsedEnvelope.isSuccess && parsedEnvelope.data !== null, I18n.t('error_user_info_failed'));
    const envelope: UserInfoEnvelope = parsedEnvelope.data as UserInfoEnvelope;
    const response: UserInfoResponse | undefined = envelope.msg;
    requirePredictable(response !== undefined && response !== null && typeof response.puid === 'number' && response.puid > 0,
      I18n.t('error_user_info_failed'));
    const userInfo: UserInfoResponse = response as UserInfoResponse;
    let avatarUrl: string = 'https://photo.chaoxing.com/p/' + userInfo.puid + '_120?flag=1&psize=120_120c&ext=jpg';
    const pic: string = typeof userInfo.pic === 'string' ? userInfo.pic : '';
    if (pic.length > 0) {
      avatarUrl = pic.replace(/^http:\/\//, 'https://');
    }
    let imEncryptedPassword: string = '';
    if (userInfo.accountInfo !== undefined && userInfo.accountInfo !== null &&
      userInfo.accountInfo.imAccount !== undefined && userInfo.accountInfo.imAccount !== null &&
      typeof userInfo.accountInfo.imAccount.password === 'string') {
      imEncryptedPassword = userInfo.accountInfo.imAccount.password as string;
    }
    const rawName: string = typeof userInfo.name === 'string' ? userInfo.name : '';
    const rawSchoolName: string = typeof userInfo.schoolname === 'string' ? userInfo.schoolname : '';
    const rawClientId: string = typeof userInfo.clientId === 'string' ? userInfo.clientId : '';
    const rawUid: string = typeof userInfo.uid === 'string' ? userInfo.uid : '';
    const account: Account = {
      username: username,
      displayName: rawName.length > 0 ? rawName : username,
      puid: userInfo.puid,
      fid: userInfo.fid,
      schoolName: rawSchoolName.length > 0 ? rawSchoolName : I18n.t('common_unknown_school'),
      avatarUrl: avatarUrl,
      clientId: rawClientId,
      imEncryptedPassword: imEncryptedPassword,
      uid: rawUid.length > 0 ? rawUid : userInfo.puid.toString(),
      schoolUnits: (Array.isArray(userInfo.unitConfigInfos) ? userInfo.unitConfigInfos : []).map((unit: UnitConfigInfo): SchoolUnit => ({
        fid: unit.fid,
        schoolName: unit.schoolname ?? ''
      }))
    };
    const fetchedClientId: string = await this.fetchClientId();
    if (fetchedClientId.length > 0) {
      account.clientId = fetchedClientId;
    }
    this.client.cookieJar.updateFid(account.fid);
    return account;
  }

  async fetchClientId(): Promise<string> {
    if (this.deviceProfile === null) {
      return '';
    }
    const encryptedInfo: string = buildEncryptedDeviceInfo(this.deviceProfile.uniqueId, this.deviceProfile.deviceModel,
      this.deviceProfile.appProfileId ?? 'default', this.deviceProfile.packageName ?? '');
    const raw: Result<string> = await this.client.postForm(URL_USER_INFO, { 'data': encryptedInfo });
    if (!raw.isSuccess || raw.data === null) {
      return '';
    }
    const parsed = runCatching<ClientIdResponse>((): ClientIdResponse => JSON.parse(raw.data as string) as ClientIdResponse);
    if (!parsed.isSuccess || parsed.data === null) {
      return '';
    }
    const payload: ClientIdResponse = parsed.data;
    if (payload.msg !== undefined && payload.msg !== null && payload.msg.clientId !== undefined) {
      return payload.msg.clientId;
    }
    return payload.clientId !== undefined ? payload.clientId : '';
  }

  async fetchCourses(): Promise<Result<Course[]>> {
    return safeCall<Course[]>(async (): Promise<Course[]> => {
      const firstCourses: Course[] = await this.fetchCoursesOnce();
      if (firstCourses.length > 0) {
        return firstCourses;
      }
      Logger.warn('Course list was empty, retrying once');
      await new Promise<void>((resolve: () => void): void => {
        setTimeout(resolve, 350);
      });
      const retryCourses: Course[] = await this.fetchCoursesOnce();
      Logger.info('Course list retry returned ' + retryCourses.length + ' courses');
      return retryCourses;
    });
  }

  private async fetchCoursesOnce(): Promise<Course[]> {
    const raw: Result<string> = await this.client.get(URL_COURSE_LIST);
    requirePredictable(raw.isSuccess, raw.error);
    const parsed = runCatching<CourseListResponse>((): CourseListResponse => JSON.parse(raw.data as string) as CourseListResponse);
    requirePredictable(parsed.isSuccess && parsed.data !== null, I18n.t('error_course_list'));
    const response: CourseListResponse = parsed.data as CourseListResponse;
    requirePredictable(response.result === 1, I18n.t('error_course_list'));
    const channels: CourseChannel[] = response.channelList ?? [];
    const courses: Course[] = [];
    const courseKeys: Set<string> = new Set<string>();
    for (const channel of channels) {
      if (channel.content === undefined || channel.content.course === undefined) {
        continue;
      }
      const items: CourseDataItem[] = channel.content.course.data ?? [];
      if (items.length === 0) {
        continue;
      }
      const item: CourseDataItem = items[0];
      const courseKey: string = String(item.id) + '_' + String(channel.content.id);
      if (courseKeys.has(courseKey)) {
        continue;
      }
      courseKeys.add(courseKey);
      courses.push({
        courseId: item.id,
        classId: channel.content.id,
        courseName: item.name,
        teacherName: item.teacherfactor ?? '',
        className: channel.cataName ?? '',
        imageUrl: item.imageurl ?? '',
        schools: item.schools ?? '',
        isPreferred: false
      });
    }
    return courses;
  }

  async fetchActivities(courseId: number, classId: number, courseName: string): Promise<Result<SignActivity[]>> {
    const url: string = URL_ACTIVITY_LIST + '&courseId=' + courseId + '&classId=' + classId;
    return safeCall<SignActivity[]>(async (): Promise<SignActivity[]> => {
      const raw: Result<string> = await this.client.get(url);
      requirePredictable(raw.isSuccess, raw.error);
      const response: ActivityListResponse = JSON.parse(raw.data as string) as ActivityListResponse;
      const items: ActivityItem[] = response.data?.activeList ?? [];
      const sharedExt: string = response.data?.ext ?? '';
      const activities: SignActivity[] = [];
      for (const item of items) {
        if (item.type !== 2 && item.type !== 74) {
          continue;
        }
        const rawOtherId: string | number | undefined = item.otherId;
        activities.push({
          id: item.id,
          name: item.nameOne,
          courseId: courseId,
          classId: classId,
          courseName: courseName,
          startTime: item.startTime,
          endTime: item.endTime ?? 0,
          status: item.status,
          userStatus: item.userStatus,
          otherId: rawOtherId !== undefined && rawOtherId !== null ? String(rawOtherId) : '',
          activeType: item.activeType ?? 0,
          type: item.type,
          nameFour: item.nameFour ?? '',
          ext: sharedExt
        });
      }
      activities.sort((left: SignActivity, right: SignActivity): number => right.startTime - left.startTime);
      return activities;
    });
  }

  logout(): void {
    this.client.cookieJar.clear();
  }
}
