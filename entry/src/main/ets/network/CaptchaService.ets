import { HttpClient } from './HttpClient';
import { md5Hex, randomUuid } from '../common/CryptoUtil';
import { Result, requirePredictable, runCatching, safeCall } from '../common/Result';
import { CaptchaImageInfo } from '../model/SignModels';
import { I18n } from '../common/I18n';

const CAPTCHA_ID: string = 'Qt9FIw9o4pwRjOyqM6yizZBh682qN2TU';
const CAPTCHA_TYPE: string = 'slide';
const CAPTCHA_VERSION: string = '1.1.20';
const URL_CAPTCHA_CONF: string = 'https://captcha.chaoxing.com/captcha/get/conf?callback=cx_captcha_function';
const URL_CAPTCHA_IMAGE: string = 'https://captcha.chaoxing.com/captcha/get/verification/image';
const URL_CAPTCHA_RESULT: string =
  'https://captcha.chaoxing.com/captcha/check/verification/result?callback=cx_captcha_function';

interface CaptchaConfResponse {
  t: number | string;
}

interface CaptchaImageData {
  shadeImage: string;
  cutoutImage: string;
}

interface CaptchaImageResponse {
  token: string;
  imageVerificationVo: CaptchaImageData;
}

interface CaptchaVerifyResponse {
  error?: number;
  msg?: string;
  result?: boolean;
  extraData?: string;
}

interface CaptchaExtraData {
  validate: string;
}

function unwrapCallback(input: string): string {
  const start: number = input.indexOf('(');
  const end: number = input.lastIndexOf(')');
  if (start >= 0 && end > start) {
    return input.substring(start + 1, end);
  }
  return input;
}

function parseExtraValidate(extraData: string): string {
  const parsed: Result<CaptchaExtraData> = runCatching<CaptchaExtraData>((): CaptchaExtraData => {
    return JSON.parse(extraData) as CaptchaExtraData;
  });
  let value: CaptchaExtraData | null = parsed.isSuccess ? parsed.data : null;
  if (value === null) {
    const normalized: string = extraData.replace(/\\"/g, '"');
    const retried: Result<CaptchaExtraData> = runCatching<CaptchaExtraData>((): CaptchaExtraData => {
      return JSON.parse(normalized) as CaptchaExtraData;
    });
    value = retried.isSuccess ? retried.data : null;
  }
  requirePredictable(value !== null && value.validate !== undefined && value.validate.length > 0, I18n.t('error_captcha_verify'));
  return (value as CaptchaExtraData).validate;
}

export async function fetchCaptchaImage(client: HttpClient, originPreSignUrl: string): Promise<Result<CaptchaImageInfo>> {
  return safeCall<CaptchaImageInfo>(async (): Promise<CaptchaImageInfo> => {
    const now: number = Date.now();
    const confRaw: Result<string> = await client.get(`${URL_CAPTCHA_CONF}&captchaId=${CAPTCHA_ID}&_=${now}`);
    requirePredictable(confRaw.isSuccess && confRaw.data !== null, confRaw.error);
    const conf: CaptchaConfResponse = JSON.parse(unwrapCallback(confRaw.data as string)) as CaptchaConfResponse;
    const t: number = Number(conf.t);
    requirePredictable(!Number.isNaN(t) && t > 0, I18n.t('error_captcha_config'));
    const captchaKey: string = md5Hex(`${t}${randomUuid()}`);
    const iv: string = md5Hex(`${CAPTCHA_ID}${CAPTCHA_TYPE}${now}${randomUuid()}`);
    const token: string = `${md5Hex(`${t}${CAPTCHA_ID}${CAPTCHA_TYPE}${captchaKey}`)}:${t + 300000}`;
    const imageUrl: string =
      `${URL_CAPTCHA_IMAGE}?callback=cx_captcha_function&captchaId=${CAPTCHA_ID}&type=${CAPTCHA_TYPE}` +
      `&version=${CAPTCHA_VERSION}&captchaKey=${captchaKey}&token=${encodeURIComponent(token)}` +
      `&referer=${encodeURIComponent(originPreSignUrl)}&iv=${iv}&_=${now}`;
    const imageRaw: Result<string> = await client.get(imageUrl);
    requirePredictable(imageRaw.isSuccess && imageRaw.data !== null, imageRaw.error);
    const imageResponse: CaptchaImageResponse =
      JSON.parse(unwrapCallback(imageRaw.data as string)) as CaptchaImageResponse;
    requirePredictable(imageResponse.imageVerificationVo !== undefined && imageResponse.imageVerificationVo !== null,
      I18n.t('error_captcha_image'));
    const vo: CaptchaImageData = imageResponse.imageVerificationVo;
    requirePredictable(vo.shadeImage !== undefined && vo.shadeImage.length > 0 &&
      vo.cutoutImage !== undefined && vo.cutoutImage.length > 0, I18n.t('error_captcha_image'));
    return {
      captchaKey: captchaKey,
      token: imageResponse.token !== undefined && imageResponse.token.length > 0 ? imageResponse.token : token,
      iv: iv,
      shadeImage: vo.shadeImage,
      cutoutImage: vo.cutoutImage
    };
  });
}

export async function verifyCaptcha(
  client: HttpClient,
  info: CaptchaImageInfo,
  xPosition: number,
  originPreSignUrl: string
): Promise<Result<string>> {
  return safeCall<string>(async (): Promise<string> => {
    const textClickArr: string = `[{"x":${Math.round(xPosition)}}]`;
    const url: string =
      `${URL_CAPTCHA_RESULT}&captchaId=${CAPTCHA_ID}&type=${CAPTCHA_TYPE}&token=${encodeURIComponent(info.token)}` +
      `&textClickArr=${encodeURIComponent(textClickArr)}&coordinate=${encodeURIComponent('[]')}&runEnv=10` +
      `&version=${CAPTCHA_VERSION}&t=a&iv=${info.iv}&_=${Date.now()}`;
    const response: Result<string> = await client.get(url, { 'Referer': originPreSignUrl });
    requirePredictable(response.isSuccess && response.data !== null, response.error);
    const parsed: CaptchaVerifyResponse =
      JSON.parse(unwrapCallback(response.data as string)) as CaptchaVerifyResponse;
    if (parsed.error === 1) {
      requirePredictable(false, `${parsed.msg !== undefined ? parsed.msg : I18n.t('error_captcha_verify')}, ${I18n.t('error_captcha_verify')}`);
    }
    requirePredictable(parsed.result === true && parsed.extraData !== undefined, I18n.t('error_captcha_retry'));
    return parseExtraValidate(parsed.extraData as string);
  });
}
