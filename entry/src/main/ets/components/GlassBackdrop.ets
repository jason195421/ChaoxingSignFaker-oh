@Component
export struct GlassBackdrop {
  build() {
    Column()
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.page_background'))
  }
}
