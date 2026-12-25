import { AppState } from '../common/AppState';
import { ErrorBanner } from '../components/CommonComponents';
import { I18n } from '../common/I18n';
import { glassCardColumn, glassInput, glassPrimaryButton } from '../common/GlassTheme';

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
          Column() {
            Column() {
              Text('✦')
                .fontSize(26)
                .fontColor('#FFFFFF')
                .fontWeight(FontWeight.Bold)
            }
            .width(56)
            .height(56)
            .justifyContent(FlexAlign.Center)
            .linearGradient({
              angle: 135,
              colors: [['#5C9BFF', 0.0], ['#7C6CFF', 0.55], ['#38D6B0', 1.0]]
            })
            .borderRadius(28)
            .border({ width: 1, color: '#80FFFFFF' })
            .shadow({ radius: 20, color: 'rgba(60,110,235,0.35)', offsetX: 0, offsetY: 8 })
            .margin({ bottom: 14 })

            Text($r('app.string.page_login'))
              .fontSize(26)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .width('100%')
              .margin({ bottom: 20 })

            Text($r('app.string.label_username'))
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
              .alignSelf(ItemAlign.Start)
              .margin({ bottom: 6 })

            TextInput({ placeholder: $r('app.string.hint_username'), text: this.username })
              .width('100%')
              .height(46)
              .fontSize(15)
              .attributeModifier(glassInput)
              .onChange((value: string) => {
                this.username = value;
              })

            Text($r('app.string.label_password'))
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
              .alignSelf(ItemAlign.Start)
              .margin({ top: 14, bottom: 6 })

            TextInput({ placeholder: $r('app.string.hint_password'), text: this.password })
              .type(InputType.Password)
              .width('100%')
              .height(46)
              .fontSize(15)
              .attributeModifier(glassInput)
              .onChange((value: string) => {
                this.password = value;
              })

            ErrorBanner({ message: this.errorMessage })
              .margin({ top: 14 })

            Button($r('app.string.action_login'))
              .width('100%')
              .height(48)
              .fontSize(16)
              .margin({ top: 10 })
              .attributeModifier(glassPrimaryButton)
              .enabled(!this.isLoading)
              .onClick(() => {
                this.submit();
              })
          }
          .width('100%')
          .padding(18)
          .attributeModifier(glassCardColumn)
          .alignItems(HorizontalAlign.Start)

          Text(I18n.t('login_hint'))
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .lineHeight(20)
            .width('100%')
            .margin({ top: 14 })
            .padding({ left: 14, right: 14, top: 12, bottom: 12 })
            .backgroundColor($r('app.color.glass_chip'))
            .backgroundBlurStyle(BlurStyle.Thin)
            .border({ width: 1, color: $r('app.color.glass_border') })
            .borderRadius(16)
        }
        .width('100%')
        .padding({ left: '5%', right: '5%', top: 20, bottom: 24 })
      }
      .width('100%')
      .constraintSize({ maxHeight: '100%' })
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }

  private async submit(): Promise<void> {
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
