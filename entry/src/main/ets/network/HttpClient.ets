import { http } from '@kit.NetworkKit';
import { util } from '@kit.ArkTS';
import { CookieJar } from './CookieJar';
import { Result, requirePredictable, safeCall } from '../common/Result';
import { buildUserAgent, createUniqueId, randomDeviceModel } from './ChaoxingDeviceInfo';
import { I18n } from '../common/I18n';

export interface RawResponse {
  statusCode: number;
  body: string;
}

export interface MultipartFile {
  fieldName: string;
  fileName: string;
  contentType: string;
  data: Uint8Array;
}

function concatBytes(chunks: Uint8Array[]): Uint8Array {
  let total: number = 0;
  for (const chunk of chunks) {
    total += chunk.length;
  }
  const output: Uint8Array = new Uint8Array(total);
  let offset: number = 0;
  for (const chunk of chunks) {
    output.set(chunk, offset);
    offset += chunk.length;
  }
  return output;
}

export class HttpClient {
  readonly cookieJar: CookieJar;
  private readonly userAgent: string;

  constructor(cookieJar?: CookieJar, userAgent?: string) {
    this.cookieJar = cookieJar !== undefined ? cookieJar : new CookieJar();
    this.userAgent = userAgent !== undefined ? userAgent : buildUserAgent(randomDeviceModel(), createUniqueId());
  }

  async get(url: string, extraHeaders?: Record<string, string>): Promise<Result<string>> {
    return safeCall<string>(async (): Promise<string> => {
      const raw: Result<RawResponse> = await this.requestRaw(url, http.RequestMethod.GET, undefined, extraHeaders);
      requirePredictable(raw.isSuccess && raw.data !== null, raw.error);
      const response: RawResponse = raw.data as RawResponse;
      requirePredictable(response.statusCode >= 200 && response.statusCode < 300,
        I18n.t('error_http_status', response.statusCode));
      return response.body;
    });
  }

  async postForm(url: string, form: Record<string, string>, extraHeaders?: Record<string, string>): Promise<Result<string>> {
    return safeCall<string>(async (): Promise<string> => {
      const raw: Result<RawResponse> = await this.requestRaw(
        url,
        http.RequestMethod.POST,
        this.encodeForm(form),
        this.mergeFormHeaders(extraHeaders)
      );
      requirePredictable(raw.isSuccess && raw.data !== null, raw.error);
      const response: RawResponse = raw.data as RawResponse;
      requirePredictable(response.statusCode >= 200 && response.statusCode < 300,
        I18n.t('error_http_status', response.statusCode));
      return response.body;
    });
  }

  async requestRaw(
    url: string,
    method: http.RequestMethod,
    body?: string | ArrayBuffer,
    extraHeaders?: Record<string, string>
  ): Promise<Result<RawResponse>> {
    return safeCall<RawResponse>(async (): Promise<RawResponse> => {
      const headers: Record<string, string> = this.buildHeaders(extraHeaders);
      const request: http.HttpRequest = http.createHttp();
      try {
        const options: http.HttpRequestOptions = {
          method: method,
          header: headers,
          expectDataType: http.HttpDataType.STRING,
          usingCache: false,
          connectTimeout: 15000,
          readTimeout: 20000
        };
        if (body !== undefined) {
          options.extraData = body;
        }
        const response: http.HttpResponse = await request.request(url, options);
        this.cookieJar.updateFromHeaders(response.header as Record<string, string>);
        const rawBody: string = response.result === undefined || response.result === null
          ? '' : String(response.result);
        return {
          statusCode: response.responseCode,
          body: rawBody
        };
      } finally {
        request.destroy();
      }
    });
  }

  async postMultipart(
    url: string,
    fields: Record<string, string>,
    file: MultipartFile,
    extraHeaders?: Record<string, string>
  ): Promise<Result<RawResponse>> {
    return safeCall<RawResponse>(async (): Promise<RawResponse> => {
      const boundary: string = '----ChaoxingBoundary' + Date.now();
      const encoder: util.TextEncoder = new util.TextEncoder();
      const chunks: Uint8Array[] = [];
      const keys: string[] = Object.keys(fields);
      for (const key of keys) {
        chunks.push(encoder.encodeInto(
          '--' + boundary + '\r\nContent-Disposition: form-data; name="' + key + '"\r\n\r\n' + fields[key] + '\r\n'
        ));
      }
      chunks.push(encoder.encodeInto(
        '--' + boundary + '\r\nContent-Disposition: form-data; name="' + file.fieldName + '"; filename="' + file.fileName +
        '"\r\nContent-Type: ' + file.contentType + '\r\n\r\n'
      ));
      chunks.push(file.data);
      chunks.push(encoder.encodeInto('\r\n--' + boundary + '--\r\n'));
      const merged: Uint8Array = concatBytes(chunks);
      const body: ArrayBuffer = merged.buffer.slice(merged.byteOffset, merged.byteOffset + merged.byteLength);
      const headers: Record<string, string> = {};
      if (extraHeaders !== undefined) {
        const headerKeys: string[] = Object.keys(extraHeaders);
        for (const key of headerKeys) {
          headers[key] = extraHeaders[key];
        }
      }
      headers['Content-Type'] = 'multipart/form-data; boundary=' + boundary;
      const raw: Result<RawResponse> = await this.requestRaw(url, http.RequestMethod.POST, body, headers);
      requirePredictable(raw.isSuccess && raw.data !== null, raw.error);
      return raw.data as RawResponse;
    });
  }

  async getBytes(url: string, extraHeaders?: Record<string, string>): Promise<Result<Uint8Array>> {
    return safeCall<Uint8Array>(async (): Promise<Uint8Array> => {
      const headers: Record<string, string> = this.buildHeaders(extraHeaders);
      const request: http.HttpRequest = http.createHttp();
      try {
        const response: http.HttpResponse = await request.request(url, {
          method: http.RequestMethod.GET,
          header: headers,
          expectDataType: http.HttpDataType.ARRAY_BUFFER,
          usingCache: false,
          connectTimeout: 15000,
          readTimeout: 20000
        });
        this.cookieJar.updateFromHeaders(response.header as Record<string, string>);
        requirePredictable(response.responseCode >= 200 && response.responseCode < 300,
          I18n.t('error_http_status', response.responseCode));
        const result: ArrayBuffer = response.result as ArrayBuffer;
        requirePredictable(result !== undefined && result !== null, I18n.t('error_http_empty'));
        return new Uint8Array(result);
      } finally {
        request.destroy();
      }
    });
  }

  encodeForm(form: Record<string, string>): string {
    const parts: string[] = [];
    const keys: string[] = Object.keys(form);
    for (const key of keys) {
      parts.push(encodeURIComponent(key) + '=' + encodeURIComponent(form[key]));
    }
    return parts.join('&');
  }

  private mergeFormHeaders(extraHeaders?: Record<string, string>): Record<string, string> {
    const headers: Record<string, string> = {};
    if (extraHeaders !== undefined) {
      const keys: string[] = Object.keys(extraHeaders);
      for (const key of keys) {
        headers[key] = extraHeaders[key];
      }
    }
    if (headers['Content-Type'] === undefined) {
      headers['Content-Type'] = 'application/x-www-form-urlencoded; charset=UTF-8';
    }
    return headers;
  }

  private buildHeaders(extraHeaders?: Record<string, string>): Record<string, string> {
    const headers: Record<string, string> = {
      'User-Agent': this.userAgent,
      'Accept': 'application/json, text/plain, */*'
    };
    const cookie: string = this.cookieJar.toHeader();
    if (cookie.length > 0) {
      headers['Cookie'] = cookie;
    }
    if (extraHeaders !== undefined) {
      const keys: string[] = Object.keys(extraHeaders);
      for (const key of keys) {
        headers[key] = extraHeaders[key];
      }
    }
    return headers;
  }
}
