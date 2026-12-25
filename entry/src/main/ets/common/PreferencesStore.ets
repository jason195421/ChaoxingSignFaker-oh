import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { checkPredictable } from './Result';

const STORE_NAME: string = 'chaoxing_companion_preferences';

export class PreferencesStore {
  private static store: preferences.Preferences | null = null;

  static init(context: common.Context): void {
    if (PreferencesStore.store !== null) {
      return;
    }
    PreferencesStore.store = preferences.getPreferencesSync(context, { name: STORE_NAME });
  }

  private static getStore(): preferences.Preferences {
    checkPredictable(PreferencesStore.store !== null, 'PreferencesStore has not been initialized');
    return PreferencesStore.store as preferences.Preferences;
  }

  static readString(key: string, defaultValue: string): string {
    return String(PreferencesStore.getStore().getSync(key, defaultValue));
  }

  static writeString(key: string, value: string): void {
    PreferencesStore.getStore().putSync(key, value);
    PreferencesStore.getStore().flush();
  }

  static readBoolean(key: string, defaultValue: boolean): boolean {
    const value: preferences.ValueType = PreferencesStore.getStore().getSync(key, defaultValue);
    return typeof value === 'boolean' ? value : defaultValue;
  }

  static writeBoolean(key: string, value: boolean): void {
    PreferencesStore.getStore().putSync(key, value);
    PreferencesStore.getStore().flush();
  }

  static readNumber(key: string, defaultValue: number): number {
    const value: preferences.ValueType = PreferencesStore.getStore().getSync(key, defaultValue);
    return typeof value === 'number' ? value : defaultValue;
  }

  static writeNumber(key: string, value: number): void {
    PreferencesStore.getStore().putSync(key, value);
    PreferencesStore.getStore().flush();
  }

  static clear(): void {
    PreferencesStore.getStore().clearSync();
    PreferencesStore.getStore().flush();
  }
}
