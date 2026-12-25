import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { I18n } from '../common/I18n';
import { PreferencesStore } from '../common/PreferencesStore';

const DOMAIN: number = 0x2026;

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    I18n.init(this.context);
    PreferencesStore.init(this.context);
    this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    hilog.info(DOMAIN, 'ChaoxingCompanion', 'Ability onCreate');
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'ChaoxingCompanion', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    const mainWindow: window.Window = windowStage.getMainWindowSync();
    mainWindow.setWindowLayoutFullScreen(true).then(() => {
      mainWindow.setWindowSystemBarProperties({
        statusBarColor: '#00000000',
        navigationBarColor: '#00000000',
        statusBarContentColor: '#13233D',
        navigationBarContentColor: '#13233D'
      }).catch((error: BusinessError) => {
        hilog.warn(DOMAIN, 'ChaoxingCompanion', 'System bar setup failed: %{public}s', JSON.stringify(error));
      });
    }).catch((error: BusinessError) => {
      hilog.warn(DOMAIN, 'ChaoxingCompanion', 'Fullscreen setup failed: %{public}s', JSON.stringify(error));
    });
    windowStage.loadContent('pages/Index', (err: BusinessError) => {
      if (err.code) {
        hilog.error(DOMAIN, 'ChaoxingCompanion', 'Failed to load content: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'ChaoxingCompanion', 'Succeeded in loading content');
    });
  }

  onWindowStageDestroy(): void {
    hilog.info(DOMAIN, 'ChaoxingCompanion', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(DOMAIN, 'ChaoxingCompanion', 'Ability onForeground');
  }

  onBackground(): void {
    hilog.info(DOMAIN, 'ChaoxingCompanion', 'Ability onBackground');
  }
}
