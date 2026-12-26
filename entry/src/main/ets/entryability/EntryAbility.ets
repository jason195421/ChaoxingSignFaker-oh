import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { I18n } from '../common/I18n';
import { PreferencesStore } from '../common/PreferencesStore';

const DOMAIN: number = 0x2026;

export default class EntryAbility extends UIAbility {
  private mainWindow: window.Window | null = null;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    I18n.init(this.context);
    PreferencesStore.init(this.context);
    this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    hilog.info(DOMAIN, 'ChaoxingCompanion', 'Ability onCreate');
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'ChaoxingCompanion', 'Ability onDestroy');
  }

  private applySystemBarAppearance(isDark: boolean): void {
    const mainWindow: window.Window | null = this.mainWindow;
    if (mainWindow === null) {
      return;
    }
    const contentColor: string = isDark ? '#E6E1E5' : '#1C1B1F';
    const systemBarColor: string = isDark ? '#1C1B1F' : '#FFFBFE';
    mainWindow.setWindowSystemBarProperties({
      statusBarColor: systemBarColor,
      navigationBarColor: systemBarColor,
      statusBarContentColor: contentColor,
      navigationBarContentColor: contentColor
    }).catch((error: BusinessError) => {
      hilog.warn(DOMAIN, 'ChaoxingCompanion', 'System bar setup failed: %{public}s', JSON.stringify(error));
    });
  }

  onConfigurationUpdate(newConfig: Configuration): void {
    I18n.init(this.context);
    this.applySystemBarAppearance(newConfig.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    const mainWindow: window.Window = windowStage.getMainWindowSync();
    this.mainWindow = mainWindow;
    mainWindow.setWindowLayoutFullScreen(false).then(() => {
      this.applySystemBarAppearance(this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
      this.loadMainContent(windowStage);
    }).catch((error: BusinessError) => {
      hilog.warn(DOMAIN, 'ChaoxingCompanion', 'System bar inset setup failed: %{public}s', JSON.stringify(error));
      this.loadMainContent(windowStage);
    });
  }

  private loadMainContent(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index', (err: BusinessError) => {
      if (err.code) {
        hilog.error(DOMAIN, 'ChaoxingCompanion', 'Failed to load content: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'ChaoxingCompanion', 'Succeeded in loading content');
    });
  }

  onWindowStageDestroy(): void {
    this.mainWindow = null;
    hilog.info(DOMAIN, 'ChaoxingCompanion', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(DOMAIN, 'ChaoxingCompanion', 'Ability onForeground');
  }

  onBackground(): void {
    hilog.info(DOMAIN, 'ChaoxingCompanion', 'Ability onBackground');
  }
}
