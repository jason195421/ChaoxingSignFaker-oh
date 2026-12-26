import { Result, runCatching } from './Result';
import { I18n } from './I18n';

const SHARE_HOST: string = 'cdn.aquamarine5.fun';

export interface ShareLinkData {
  phoneNumber: string;
  encryptedPassword: string;
  displayName: string;
  faceIds: string[];
  deviceCode: string;
  uniqueId: string;
  deviceModel: string;
}

export function buildShareLink(
  phoneNumber: string,
  encryptedPassword: string,
  displayName: string,
  faceIds: string[],
  deviceCode: string,
  uniqueId: string,
  deviceModel: string
): string {
  const parts: string[] = [];
  parts.push('phone=' + encodeURIComponent(phoneNumber));
  parts.push('pwd=' + encodeURIComponent(encryptedPassword));
  parts.push('name=' + encodeURIComponent(displayName));
  if (faceIds.length > 0) {
    parts.push('face=' + encodeURIComponent(faceIds.join(',')));
  }
  if (deviceCode.length > 0) {
    parts.push('dc=' + encodeURIComponent(deviceCode));
  }
  if (uniqueId.length > 0) {
    parts.push('uid=' + encodeURIComponent(uniqueId));
  }
  if (deviceModel.length > 0) {
    parts.push('dm=' + encodeURIComponent(deviceModel));
  }
  return 'http://' + SHARE_HOST + '/?' + parts.join('&');
}

export function extractUrlFromText(raw: string): string {
  const trimmed: string = raw.trim();
  if (trimmed.length === 0) {
    return '';
  }
  const match = trimmed.match(/https?:\/\/[^\s，。、]+/);
  if (match !== null && match.length > 0) {
    let candidate: string = match[0];
    const trailing: string = '.,;:!?)]}，。、；：！？）》】';
    while (candidate.length > 0 && trailing.indexOf(candidate.charAt(candidate.length - 1)) >= 0) {
      candidate = candidate.substring(0, candidate.length - 1);
    }
    return candidate;
  }
  return trimmed;
}

export function parseShareLink(raw: string, isFromQr: boolean = false): Result<ShareLinkData> {
  const trimmed: string = raw.trim();
  if (trimmed.length === 0) {
    return Result.failure<ShareLinkData>(I18n.t('error_link_empty'));
  }
  let url: string = isFromQr ? trimmed : extractUrlFromText(trimmed);
  const hashIndex: number = url.indexOf('#');
  if (hashIndex >= 0) {
    url = url.substring(0, hashIndex);
  }
  const schemeIndex: number = url.indexOf('://');
  if (schemeIndex <= 0) {
    return Result.failure<ShareLinkData>(isFromQr ? I18n.t('error_qr_invalid_link') : I18n.t('error_link_format'));
  }
  const scheme: string = url.substring(0, schemeIndex).toLowerCase();
  if (scheme !== 'http' && scheme !== 'https') {
    return Result.failure<ShareLinkData>(isFromQr ? I18n.t('error_qr_invalid_link') : I18n.t('error_link_format'));
  }
  const afterScheme: string = url.substring(schemeIndex + 3);
  const slashIndex: number = afterScheme.indexOf('/');
  const hostPart: string = slashIndex >= 0 ? afterScheme.substring(0, slashIndex) : afterScheme;
  const host: string = hostPart.split(':')[0].toLowerCase();
  if (host !== SHARE_HOST) {
    return Result.failure<ShareLinkData>(I18n.t('error_qr_not_for_add_user'));
  }
  const queryIndex: number = url.indexOf('?');
  if (queryIndex < 0) {
    return Result.failure<ShareLinkData>(I18n.t('error_link_format'));
  }
  const query: string = url.substring(queryIndex + 1);
  const values: Map<string, string> = new Map<string, string>();
  const pairs: string[] = query.split('&');
  for (const pair of pairs) {
    const eqIndex: number = pair.indexOf('=');
    if (eqIndex <= 0) {
      continue;
    }
    const key: string = pair.substring(0, eqIndex).toLowerCase();
    const rawValue: string = pair.substring(eqIndex + 1);
    const decoded = runCatching<string>((): string => decodeURIComponent(rawValue.replace(/\+/g, '%20')));
    const value: string = decoded.isSuccess && decoded.data !== null ? decoded.data : rawValue;
    values.set(key, value);
  }
  const phoneNumber: string = values.get('phone') ?? '';
  const encryptedPassword: string = values.get('pwd') ?? '';
  const displayName: string = values.get('name') ?? '';
  if (phoneNumber.length === 0 || encryptedPassword.length === 0 || displayName.length === 0) {
    return Result.failure<ShareLinkData>(I18n.t('error_link_format'));
  }
  const faceRaw: string = values.get('face') ?? '';
  const faceIds: string[] = [];
  if (faceRaw.length > 0) {
    const pieces: string[] = faceRaw.split(',');
    for (const piece of pieces) {
      const id: string = piece.trim();
      if (id.length > 0 && faceIds.indexOf(id) < 0) {
        faceIds.push(id);
      }
    }
  }
  return Result.ok<ShareLinkData>({
    phoneNumber: phoneNumber,
    encryptedPassword: encryptedPassword,
    displayName: displayName,
    faceIds: faceIds,
    deviceCode: values.get('dc') ?? '',
    uniqueId: values.get('uid') ?? '',
    deviceModel: values.get('dm') ?? ''
  });
}
