import { md5Hex, randomHex, randomUuid, rsaEncryptPkcs1Base64, sha256Hex } from '../common/CryptoUtil';

const DEVICE_MODELS: string[] = [
  'Pixel 6',
  'Pixel 7',
  'SM-G9980',
  'SM-S9080',
  'Mi 11',
  'M2102K1C',
  'OnePlus 9 Pro',
  'V2134A',
  'OPPO Find X5 Pro',
  'VIVO V2186A'
];

export interface ClientDeviceProfile {
  deviceCode: string;
  uniqueId: string;
  deviceModel: string;
  userAgent: string;
  appProfileId?: string;
  packageName?: string;
}

export interface ClientAppProfile {
  id: string;
  packageName: string;
  productId: string;
  versionName: string;
  versionCode: string;
  apiVersion: string;
  httpAgentTemplate: string;
}

const STANDARD_HTTP_AGENT_TEMPLATE: string =
  'Mozilla/5.0 (Linux; Android 12; {model} Build/V417IR; wv) AppleWebKit/537.36 (KHTML, like Gecko) ' +
  'Version/4.0 Chrome/110.0.5481.154 Mobile Safari/537.36';

export const CLIENT_APP_PROFILES: ClientAppProfile[] = [
  {
    id: 'default',
    packageName: 'com.chaoxing.mobile',
    productId: '3',
    versionName: '6.7.5',
    versionCode: '10941',
    apiVersion: '314',
    httpAgentTemplate: STANDARD_HTTP_AGENT_TEMPLATE
  },
  {
    id: 'xuezaixidian',
    packageName: 'com.chaoxing.mobile.xuezaixidian',
    productId: '1000149',
    versionName: '6.3.7',
    versionCode: '6005',
    apiVersion: '249',
    httpAgentTemplate: STANDARD_HTTP_AGENT_TEMPLATE
  },
  {
    id: 'hualionline',
    packageName: 'com.chaoxing.hualionline',
    productId: '1000199',
    versionName: '5.2.4',
    versionCode: '854',
    apiVersion: '81',
    httpAgentTemplate: STANDARD_HTTP_AGENT_TEMPLATE
  }
];

export function randomDeviceModel(): string {
  const index: number = Math.floor(Math.random() * DEVICE_MODELS.length);
  if (index >= DEVICE_MODELS.length) {
    return DEVICE_MODELS[0];
  }
  return DEVICE_MODELS[index];
}

export function createUniqueId(): string {
  return randomUuid().replace(/-/g, '');
}

export function buildUserAgent(deviceModel: string, uniqueId: string, appProfileId: string = 'default',
  customPackageName: string = ''): string {
  let selectedProfile: ClientAppProfile = CLIENT_APP_PROFILES[0];
  for (const profile of CLIENT_APP_PROFILES) {
    if (profile.id === appProfileId) {
      selectedProfile = profile;
      break;
    }
  }
  const httpAgent: string = selectedProfile.httpAgentTemplate.replace('{model}', deviceModel);
  const packageName: string = customPackageName.length > 0 ? customPackageName : selectedProfile.packageName;
  const core: string = '(device:' + deviceModel +
    ') Language/zh_CN ' + packageName + '/ChaoXingStudy_' + selectedProfile.productId + '_' +
    selectedProfile.versionName + '_android_phone_' + selectedProfile.versionCode + '_' + selectedProfile.apiVersion +
    ' (@Kalimdor)_' + uniqueId;
  const schild: string = md5Hex('(schild:ipL$TkeiEmfy1gTXb2XHrdLN0a@7c^vu) ' + core);
  return httpAgent + ' (schild:' + schild + ') ' + core;
}

export function buildEncryptedDeviceInfo(uniqueId: string, deviceModel: string, appProfileId: string = 'default',
  customPackageName: string = ''): string {
  let selectedProfile: ClientAppProfile = CLIENT_APP_PROFILES[0];
  for (const profile of CLIENT_APP_PROFILES) {
    if (profile.id === appProfileId) {
      selectedProfile = profile;
      break;
    }
  }
  const packageName: string = customPackageName.length > 0 ? customPackageName : selectedProfile.packageName;
  const androidId: string = randomHex(16);
  const fingerprint: string = 'google/' + deviceModel.replace(/ /g, '/') + ':13/TP1A.220624.014/1:user/release-keys';
  const deviceUniqueId: string = sha256Hex(packageName + ':' + androidId + ':' + fingerprint);
  const brand: string = deviceModel.split(' ')[0];
  const deviceInfo: Record<string, Object> = {
    'deviceUniqueId': deviceUniqueId,
    'cdid': deviceUniqueId,
    'device_id': deviceUniqueId,
    'android_id': androidId,
    'mediaDrmId': randomUuid(),
    'oaid': '',
    'platform': 'android',
    'os_name': 'android',
    'os_ver': '13',
    'os_lang': 'zh_CN',
    'brand': brand,
    'board': deviceModel,
    'hardware': deviceModel,
    'model': deviceModel,
    'cpu_ar': 'arm64-v8a',
    'app_name': packageName,
    'app_ver': selectedProfile.versionName,
    'versionCode': Number(selectedProfile.versionCode),
    'signatures': '1e27068798b6697821abbeb44a17da5483c4fb7fad7b9ce7890465ed04d0cbe0',
    'resolution': '1080x2400',
    'dpi': 440,
    'time_stamp': Date.now()
  };
  return rsaEncryptPkcs1Base64(JSON.stringify(deviceInfo));
}
