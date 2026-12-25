@Component
export struct GlassBackdrop {
  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          angle: 155,
          colors: [[$r('app.color.bg_top'), 0.0], [$r('app.color.bg_mid'), 0.5], [$r('app.color.bg_bottom'), 1.0]]
        })
      Column()
        .width(340)
        .height(340)
        .borderRadius(170)
        .radialGradient({
          center: [170, 170],
          radius: 170,
          colors: [[$r('app.color.blob_blue'), 0.0], ['rgba(255,255,255,0)', 1.0]]
        })
        .position({ x: -110, y: -120 })
      Column()
        .width(300)
        .height(300)
        .borderRadius(150)
        .radialGradient({
          center: [150, 150],
          radius: 150,
          colors: [[$r('app.color.blob_violet'), 0.0], ['rgba(255,255,255,0)', 1.0]]
        })
        .position({ x: 190, y: 70 })
      Column()
        .width(360)
        .height(360)
        .borderRadius(180)
        .radialGradient({
          center: [180, 180],
          radius: 180,
          colors: [[$r('app.color.blob_mint'), 0.0], ['rgba(255,255,255,0)', 1.0]]
        })
        .position({ x: -130, y: 420 })
      Column()
        .width(280)
        .height(280)
        .borderRadius(140)
        .radialGradient({
          center: [140, 140],
          radius: 140,
          colors: [[$r('app.color.blob_pink'), 0.0], ['rgba(255,255,255,0)', 1.0]]
        })
        .position({ x: 170, y: 560 })
      Column()
        .width(320)
        .height(320)
        .borderRadius(160)
        .radialGradient({
          center: [160, 160],
          radius: 160,
          colors: [[$r('app.color.blob_amber'), 0.0], ['rgba(255,255,255,0)', 1.0]]
        })
        .position({ x: -100, y: 700 })
    }
    .width('100%')
    .height('100%')
  }
}
