import { AppState } from '../common/AppState';
import { ErrorBanner } from '../components/CommonComponents';
import { glassInput, glassPrimaryButton } from '../common/GlassTheme';

@Component
export struct LoginPage {
  onLoginSuccess: () => void = () => {};
  @State username: string = '';
  @State password: string = '';
  @State isLoading: boolean = false;
  @State errorMessage: string = '';

  build() {
    Column() {
      Scroll() {
        Column() {
          Text($r('app.string.login_intro'))
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .lineHeight(24)
            .textAlign(TextAlign.Center)
            .margin({ bottom: 20 })

          Text($r('app.string.label_username'))
            .fontSize(16)
            .fontColor($r('app.color.text_primary'))
            .margin({ bottom: 4 })

          TextInput({ placeholder: $r('app.string.hint_username'), text: this.username })
            .width('100%')
            .height(56)
            .fontSize(16)
            .attributeModifier(glassInput)
            .enterKeyType(EnterKeyType.Next)
            .enabled(!this.isLoading)
            .onChange((value: string) => {
              this.username = value;
            })

          Text($r('app.string.label_password'))
            .fontSize(16)
            .fontColor($r('app.color.text_primary'))
            .margin({ top: 8, bottom: 4 })

          TextInput({ placeholder: $r('app.string.hint_password'), text: this.password })
            .type(InputType.Password)
            .showPasswordIcon(true)
            .width('100%')
            .height(56)
            .fontSize(16)
            .attributeModifier(glassInput)
            .margin({ bottom: 16 })
            .enabled(!this.isLoading)
            .enterKeyType(EnterKeyType.Done)
            .onChange((value: string) => {
              this.password = value;
            })
            .onSubmit(() => {
              this.submit();
            })

          ErrorBanner({ message: this.errorMessage })

          Button() {
            Row({ space: 8 }) {
              if (this.isLoading) {
                LoadingProgress()
                  .width(18)
                  .height(18)
                  .color($r('app.color.on_primary'))
              }
              Text($r('app.string.action_login'))
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.on_primary'))
            }
          }
          .width('100%')
          .height(42)
          .attributeModifier(glassPrimaryButton)
          .enabled(!this.isLoading)
          .onClick(() => {
            this.submit();
          })
        }
        .width('100%')
        .constraintSize({ maxWidth: 512 })
        .padding({ left: 16, right: 16, top: 16, bottom: 16 })
      }
      .width('100%')
      .constraintSize({ maxHeight: '100%' })
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_background'))
    .justifyContent(FlexAlign.Center)
  }

  private async submit(): Promise<void> {
    if (this.isLoading) {
      return;
    }
    this.isLoading = true;
    this.errorMessage = '';
    const result = await AppState.getInstance().login(this.username, this.password);
    this.isLoading = false;
    if (result.isSuccess) {
      this.onLoginSuccess();
    } else {
      this.errorMessage = result.error;
    }
  }
}
