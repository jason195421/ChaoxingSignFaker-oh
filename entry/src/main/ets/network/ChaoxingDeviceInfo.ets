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
}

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

export function buildUserAgent(deviceModel: string, uniqueId: string): string {
  const httpAgent: string = 'Mozilla/5.0 (Linux; Android 12; ' + deviceModel +
    ' Build/V417IR; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/110.0.5481.154 Mobile Safari/537.36';
  const core: string = '(device:' + deviceModel +
    ') Language/zh_CN com.chaoxing.mobile/ChaoXingStudy_3_6.7.5_android_phone_10941_314 (@Kalimdor)_' + uniqueId;
  const schild: string = md5Hex('(schild:ipL$TkeiEmfy1gTXb2XHrdLN0a@7c^vu) ' + core);
  return httpAgent + ' (schild:' + schild + ') ' + core;
}

export function buildEncryptedDeviceInfo(uniqueId: string, deviceModel: string): string {
  const androidId: string = randomHex(16);
  const fingerprint: string = 'google/' + deviceModel.replace(/ /g, '/') + ':13/TP1A.220624.014/1:user/release-keys';
  const deviceUniqueId: string = sha256Hex('com.chaoxing.mobile:' + androidId + ':' + fingerprint);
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
    'app_name': 'com.chaoxing.mobile',
    'app_ver': '6.7.5',
    'versionCode': 10941,
    'signatures': '1e27068798b6697821abbeb44a17da5483c4fb7fad7b9ce7890465ed04d0cbe0',
    'resolution': '1080x2400',
    'dpi': 440,
    'time_stamp': Date.now()
  };
  return rsaEncryptPkcs1Base64(JSON.stringify(deviceInfo));
}
