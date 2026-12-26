import { http } from '@kit.NetworkKit';
import { util } from '@kit.ArkTS';
import { Account, SignActivity } from '../model/Entities';
import { ChaoxingPredictableException, requirePredictable, Result, runCatching, safeCall } from '../common/Result';
import { decodeUtf8, desDecryptHex } from '../common/CryptoUtil';
import { HttpClient } from './HttpClient';
import { I18n } from '../common/I18n';

const IM_USER_AGENT: string = 'Easemob-SDK(Android) 4.9.0.1';
const IM_APP_KEY: string = 'cx-dev#cxstudy';
const URL_IM_TOKEN: string = 'https://a1-vip6.easemob.com/cx-dev/cxstudy/token';
const URL_IM_USERS: string = 'https://a1-vip6.easemob.com/cx-dev/cxstudy/users/';
const URL_IM_ROAMING: string = 'https://a1-vip6.easecdn.com/cx-dev/cxstudy/users/';
const IM_PASSWORD_KEY: string = 'SL2(M/eD';

export interface EasemobSession {
  accessToken: string;
  username: string;
  uuid: string;
}

export interface ChatGroup {
  id: string;
  chatName: string;
  courseId: string;
  classId: string;
  courseName: string;
  imageUrl: string;
}

export interface IMSignActivityInfo {
  activeId: number;
  title: string;
  classId: string;
  courseId: string;
  courseName: string;
  startTimeTitle: string;
  activeTypeName: string;
  isUnsupportedLegacySign: boolean;
  messageTimestamp: number;
}

export function toSignActivity(info: IMSignActivityInfo): SignActivity {
  const courseId: number = Number(info.courseId);
  const classId: number = Number(info.classId);
  const activeTypeName: string = info.activeTypeName;
  const lower: string = activeTypeName.toLowerCase();
  let otherId: string = '';
  if (activeTypeName.includes('二维码') || activeTypeName.includes('扫码') || lower.includes('qr') || lower.includes('scan')) {
    otherId = '2';
  } else if (activeTypeName.includes('位置') || lower.includes('location') || lower.includes('gps')) {
    otherId = '4';
  } else if (activeTypeName.includes('拍照') || activeTypeName.includes('照片') || lower.includes('photo') ||
    lower.includes('picture')) {
    otherId = '0';
  } else if (activeTypeName.includes('手势') || lower.includes('gesture')) {
    otherId = '3';
  } else if (activeTypeName.includes('签到码') || activeTypeName.includes('密码') || activeTypeName.includes('编码') ||
    lower.includes('password') || lower.includes('sign code') || lower.includes('code')) {
    otherId = '5';
  }
  const messageTimestamp: number = info.messageTimestamp > 0 && info.messageTimestamp < 1000000000000 ?
    info.messageTimestamp * 1000 : info.messageTimestamp;
  const parsedStartTime: number | null = parseStartTimeText(info.startTimeTitle, messageTimestamp);
  const startTime: number = parsedStartTime !== null ? parsedStartTime : Date.now();
  return {
    id: info.activeId,
    name: info.title,
    courseId: Number.isInteger(courseId) && courseId > 0 ? courseId : 0,
    classId: Number.isInteger(classId) && classId > 0 ? classId : 0,
    courseName: info.courseName,
    startTime: startTime,
    endTime: startTime + 20 * 60 * 1000,
    status: 1,
    userStatus: 0,
    otherId: otherId,
    activeType: 0,
    type: 2,
    nameFour: '',
    ext: ''
  };
}

interface EasemobTokenUser {
  uuid?: string;
  username?: string;
}

interface EasemobTokenResponse {
  access_token?: string;
  user?: EasemobTokenUser;
  error?: string;
  error_description?: string;
}

interface EasemobGroupItem {
  id?: string | number;
  name?: string;
  description?: string;
}

interface EasemobGroupsResponse {
  data?: EasemobGroupItem[];
}

interface EasemobGroupCourseInfo {
  coursename?: string;
  imageUrl?: string;
  courseid?: number | string;
  classid?: number | string;
}

interface EasemobGroupDescription {
  courseInfo?: EasemobGroupCourseInfo;
}

interface EasemobRoamingMessage {
  msg?: string;
  timestamp?: number | string;
}

interface EasemobRoamingData {
  msgs?: EasemobRoamingMessage[];
}

interface EasemobRoamingResponse {
  data?: EasemobRoamingData;
}

interface ParsedMeta {
  timestamp: number;
  body: Uint8Array | null;
}

interface ParsedMessageBody {
  toName: string;
  attachment: string;
}

interface ParsedKeyValue {
  key: string;
  stringValue: string;
}

interface AttachmentCourseInfo {
  classid?: number | string;
  courseid?: number | string;
  coursename?: string;
}

interface AttachmentChatCourse {
  aid?: number | string;
  atype?: number | string;
  title?: string;
  atypeName?: string;
  subTitle?: string;
  courseInfo?: AttachmentCourseInfo | null;
}

interface AttachmentPayload {
  attachmentType?: number | string;
  att_chat_course?: AttachmentChatCourse | null;
  aid?: number | string;
  atype?: number | string;
  title?: string;
  atypeName?: string;
  subTitle?: string;
  courseInfo?: AttachmentCourseInfo | null;
}

export function resolveImPassword(imEncryptedPassword: string): string {
  if (imEncryptedPassword.length < 16) {
    return imEncryptedPassword;
  }
  if (!/^[0-9a-fA-F]+$/.test(imEncryptedPassword) || imEncryptedPassword.length % 2 !== 0) {
    return imEncryptedPassword;
  }
  const decrypted: Result<string> = runCatching<string>((): string =>
    desDecryptHex(imEncryptedPassword, IM_PASSWORD_KEY));
  if (decrypted.isSuccess && decrypted.data !== null && decrypted.data.length > 0) {
    return decrypted.data;
  }
  return imEncryptedPassword;
}

export async function fetchEasemobSession(client: HttpClient, account: Account): Promise<Result<EasemobSession>> {
  return safeCall<EasemobSession>(async (): Promise<EasemobSession> => {
    const uid: string = account.uid !== undefined && account.uid.length > 0
      ? account.uid : account.puid.toString();
    const encrypted: string = account.imEncryptedPassword !== undefined ? account.imEncryptedPassword : '';
    requirePredictable(encrypted.length > 0, I18n.t('error_im_no_credential'));
    const password: string = resolveImPassword(encrypted);
    const requestBody: string = JSON.stringify({
      'grant_type': 'password',
      'password': password,
      'username': uid
    });
    const headers: Record<string, string> = {
      'Content-Type': 'application/x-www-form-urlencoded',
      'User-Agent': IM_USER_AGENT
    };
    const raw: Result<RawBody> = await requestIm(client, URL_IM_TOKEN, http.RequestMethod.POST, requestBody, headers);
    requirePredictable(raw.isSuccess && raw.data !== null, I18n.t('error_im_login'));
    const rawTokenBody: RawBody = raw.data as RawBody;
    const parsed = runCatching<EasemobTokenResponse>((): EasemobTokenResponse =>
      JSON.parse(rawTokenBody.body) as EasemobTokenResponse);
    requirePredictable(parsed.isSuccess && parsed.data !== null, I18n.t('error_im_login'));
    const payload: EasemobTokenResponse = parsed.data as EasemobTokenResponse;
    const token: string = payload.access_token !== undefined ? payload.access_token : '';
    requirePredictable(token.length > 0, I18n.t('error_im_login'));
    const username: string = payload.user !== undefined && payload.user !== null &&
      payload.user.username !== undefined && payload.user.username.length > 0
      ? payload.user.username : uid;
    const uuid: string = payload.user !== undefined && payload.user !== null &&
      payload.user.uuid !== undefined ? payload.user.uuid : '';
    return {
      accessToken: token,
      username: username,
      uuid: uuid
    };
  });
}

interface RawBody {
  body: string;
}

async function requestIm(
  client: HttpClient,
  url: string,
  method: http.RequestMethod,
  body: string | undefined,
  headers: Record<string, string>
): Promise<Result<RawBody>> {
  const response = await client.requestRaw(url, method, body, headers);
  if (!response.isSuccess || response.data === null) {
    return Result.failure<RawBody>(response.error);
  }
  if (response.data.statusCode < 200 || response.data.statusCode >= 300) {
    return Result.failure<RawBody>(I18n.t('error_http_status', response.data.statusCode));
  }
  return Result.ok<RawBody>({ body: response.data.body });
}

export async function fetchJoinedChatGroups(
  client: HttpClient,
  session: EasemobSession
): Promise<Result<ChatGroup[]>> {
  return safeCall<ChatGroup[]>(async (): Promise<ChatGroup[]> => {
    const url: string = URL_IM_USERS + encodeURIComponent(session.username) +
      '/joined_chatgroups?detail=true&version=v3&pagenum=1&pagesize=200';
    const headers: Record<string, string> = {
      'Authorization': 'Bearer ' + session.accessToken,
      'User-Agent': IM_USER_AGENT
    };
    const raw: Result<RawBody> = await requestIm(client, url, http.RequestMethod.GET, undefined, headers);
    requirePredictable(raw.isSuccess && raw.data !== null, I18n.t('error_group_list'));
    const rawGroupsBody: RawBody = raw.data as RawBody;
    const parsed = runCatching<EasemobGroupsResponse>((): EasemobGroupsResponse =>
      JSON.parse(rawGroupsBody.body) as EasemobGroupsResponse);
    requirePredictable(parsed.isSuccess && parsed.data !== null, I18n.t('error_group_list'));
    const payload: EasemobGroupsResponse = parsed.data as EasemobGroupsResponse;
    const items: EasemobGroupItem[] = payload.data !== undefined ? payload.data : [];
    const groups: ChatGroup[] = [];
    for (const item of items) {
      const idValue: string = item.id !== undefined && item.id !== null ? String(item.id) : '';
      if (idValue.length === 0) {
        continue;
      }
      let descriptionText: EasemobGroupDescription | null = null;
      if (item.description !== undefined && item.description.length > 0) {
        const descParsed = runCatching<EasemobGroupDescription>((): EasemobGroupDescription =>
          JSON.parse(item.description as string) as EasemobGroupDescription);
        if (descParsed.isSuccess && descParsed.data !== null) {
          descriptionText = descParsed.data;
        }
      }
      const courseInfo: EasemobGroupCourseInfo | undefined = descriptionText !== null &&
        descriptionText.courseInfo !== undefined ? descriptionText.courseInfo : undefined;
      const courseName: string = courseInfo !== undefined && courseInfo.coursename !== undefined
        ? courseInfo.coursename : '';
      const imageUrl: string = courseInfo !== undefined && courseInfo.imageUrl !== undefined
        ? courseInfo.imageUrl : '';
      const courseId: string = courseInfo !== undefined && courseInfo.courseid !== undefined
        ? String(courseInfo.courseid) : '';
      const classId: string = courseInfo !== undefined && courseInfo.classid !== undefined
        ? String(courseInfo.classid) : '';
      const chatName: string = item.name !== undefined && item.name.length > 0 ? item.name : courseName;
      groups.push({
        id: idValue,
        chatName: chatName,
        courseId: courseId,
        classId: classId,
        courseName: courseName,
        imageUrl: imageUrl
      });
    }
    return groups;
  });
}

class ProtoReader {
  private bytes: Uint8Array;
  private offset: number = 0;

  constructor(bytes: Uint8Array) {
    this.bytes = bytes;
  }

  isAtEnd(): boolean {
    return this.offset >= this.bytes.length;
  }

  readVarint(): number {
    let result: number = 0;
    let multiplier: number = 1;
    let isDone: boolean = false;
    while (this.offset < this.bytes.length && !isDone) {
      const byte: number = this.bytes[this.offset];
      this.offset += 1;
      result += (byte & 0x7f) * multiplier;
      if ((byte & 0x80) === 0) {
        isDone = true;
      } else {
        multiplier *= 128;
        requirePredictable(multiplier <= 9007199254740992, 'invalid varint');
      }
    }
    requirePredictable(isDone, 'invalid varint');
    return result;
  }

  readBytes(length: number): Uint8Array {
    requirePredictable(length >= 0 && this.offset + length <= this.bytes.length, 'invalid protobuf');
    const slice: Uint8Array = this.bytes.slice(this.offset, this.offset + length);
    this.offset += length;
    return slice;
  }

  readLengthDelimited(): Uint8Array {
    const length: number = this.readVarint();
    return this.readBytes(length);
  }

  skip(wireType: number): void {
    if (wireType === 0) {
      this.readVarint();
    } else if (wireType === 1) {
      this.readBytes(8);
    } else if (wireType === 2) {
      this.readLengthDelimited();
    } else if (wireType === 5) {
      this.readBytes(4);
    } else {
      requirePredictable(false, 'unsupported wire type');
    }
  }
}

function parseMeta(bytes: Uint8Array): ParsedMeta {
  const reader: ProtoReader = new ProtoReader(bytes);
  let timestamp: number = 0;
  let body: Uint8Array | null = null;
  while (!reader.isAtEnd()) {
    const tag: number = reader.readVarint();
    const fieldNumber: number = Math.floor(tag / 8);
    const wireType: number = tag % 8;
    if (fieldNumber === 4 && wireType === 0) {
      timestamp = reader.readVarint();
    } else if (fieldNumber === 6 && wireType === 2) {
      body = reader.readLengthDelimited();
    } else {
      reader.skip(wireType);
    }
  }
  return { timestamp: timestamp, body: body };
}

function parseJidName(bytes: Uint8Array): string {
  const reader: ProtoReader = new ProtoReader(bytes);
  let name: string = '';
  while (!reader.isAtEnd()) {
    const tag: number = reader.readVarint();
    const fieldNumber: number = Math.floor(tag / 8);
    const wireType: number = tag % 8;
    if (fieldNumber === 1 && wireType === 2) {
      name = decodeUtf8(reader.readLengthDelimited());
    } else {
      reader.skip(wireType);
    }
  }
  return name;
}

function parseKeyValue(bytes: Uint8Array): ParsedKeyValue {
  const reader: ProtoReader = new ProtoReader(bytes);
  let key: string = '';
  let stringValue: string = '';
  while (!reader.isAtEnd()) {
    const tag: number = reader.readVarint();
    const fieldNumber: number = Math.floor(tag / 8);
    const wireType: number = tag % 8;
    if (fieldNumber === 1 && wireType === 2) {
      key = decodeUtf8(reader.readLengthDelimited());
    } else if (fieldNumber === 6 && wireType === 2) {
      stringValue = decodeUtf8(reader.readLengthDelimited());
    } else {
      reader.skip(wireType);
    }
  }
  return { key: key, stringValue: stringValue };
}

function parseMessageBody(bytes: Uint8Array): ParsedMessageBody {
  const reader: ProtoReader = new ProtoReader(bytes);
  let toName: string = '';
  let attachment: string = '';
  while (!reader.isAtEnd()) {
    const tag: number = reader.readVarint();
    const fieldNumber: number = Math.floor(tag / 8);
    const wireType: number = tag % 8;
    if (fieldNumber === 3 && wireType === 2) {
      toName = parseJidName(reader.readLengthDelimited());
    } else if (fieldNumber === 5 && wireType === 2) {
      const entry: ParsedKeyValue = parseKeyValue(reader.readLengthDelimited());
      if (entry.key === 'attachment') {
        attachment = entry.stringValue;
      }
    } else {
      reader.skip(wireType);
    }
  }
  return { toName: toName, attachment: attachment };
}

function decodeBase64(base64Text: string): Uint8Array {
  const normalized: string = base64Text.replace(/-/g, '+').replace(/_/g, '/');
  let padded: string = normalized;
  while (padded.length % 4 !== 0) {
    padded += '=';
  }
  const helper: util.Base64Helper = new util.Base64Helper();
  return helper.decodeSync(padded);
}

function parseAttachmentPayload(attachmentText: string): IMSignActivityInfo {
  const parsed = runCatching<AttachmentPayload>((): AttachmentPayload =>
    JSON.parse(attachmentText) as AttachmentPayload);
  requirePredictable(parsed.isSuccess && parsed.data !== null, I18n.t('error_attachment_format'));
  const payload: AttachmentPayload = parsed.data as AttachmentPayload;
  const chatCourse: AttachmentChatCourse | undefined = payload.att_chat_course !== undefined &&
    payload.att_chat_course !== null ? payload.att_chat_course : undefined;
  requirePredictable(chatCourse !== undefined, I18n.t('error_not_course_sign'));
  const chat: AttachmentChatCourse = chatCourse as AttachmentChatCourse;
  const attachmentType: number = payload.attachmentType !== undefined ? Number(payload.attachmentType) : 0;
  requirePredictable(attachmentType === 15, I18n.t('error_not_sign_attachment'));
  const aidValue: number | string | undefined = chat.aid !== undefined ? chat.aid : payload.aid;
  requirePredictable(aidValue !== undefined && aidValue !== null, I18n.t('error_missing_active_id'));
  const activeId: number = Number(aidValue);
  requirePredictable(!isNaN(activeId) && activeId !== 0, I18n.t('error_missing_active_id'));
  const atypeValue: number | string | undefined = chat.atype !== undefined ? chat.atype : payload.atype;
  const atype: number = atypeValue !== undefined && atypeValue !== null ? Number(atypeValue) : 0;
  requirePredictable(atype === 2 || atype === 74, I18n.t('error_unsupported_sign_type_msg'));
  const title: string = chat.title !== undefined && chat.title.length > 0
    ? chat.title : (payload.title !== undefined ? payload.title : '');
  const atypeName: string = chat.atypeName !== undefined && chat.atypeName.length > 0
    ? chat.atypeName : (payload.atypeName !== undefined ? payload.atypeName : '');
  const subTitle: string = chat.subTitle !== undefined && chat.subTitle.length > 0
    ? chat.subTitle : (payload.subTitle !== undefined ? payload.subTitle : '');
  const courseInfoValue: AttachmentCourseInfo | null | undefined = chat.courseInfo !== undefined
    ? chat.courseInfo : payload.courseInfo;
  let isUnsupportedLegacySign: boolean = false;
  let courseId: string = '';
  let classId: string = '';
  let courseName: string = '';
  if (courseInfoValue === undefined || courseInfoValue === null) {
    isUnsupportedLegacySign = true;
  } else {
    const info: AttachmentCourseInfo = courseInfoValue as AttachmentCourseInfo;
    courseId = info.courseid !== undefined ? String(info.courseid) : '';
    classId = info.classid !== undefined ? String(info.classid) : '';
    courseName = info.coursename !== undefined ? info.coursename : '';
  }
  return {
    activeId: activeId,
    title: title,
    classId: classId,
    courseId: courseId,
    courseName: courseName,
    startTimeTitle: subTitle,
    activeTypeName: atypeName,
    isUnsupportedLegacySign: isUnsupportedLegacySign,
    messageTimestamp: 0
  };
}

function decodeSignMessage(base64Text: string, fallbackTimestamp: number): IMSignActivityInfo {
  const bytes: Uint8Array = decodeBase64(base64Text);
  const meta: ParsedMeta = parseMeta(bytes);
  requirePredictable(meta.body !== null, I18n.t('error_missing_message_body'));
  const body: ParsedMessageBody = parseMessageBody(meta.body as Uint8Array);
  requirePredictable(body.attachment.length > 0, I18n.t('error_missing_sign_attachment'));
  const info: IMSignActivityInfo = parseAttachmentPayload(body.attachment);
  info.messageTimestamp = meta.timestamp > 0 ? meta.timestamp : fallbackTimestamp;
  return info;
}

function parseStartTimeText(title: string, fallbackTimestamp: number): number | null {
  if (title.length === 0) {
    return null;
  }
  const referenceDate: Date = new Date(fallbackTimestamp > 0 ? fallbackTimestamp : Date.now());
  const fullMatch: RegExpExecArray | null =
    /(\d{4})[-/年](\d{1,2})[-/月](\d{1,2})日?\s*(\d{1,2}):(\d{2})/.exec(title);
  if (fullMatch !== null) {
    return new Date(Number(fullMatch[1]), Number(fullMatch[2]) - 1, Number(fullMatch[3]),
      Number(fullMatch[4]), Number(fullMatch[5])).getTime();
  }
  const monthDayMatch: RegExpExecArray | null =
    /(\d{1,2})[-/月](\d{1,2})日?\s*(\d{1,2}):(\d{2})/.exec(title);
  if (monthDayMatch !== null) {
    return new Date(referenceDate.getFullYear(), Number(monthDayMatch[1]) - 1, Number(monthDayMatch[2]),
      Number(monthDayMatch[3]), Number(monthDayMatch[4])).getTime();
  }
  const todayMatch: RegExpExecArray | null = /(?:今天|today)\s*(\d{1,2}):(\d{2})/i.exec(title);
  if (todayMatch !== null) {
    return new Date(referenceDate.getFullYear(), referenceDate.getMonth(), referenceDate.getDate(),
      Number(todayMatch[1]), Number(todayMatch[2])).getTime();
  }
  const yesterdayMatch: RegExpExecArray | null = /(?:昨天|yesterday)\s*(\d{1,2}):(\d{2})/i.exec(title);
  if (yesterdayMatch !== null) {
    const yesterday: Date = new Date(referenceDate.getFullYear(), referenceDate.getMonth(),
      referenceDate.getDate() - 1, Number(yesterdayMatch[1]), Number(yesterdayMatch[2]));
    return yesterday.getTime();
  }
  return null;
}

function sortTimestampOf(info: IMSignActivityInfo): number {
  const parsed: number | null = parseStartTimeText(info.startTimeTitle, info.messageTimestamp);
  if (parsed !== null) {
    return parsed;
  }
  return info.messageTimestamp;
}

export async function fetchGroupSignActivities(
  client: HttpClient,
  session: EasemobSession,
  groupId: string
): Promise<Result<IMSignActivityInfo[]>> {
  return safeCall<IMSignActivityInfo[]>(async (): Promise<IMSignActivityInfo[]> => {
    requirePredictable(groupId.length > 0, I18n.t('error_group_not_found'));
    const url: string = URL_IM_ROAMING + encodeURIComponent(session.username) + '/messageroaming';
    const headers: Record<string, string> = {
      'Authorization': 'Bearer ' + session.accessToken,
      'Content-Type': 'text/plain;charset=UTF-8',
      'User-Agent': IM_USER_AGENT
    };
    const requestBody: string = JSON.stringify({
      'end': '-1',
      'queue': groupId + '@conference.easemob.com',
      'start': '-1'
    });
    const raw: Result<RawBody> = await requestIm(client, url, http.RequestMethod.POST, requestBody, headers);
    requirePredictable(raw.isSuccess && raw.data !== null, I18n.t('error_group_messages'));
    const rawRoamingBody: RawBody = raw.data as RawBody;
    const parsed = runCatching<EasemobRoamingResponse>((): EasemobRoamingResponse =>
      JSON.parse(rawRoamingBody.body) as EasemobRoamingResponse);
    requirePredictable(parsed.isSuccess && parsed.data !== null, I18n.t('error_group_messages'));
    const payload: EasemobRoamingResponse = parsed.data as EasemobRoamingResponse;
    const messages: EasemobRoamingMessage[] = payload.data !== undefined && payload.data.msgs !== undefined
      ? payload.data.msgs : [];
    const activityMap: Map<number, IMSignActivityInfo> = new Map<number, IMSignActivityInfo>();
    for (const message of messages) {
      if (message.msg === undefined || message.msg.length === 0) {
        continue;
      }
      const fallbackTimestamp: number = message.timestamp !== undefined ? Number(message.timestamp) : 0;
      const decoded = runCatching<IMSignActivityInfo>((): IMSignActivityInfo =>
        decodeSignMessage(message.msg as string, isNaN(fallbackTimestamp) ? 0 : fallbackTimestamp));
      if (!decoded.isSuccess || decoded.data === null) {
        continue;
      }
      const info: IMSignActivityInfo = decoded.data;
      const existing: IMSignActivityInfo | undefined = activityMap.get(info.activeId);
      if (existing === undefined || info.messageTimestamp > existing.messageTimestamp) {
        activityMap.set(info.activeId, info);
      }
    }
    const result: IMSignActivityInfo[] = [];
    activityMap.forEach((value: IMSignActivityInfo) => {
      result.push(value);
    });
    result.sort((left: IMSignActivityInfo, right: IMSignActivityInfo): number => {
      const leftTime: number = sortTimestampOf(left);
      const rightTime: number = sortTimestampOf(right);
      if (leftTime !== rightTime) {
        return rightTime - leftTime;
      }
      return right.messageTimestamp - left.messageTimestamp;
    });
    return result;
  });
}
