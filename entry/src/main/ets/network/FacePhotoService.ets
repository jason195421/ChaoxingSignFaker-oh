import { HttpClient, MultipartFile, RawResponse } from './HttpClient';
import { requirePredictable, Result, runCatching, safeCall } from '../common/Result';
import { randomUuid } from '../common/CryptoUtil';
import { I18n } from '../common/I18n';

const URL_CLOUD_TOKEN: string = 'https://pan-yz.chaoxing.com/api/token/uservalid';
const URL_CLOUD_UPLOAD: string = 'https://pan-yz.chaoxing.com/upload?_from=mobilelearn&_token=';
const URL_DEFAULT_FACE_PHOTO: string = 'https://mobilelearn.chaoxing.com/v2/apis/sign/collectionfilephotoEnc?DB_STRATEGY=DEFAULT';

interface CloudTokenResponse {
  _token?: string;
}

interface CloudUploadResponse {
  objectId?: string;
}

interface FaceDefaultPhotoData {
  oldObjectId?: string;
}

interface FaceDefaultPhotoResponse {
  data?: FaceDefaultPhotoData;
}

export function facePhotoUrl(objectId: string): string {
  return 'https://p.cldisk.com/star4/' + objectId + '/origin.jpg';
}

export async function uploadFacePhoto(client: HttpClient, puid: number, jpegBytes: Uint8Array): Promise<Result<string>> {
  return safeCall<string>(async (): Promise<string> => {
    const tokenRaw: Result<string> = await client.get(URL_CLOUD_TOKEN);
    requirePredictable(tokenRaw.isSuccess && tokenRaw.data !== null, tokenRaw.error);
    const tokenResult = runCatching<CloudTokenResponse>((): CloudTokenResponse =>
      JSON.parse(tokenRaw.data as string) as CloudTokenResponse);
    requirePredictable(tokenResult.isSuccess && tokenResult.data !== null, I18n.t('error_cloud_token'));
    const tokenParsed: CloudTokenResponse = tokenResult.data as CloudTokenResponse;
    requirePredictable(tokenParsed._token !== undefined && tokenParsed._token.length > 0, I18n.t('error_cloud_token'));
    const token: string = tokenParsed._token as string;
    const file: MultipartFile = {
      fieldName: 'file',
      fileName: randomUuid() + '.jpg',
      contentType: 'image/jpeg',
      data: jpegBytes
    };
    const response: Result<RawResponse> = await client.postMultipart(
      URL_CLOUD_UPLOAD + token,
      { 'puid': String(puid) },
      file
    );
    requirePredictable(response.isSuccess && response.data !== null, response.error);
    const raw: RawResponse = response.data as RawResponse;
    requirePredictable(raw.statusCode >= 200 && raw.statusCode < 300, I18n.t('error_http_status', raw.statusCode));
    const uploadResult = runCatching<CloudUploadResponse>((): CloudUploadResponse =>
      JSON.parse(raw.body) as CloudUploadResponse);
    requirePredictable(uploadResult.isSuccess && uploadResult.data !== null, I18n.t('error_upload_image'));
    const parsed: CloudUploadResponse = uploadResult.data as CloudUploadResponse;
    requirePredictable(parsed.objectId !== undefined && parsed.objectId.length > 0, I18n.t('error_upload_image'));
    return parsed.objectId as string;
  });
}

export async function fetchDefaultFaceObjectId(client: HttpClient): Promise<Result<string>> {
  return safeCall<string>(async (): Promise<string> => {
    const raw: Result<string> = await client.get(URL_DEFAULT_FACE_PHOTO);
    requirePredictable(raw.isSuccess && raw.data !== null, raw.error);
    const defaultResult = runCatching<FaceDefaultPhotoResponse>((): FaceDefaultPhotoResponse =>
      JSON.parse(raw.data as string) as FaceDefaultPhotoResponse);
    requirePredictable(defaultResult.isSuccess && defaultResult.data !== null, I18n.t('error_face_photo_id'));
    const parsed: FaceDefaultPhotoResponse = defaultResult.data as FaceDefaultPhotoResponse;
    requirePredictable(parsed.data !== undefined && parsed.data !== null &&
      parsed.data.oldObjectId !== undefined && parsed.data.oldObjectId.length > 0,
      I18n.t('error_face_photo_id'));
    return (parsed.data as FaceDefaultPhotoData).oldObjectId as string;
  });
}
