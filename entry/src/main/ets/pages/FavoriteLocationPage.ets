import { AppState } from '../common/AppState';
import { I18n } from '../common/I18n';
import { EmptyStateView } from '../components/CommonComponents';
import { FavoriteLocation } from '../model/Entities';

@Component
export struct FavoriteLocationPage {
  @State locations: FavoriteLocation[] = [];

  build() {
    NavDestination() {
      if (this.locations.length === 0) {
        Column() {
          EmptyStateView({ message: I18n.t('favorite_locations_empty') })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor($r('app.color.page_background'))
      } else {
        List({ space: 10 }) {
          ForEach(this.locations, (location: FavoriteLocation) => {
            ListItem() {
              Row({ space: 10 }) {
                Column({ space: 4 }) {
                  Text(location.label.length > 0 ? location.label : I18n.t('map_default_address'))
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(location.address)
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary'))
                    .maxLines(2)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(`${location.latitude.toFixed(6)}, ${location.longitude.toFixed(6)}`)
                    .fontSize(11)
                    .fontColor($r('app.color.text_secondary'))
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)

                Button({ type: ButtonType.Circle }) {
                  Image($r('app.media.ic_x'))
                    .width(22)
                    .height(22)
                    .fillColor($r('app.color.danger'))
                }
                .width(42)
                .height(42)
                .padding(0)
                .backgroundColor(Color.Transparent)
                .accessibilityText($r('app.string.action_remove'))
                .onClick(() => {
                  this.locations = AppState.getInstance().removeFavoriteLocation(location.latitude, location.longitude);
                })
              }
              .width('100%')
              .padding(14)
              .backgroundColor($r('app.color.card_background'))
              .borderRadius(18)
            }
          }, (location: FavoriteLocation): string => `${location.latitude}_${location.longitude}`)
        }
        .width('100%')
        .height('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 20 })
        .backgroundColor($r('app.color.page_background'))
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      }
    }
    .title(I18n.t('page_favorite_locations'))
    .backgroundColor($r('app.color.page_background'))
    .onReady(() => {
      this.locations = AppState.getInstance().getFavoriteLocations();
    })
  }
}
