import { PreferencesStore } from '../common/PreferencesStore';
import { runCatching } from '../common/Result';

const DEFAULT_COOKIE_KEY: string = 'session_cookies';

interface CookiePair {
  name: string;
  value: string;
}

export class CookieJar {
  private readonly storageKey: string;
  private cookies: Map<string, string> = new Map<string, string>();
  private isLoaded: boolean = false;

  constructor(storageKey: string = DEFAULT_COOKIE_KEY) {
    this.storageKey = storageKey;
  }

  load(): void {
    if (this.isLoaded) {
      return;
    }
    this.isLoaded = true;
    this.cookies.clear();
    const raw: string = PreferencesStore.readString(this.storageKey, '');
    if (raw.length === 0) {
      return;
    }
    const parsedResult = runCatching<CookiePair[]>((): CookiePair[] => JSON.parse(raw) as CookiePair[]);
    if (!parsedResult.isSuccess || parsedResult.data === null) {
      return;
    }
    for (const pair of parsedResult.data) {
      if (pair !== null && pair !== undefined && pair.name !== undefined && pair.value !== undefined) {
        this.cookies.set(pair.name, pair.value);
      }
    }
  }

  updateFromHeaders(headers: Record<string, string>): void {
    this.load();
    let isChanged: boolean = false;
    const keys: string[] = Object.keys(headers);
    for (const key of keys) {
      if (key.toLowerCase() !== 'set-cookie') {
        continue;
      }
      const rawValue: Object = headers[key] as Object;
      let entries: string[] = [];
      if (typeof rawValue === 'string') {
        entries = (rawValue as string).split(/,(?=\s*[A-Za-z0-9_\-]+=)/);
      } else if (Array.isArray(rawValue)) {
        entries = rawValue as string[];
      }
      for (const entry of entries) {
        const firstPart: string = entry.split(';')[0].trim();
        const index: number = firstPart.indexOf('=');
        if (index > 0) {
          const name: string = firstPart.substring(0, index);
          const value: string = firstPart.substring(index + 1);
          const previousValue: string | undefined = this.cookies.get(name);
          if (value.length === 0) {
            if (previousValue !== undefined) {
              this.cookies.delete(name);
              isChanged = true;
            }
          } else if (previousValue !== value) {
            this.cookies.set(name, value);
            isChanged = true;
          }
        }
      }
    }
    if (isChanged) {
      this.persist();
    }
  }

  updateFid(fid: number): void {
    this.load();
    const value: string = fid.toString();
    if (this.cookies.get('fid') === value) {
      return;
    }
    this.cookies.set('fid', value);
    this.persist();
  }

  getCookie(name: string): string {
    this.load();
    const value: string | undefined = this.cookies.get(name);
    return value !== undefined ? value : '';
  }

  toHeader(): string {
    this.load();
    const parts: string[] = [];
    this.cookies.forEach((value: string, key: string): void => {
      parts.push(key + '=' + value);
    });
    return parts.join('; ');
  }

  clear(): void {
    this.isLoaded = true;
    this.cookies.clear();
    PreferencesStore.writeString(this.storageKey, '');
  }

  private persist(): void {
    const pairs: CookiePair[] = [];
    this.cookies.forEach((value: string, key: string): void => {
      pairs.push({ name: key, value: value });
    });
    PreferencesStore.writeString(this.storageKey, JSON.stringify(pairs));
  }
}
