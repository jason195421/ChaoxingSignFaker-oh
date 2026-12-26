import { common } from '@kit.AbilityKit';
import { resourceManager } from '@kit.LocalizationKit';

export class I18n {
  private static manager: resourceManager.ResourceManager | null = null;

  static init(context: common.Context): void {
    I18n.manager = context.resourceManager;
  }

  static t(name: string, ...args: (string | number)[]): string {
    const manager: resourceManager.ResourceManager | null = I18n.manager;
    if (manager === null) {
      return name;
    }
    try {
      if (args.length === 0) {
        return manager.getStringByNameSync(name);
      }
      return manager.getStringByNameSync(name, ...args);
    } catch (error) {
      return name;
    }
  }
}
