import { SignActivity } from '../model/Entities';
import { SignInfoData } from '../model/SignModels';
import { requirePredictable, Result, runCatching, safeCall } from '../common/Result';
import { HttpClient } from './HttpClient';
import { I18n } from '../common/I18n';

const NO_SIGN_OFF_EVENT: number = 4999;
const URL_ACTIVE_INFO: string = 'https://mobilelearn.chaoxing.com/v2/apis/active/getPPTActiveInfo?activeId=';

export enum SignOutState {
  COMMON = 0,
  SIGN_OUT = 1,
  SIGN_OUT_PUBLISHED = 2,
  SIGN_OUT_UNPUBLISHED = 3
}

export interface SignOutRedirectInfo {
  state: SignOutState;
  tip: string;
  buttonText: string;
  isActionEnabled: boolean;
  targetActiveId: number;
}

interface PPTActiveInfoData {
  name?: string;
  otherId?: number | string;
  starttime?: number | string;
  endTime?: number | string;
}

interface PPTActiveInfoResponse {
  data?: PPTActiveInfoData;
}

function normalizeId(value: number | undefined | null): number {
  if (value === undefined || value === null || value <= 0 || value === NO_SIGN_OFF_EVENT) {
    return 0;
  }
  return value;
}

function toNumber(value: number | string | undefined | null, fallback: number): number {
  if (value === undefined || value === null) {
    return fallback;
  }
  const parsed: number = Number(value);
  return isNaN(parsed) ? fallback : parsed;
}

function pad2(value: number): string {
  return value < 10 ? '0' + value.toString() : value.toString();
}

export function formatSignOutTimestamp(timestampValue: number): string {
  let timestamp: number = timestampValue;
  if (timestamp < 100000000000) {
    timestamp = timestamp * 1000;
  }
  const date: Date = new Date(timestamp);
  return date.getFullYear().toString() + '-' + pad2(date.getMonth() + 1) + '-' + pad2(date.getDate()) + ' ' +
    pad2(date.getHours()) + ':' + pad2(date.getMinutes()) + ':' + pad2(date.getSeconds());
}

export function buildSignOutRedirectInfo(info: SignInfoData): SignOutRedirectInfo {
  const signInId: number = normalizeId(info.signInId);
  if (signInId > 0) {
    return {
      state: SignOutState.SIGN_OUT,
      tip: I18n.t('signout_tip_main'),
      buttonText: I18n.t('signout_button_main'),
      isActionEnabled: true,
      targetActiveId: signInId
    };
  }
  const signOutPublishTimeStamp: number = info.signOutPublishTimeStamp !== undefined
    ? info.signOutPublishTimeStamp : 0;
  const signOutId: number = normalizeId(info.signOutId);
  if (signOutPublishTimeStamp > 0 && signOutPublishTimeStamp !== NO_SIGN_OFF_EVENT) {
    if (signOutId > 0) {
      return {
        state: SignOutState.SIGN_OUT_PUBLISHED,
        tip: I18n.t('signout_tip_published'),
        buttonText: I18n.t('signout_button_published'),
        isActionEnabled: true,
        targetActiveId: signOutId
      };
    }
    return {
      state: SignOutState.SIGN_OUT_UNPUBLISHED,
      tip: I18n.t('signout_tip_unpublished', formatSignOutTimestamp(signOutPublishTimeStamp)),
      buttonText: I18n.t('signout_button_unpublished'),
      isActionEnabled: false,
      targetActiveId: 0
    };
  }
  return {
    state: SignOutState.COMMON,
    tip: '',
    buttonText: '',
    isActionEnabled: false,
    targetActiveId: 0
  };
}

export async function fetchSignOutTargetActivity(
  client: HttpClient,
  source: SignActivity,
  targetActiveId: number
): Promise<Result<SignActivity>> {
  return safeCall<SignActivity>(async (): Promise<SignActivity> => {
    requirePredictable(targetActiveId > 0, I18n.t('error_redirect_failed'));
    const raw: Result<string> = await client.get(URL_ACTIVE_INFO + targetActiveId.toString());
    requirePredictable(raw.isSuccess && raw.data !== null, I18n.t('error_redirect_failed'));
    const parsed = runCatching<PPTActiveInfoResponse>((): PPTActiveInfoResponse =>
      JSON.parse(raw.data as string) as PPTActiveInfoResponse);
    requirePredictable(parsed.isSuccess && parsed.data !== null, I18n.t('error_redirect_failed'));
    const payload: PPTActiveInfoResponse = parsed.data as PPTActiveInfoResponse;
    requirePredictable(payload.data !== undefined && payload.data !== null, I18n.t('error_redirect_failed'));
    const data: PPTActiveInfoData = payload.data as PPTActiveInfoData;
    const otherId: string = data.otherId !== undefined && data.otherId !== null ? String(data.otherId) : '';
    const now: number = Date.now();
    const activity: SignActivity = {
      id: targetActiveId,
      name: data.name !== undefined && data.name.length > 0 ? data.name : I18n.t('signout_activity_default_name'),
      courseId: source.courseId,
      classId: source.classId,
      courseName: source.courseName,
      startTime: toNumber(data.starttime, now),
      endTime: toNumber(data.endTime, now),
      status: 1,
      userStatus: 0,
      otherId: otherId,
      activeType: 0,
      type: 2,
      nameFour: '',
      ext: ''
    };
    return activity;
  });
}
