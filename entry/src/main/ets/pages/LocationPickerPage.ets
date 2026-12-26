import { abilityAccessCtrl, common, PermissionRequestResult, Permissions } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { geoLocationManager } from '@kit.LocationKit';
import { MapComponent, map, mapCommon, site } from '@kit.MapKit';
import { AppState } from '../common/AppState';
import { glassInput, glassPrimaryButton, glassSmallColumn, glassSmallRow } from '../common/GlassTheme';
import { I18n } from '../common/I18n';
import { Logger } from '../common/Logger';
import { bd09ToGcj02, distanceInMeters, gcj02ToBd09, GeoCoordinate, wgs84ToGcj02 } from '../common/CoordinateConverter';
import { CallOutcome, runCatching, safeCallOutcome } from '../common/Result';
import { ErrorBanner } from '../components/CommonComponents';
import { FavoriteLocation } from '../model/Entities';
import { LocationPoint } from '../model/SignModels';

export interface LocationPickerParam {
  initialLatitude: number;
  initialLongitude: number;
  initialAddress: string;
  isTeacherLocationAvailable: boolean;
  teacherLatitude: number;
  teacherLongitude: number;
  teacherRange: number;
  onConfirm: (point: LocationPoint) => void;
}

@Component
export struct LocationPickerPage {
  @State selectedLatitude: number = 39.9042;
  @State selectedLongitude: number = 116.4074;
  @State selectedAddress: string = '';
  @State searchQuery: string = '';
  @State searchResults: site.Site[] = [];
  @State isMapReady: boolean = false;
  @State isSearching: boolean = false;
  @State isResolvingAddress: boolean = false;
  @State isLocating: boolean = false;
  @State errorMessage: string = '';
  @State isSearchOpen: boolean = false;
  @State isFavoritesOpen: boolean = false;
  @State favoriteLocations: FavoriteLocation[] = [];
  private isDisposed: boolean = false;
  private pathStack: NavPathStack | null = null;
  private mapController: map.MapComponentController | null = null;
  private onConfirm: ((point: LocationPoint) => void) | null = null;
  private isTeacherLocationAvailable: boolean = false;
  private teacherLatitude: number = 0;
  private teacherLongitude: number = 0;
  private teacherMapLatitude: number = 0;
  private teacherMapLongitude: number = 0;
  private teacherRange: number = 0;
  private teacherCircle: map.MapCircle | null = null;
  private teacherMarker: map.Marker | null = null;
  private currentZoom: number = 16;
  private geocodeSequence: number = 0;
  private searchSequence: number = 0;
  private mapClickListener = (coordinate: mapCommon.LatLng | undefined | null): void => {
    if (this.isDisposed || coordinate === undefined || coordinate === null) {
      return;
    }
    this.selectCoordinate(coordinate, true);
  };
  private cameraIdleListener = (): void => {
    if (this.isDisposed) {
      return;
    }
    this.onCameraIdle();
  };
  private mapLoadListener = (): void => {
    if (this.isDisposed) {
      return;
    }
    this.isMapReady = true;
  };
  private mapErrorListener = (error: BusinessError | undefined | null): void => {
    if (this.isDisposed || error === undefined || error === null) {
      return;
    }
    Logger.error('map error: ' + (error.message ?? ''));
    this.errorMessage = I18n.t('map_load_failed', error.message ?? '');
  };
  private mapOptions: mapCommon.MapOptions = {
    position: {
      target: {
        latitude: 39.9042,
        longitude: 116.4074
      },
      zoom: 16
    },
    rotateGesturesEnabled: false,
    tiltGesturesEnabled: false,
    zoomControlsEnabled: true,
    myLocationControlsEnabled: false
  };

  aboutToDisappear(): void {
    this.isDisposed = true;
    this.geocodeSequence++;
    this.searchSequence++;
    const controller: map.MapComponentController | null = this.mapController;
    this.mapController = null;
    runCatching(() => {
      if (controller !== null) {
        controller.off('mapClick', this.mapClickListener as () => void);
        controller.off('cameraIdle', this.cameraIdleListener);
        controller.off('mapLoad', this.mapLoadListener);
        controller.off('error', this.mapErrorListener as () => void);
      }
    });
    runCatching(() => {
      this.teacherCircle?.remove();
      this.teacherMarker?.remove();
    });
    this.teacherCircle = null;
    this.teacherMarker = null;
  }

  build() {
    NavDestination() {
      Column() {
        Column() {
          Text(I18n.t('map_coords', this.displayLongitude(), this.displayLatitude()))
            .width('100%')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .alignSelf(ItemAlign.Start)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(I18n.t('map_location_label', this.isResolvingAddress ? I18n.t('map_resolving') : this.displayAddress()))
            .width('100%')
            .fontSize(14)
            .fontColor($r('app.color.text_secondary'))
            .margin({ top: 6 })
            .alignSelf(ItemAlign.Start)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 8, bottom: 10 })
        .alignItems(HorizontalAlign.Start)

        ErrorBanner({ message: this.errorMessage })
          .padding({ left: 16, right: 16 })

        Stack({ alignContent: Alignment.TopStart }) {
          MapComponent({
            mapOptions: this.mapOptions,
            mapCallback: (error: BusinessError | null | undefined, controller: map.MapComponentController | null | undefined): void => {
              Logger.info('map callback error=' + (error === undefined || error === null ? 'none' : String(error.code) + ':' + error.message) +
                ' controller=' + (controller === undefined || controller === null ? 'none' : 'ready'));
              if (this.isDisposed) {
                return;
              }
              if (error !== undefined && error !== null) {
                this.errorMessage = I18n.t('map_load_failed', error.message ?? '');
                return;
              }
              if (controller === undefined || controller === null) {
                this.errorMessage = I18n.t('map_load_failed', '');
                return;
              }
              this.mapController = controller;
              this.isMapReady = true;
              controller.on('mapClick', this.mapClickListener);
              controller.on('cameraIdle', this.cameraIdleListener);
              controller.on('mapLoad', this.mapLoadListener);
              controller.on('error', this.mapErrorListener);
              this.moveToSelection();
              this.showTeacherRange();
            }
          })
            .width('100%')
            .height('100%')

          Column({ space: 0 }) {
            Text('●')
              .fontSize(30)
              .fontColor($r('app.color.primary'))
              .textShadow({ radius: 4, color: '#66FFFFFF', offsetX: 0, offsetY: 2 })
            Text('▾')
              .fontSize(24)
              .fontColor($r('app.color.primary'))
              .margin({ top: -15 })
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .hitTestBehavior(HitTestMode.None)

          if (!this.isMapReady) {
            Column() {
              LoadingProgress()
                .width(36)
                .height(36)
                .color($r('app.color.primary'))
              Text(I18n.t('map_loading'))
                .fontSize(13)
                .fontColor($r('app.color.text_secondary'))
                .margin({ top: 8 })
            }
            .padding(20)
            .backgroundColor($r('app.color.card_background'))
            .borderRadius(20)
            .align(Alignment.Center)
          }

          if (this.isSearchOpen) {
            Column() {
              Row({ space: 8 }) {
                TextInput({ placeholder: I18n.t('map_search_placeholder'), text: this.searchQuery })
                  .layoutWeight(1)
                  .height(40)
                  .attributeModifier(glassInput)
                  .onChange((value: string) => {
                    this.searchQuery = value;
                  })
                Button(this.isSearching ? I18n.t('map_searching') : I18n.t('map_search'))
                  .height(40)
                  .padding({ left: 14, right: 14 })
                  .fontSize(13)
                  .attributeModifier(glassPrimaryButton)
                  .enabled(!this.isSearching)
                  .onClick(() => {
                    this.searchPlaces();
                  })
              }
              .width('100%')

              if (this.searchResults.length > 0) {
                Scroll() {
                  Column({ space: 6 }) {
                    ForEach(this.searchResults, (item: site.Site) => {
                      Column() {
                        Text(this.siteName(item))
                          .width('100%')
                          .fontSize(13)
                          .fontWeight(FontWeight.Medium)
                          .fontColor($r('app.color.text_primary'))
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                        Text(this.siteAddress(item))
                          .width('100%')
                          .fontSize(11)
                          .fontColor($r('app.color.text_secondary'))
                          .maxLines(2)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .margin({ top: 3 })
                      }
                      .width('100%')
                      .padding(10)
                      .attributeModifier(glassSmallColumn)
                      .alignItems(HorizontalAlign.Start)
                      .onClick(() => {
                        this.selectSite(item);
                      })
                    }, (item: site.Site): string => this.siteKey(item))
                  }
                  .width('100%')
                }
                .width('100%')
                .constraintSize({ maxHeight: 180 })
                .scrollBar(BarState.Auto)
                .margin({ top: 8 })
              }
            }
            .width('100%')
            .padding(10)
            .backgroundColor($r('app.color.card_background'))
            .borderRadius(18)
            .border({ width: 1, color: $r('app.color.glass_border') })
            .margin(10)
            .align(Alignment.Top)
          }

          if (this.isFavoritesOpen) {
            Column({ space: 8 }) {
              Row() {
                Text(I18n.t('map_favorite_locations'))
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
                  .layoutWeight(1)
                Text('×')
                  .fontSize(20)
                  .fontColor($r('app.color.text_secondary'))
                  .onClick(() => {
                    this.isFavoritesOpen = false;
                  })
              }
              if (this.favoriteLocations.length === 0) {
                Text(I18n.t('map_favorites_empty'))
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary'))
                  .width('100%')
                  .padding({ top: 12, bottom: 12 })
              } else {
                Scroll() {
                  Column({ space: 6 }) {
                    ForEach(this.favoriteLocations, (item: FavoriteLocation) => {
                      Row({ space: 6 }) {
                        Column({ space: 3 }) {
                          Text(item.label.length > 0 ? item.label : I18n.t('map_default_address'))
                            .fontSize(13)
                            .fontWeight(FontWeight.Medium)
                            .fontColor($r('app.color.text_primary'))
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                          Text(item.address)
                            .fontSize(11)
                            .fontColor($r('app.color.text_secondary'))
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                        }
                        .layoutWeight(1)
                        .alignItems(HorizontalAlign.Start)
                        .onClick(() => {
                          this.selectFavoriteLocation(item);
                        })
                        Text('×')
                          .width(32)
                          .height(36)
                          .fontSize(18)
                          .fontColor($r('app.color.danger'))
                          .textAlign(TextAlign.Center)
                          .onClick(() => {
                            this.removeFavoriteLocation(item);
                          })
                      }
                      .width('100%')
                      .padding({ left: 10, right: 4, top: 7, bottom: 7 })
                      .attributeModifier(glassSmallRow)
                    }, (item: FavoriteLocation): string => `${item.latitude}_${item.longitude}`)
                  }
                  .width('100%')
                }
                .width('100%')
                .constraintSize({ maxHeight: 240 })
                .scrollBar(BarState.Auto)
              }
            }
            .width('70%')
            .constraintSize({ maxWidth: 300 })
            .padding(10)
            .backgroundColor($r('app.color.card_background'))
            .borderRadius(18)
            .border({ width: 1, color: $r('app.color.glass_border') })
            .margin(10)
            .align(Alignment.TopStart)
          }

          Column({ space: 10 }) {
            Text(this.isLocating ? '…' : '◎')
              .width(48)
              .height(48)
              .fontSize(22)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.on_primary'))
              .textAlign(TextAlign.Center)
              .backgroundColor($r('app.color.primary'))
              .borderRadius(14)
              .enabled(!this.isLocating)
              .onClick(() => {
                this.locateCurrentPosition();
              })
            Text('搜')
              .width(48)
              .height(48)
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.on_primary'))
              .textAlign(TextAlign.Center)
              .backgroundColor($r('app.color.primary'))
              .borderRadius(14)
              .onClick(() => {
                this.isSearchOpen = !this.isSearchOpen;
                this.isFavoritesOpen = false;
                if (!this.isSearchOpen) {
                  this.searchResults = [];
                }
              })
            Text(this.isCurrentFavorite() ? '★' : '☆')
              .width(48)
              .height(48)
              .fontSize(24)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.star'))
              .textAlign(TextAlign.Center)
              .backgroundColor($r('app.color.primary'))
              .borderRadius(14)
              .accessibilityText(I18n.t(this.isCurrentFavorite() ? 'map_favorite_remove' : 'map_favorite_add'))
              .onClick(() => {
                this.toggleFavoriteLocation();
              })
            Text('★')
              .width(48)
              .height(48)
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.on_primary'))
              .textAlign(TextAlign.Center)
              .backgroundColor($r('app.color.primary'))
              .borderRadius(14)
              .accessibilityText($r('app.string.map_favorite_locations'))
              .onClick(() => {
                this.isFavoritesOpen = !this.isFavoritesOpen;
                this.isSearchOpen = false;
                this.favoriteLocations = AppState.getInstance().getFavoriteLocations();
              })
            Text('✓')
              .width(48)
              .height(48)
              .fontSize(22)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.on_primary'))
              .textAlign(TextAlign.Center)
              .backgroundColor($r('app.color.primary'))
              .borderRadius(14)
              .onClick(() => {
                this.confirmSelection();
              })
            Text('✕')
              .width(48)
              .height(48)
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.primary_dark'))
              .textAlign(TextAlign.Center)
              .backgroundColor($r('app.color.primary_soft'))
              .borderRadius(14)
              .onClick(() => {
                this.exitPicker();
              })
          }
          .margin({ right: 10, top: 64 })
          .align(Alignment.TopEnd)
        }
        .width('100%')
        .layoutWeight(1)
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.page_background'))
    }
    .title(I18n.t('page_location_picker'))
    .backgroundColor($r('app.color.page_background'))
    .onReady((context: NavDestinationContext) => {
      this.pathStack = context.pathStack;
      this.favoriteLocations = AppState.getInstance().getFavoriteLocations();
      const param: LocationPickerParam = context.pathInfo.param as LocationPickerParam;
      if (param !== undefined && param.onConfirm !== undefined) {
        this.onConfirm = param.onConfirm;
        if (this.isValidCoordinate(param.initialLatitude, param.initialLongitude)) {
          const initial: GeoCoordinate = bd09ToGcj02({
            latitude: param.initialLatitude,
            longitude: param.initialLongitude
          });
          this.selectedLatitude = initial.latitude;
          this.selectedLongitude = initial.longitude;
          this.mapOptions.position.target = {
            latitude: initial.latitude,
            longitude: initial.longitude
          };
        }
        this.isTeacherLocationAvailable = param.isTeacherLocationAvailable && param.teacherRange > 0 &&
          this.isValidCoordinate(param.teacherLatitude, param.teacherLongitude);
        this.teacherLatitude = param.teacherLatitude;
        this.teacherLongitude = param.teacherLongitude;
        this.teacherRange = param.teacherRange;
        const teacherMap: GeoCoordinate = bd09ToGcj02({
          latitude: param.teacherLatitude,
          longitude: param.teacherLongitude
        });
        this.teacherMapLatitude = teacherMap.latitude;
        this.teacherMapLongitude = teacherMap.longitude;
        this.selectedAddress = param.initialAddress;
        this.moveToSelection();
        this.showTeacherRange();
        this.resolveAddress();
      }
    })
  }

  private exitPicker(): void {
    this.isSearchOpen = false;
    if (this.pathStack !== null) {
      this.pathStack.pop();
    }
  }

  private displayLongitude(): string {
    const bd: GeoCoordinate = gcj02ToBd09({
      latitude: this.selectedLatitude,
      longitude: this.selectedLongitude
    });
    return bd.longitude.toFixed(5);
  }

  private displayLatitude(): string {
    const bd: GeoCoordinate = gcj02ToBd09({
      latitude: this.selectedLatitude,
      longitude: this.selectedLongitude
    });
    return bd.latitude.toFixed(5);
  }

  private showTeacherRange(): void {
    const controller: map.MapComponentController | null = this.mapController;
    if (controller === null || !this.isTeacherLocationAvailable) {
      return;
    }
    runCatching(() => {
      this.teacherCircle?.remove();
      this.teacherMarker?.remove();
    });
    this.teacherCircle = null;
    this.teacherMarker = null;
    safeCallOutcome<void>(async () => {
      this.teacherCircle = await controller.addCircle({
        center: {
          latitude: this.teacherMapLatitude,
          longitude: this.teacherMapLongitude
        },
        radius: this.teacherRange,
        fillColor: 0x220FA697,
        strokeColor: 0xAA0FA697,
        strokeWidth: 3,
        clickable: false
      });
      this.teacherMarker = await controller.addMarker({
        position: {
          latitude: this.teacherMapLatitude,
          longitude: this.teacherMapLongitude
        },
        title: I18n.t('map_teacher_location'),
        snippet: I18n.t('map_teacher_range', Math.round(this.teacherRange)),
        clickable: true,
        draggable: false
      });
    });
  }

  private locateCurrentPosition(): void {
    if (this.isLocating) {
      return;
    }
    this.isLocating = true;
    this.errorMessage = '';
    const context: common.Context = this.getUIContext().getHostContext() as common.Context;
    const atManager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
    const permissions: Array<Permissions> = ['ohos.permission.APPROXIMATELY_LOCATION', 'ohos.permission.LOCATION'];
    safeCallOutcome<PermissionRequestResult>(async () => {
      return await atManager.requestPermissionsFromUser(context, permissions);
    }).then((outcome: CallOutcome<PermissionRequestResult>) => {
      if (!outcome.isSuccess || outcome.data === null) {
        this.isLocating = false;
        this.errorMessage = I18n.t('map_locate_permission_failed', outcome.error);
        return;
      }
      const results: number[] = outcome.data.authResults;
      if (results.length === 0 || results[0] !== 0) {
        this.isLocating = false;
        this.errorMessage = I18n.t('map_locate_permission_denied');
        return;
      }
      const isPreciseGranted: boolean = results.length > 1 && results[1] === 0;
      this.requestCurrentLocation(isPreciseGranted);
    });
  }

  private requestCurrentLocation(isPreciseGranted: boolean): void {
    const request: geoLocationManager.CurrentLocationRequest = {
      priority: isPreciseGranted ? geoLocationManager.LocationRequestPriority.ACCURACY :
        geoLocationManager.LocationRequestPriority.LOW_POWER,
      scenario: geoLocationManager.LocationRequestScenario.UNSET,
      maxAccuracy: 100,
      timeoutMs: 12000
    };
    safeCallOutcome<geoLocationManager.Location>(async () => {
      return await geoLocationManager.getCurrentLocation(request);
    }).then((outcome: CallOutcome<geoLocationManager.Location>) => {
      this.isLocating = false;
      if (!outcome.isSuccess || outcome.data === null) {
        this.errorMessage = I18n.t('map_locate_failed', outcome.error);
        return;
      }
      const converted: GeoCoordinate = wgs84ToGcj02({
        latitude: outcome.data.latitude,
        longitude: outcome.data.longitude
      });
      if (!this.isValidCoordinate(converted.latitude, converted.longitude)) {
        this.errorMessage = I18n.t('map_locate_failed', '');
        return;
      }
      this.currentZoom = 17;
      this.selectCoordinate({
        latitude: converted.latitude,
        longitude: converted.longitude
      }, true);
    });
  }

  private isValidCoordinate(latitude: number, longitude: number): boolean {
    return !Number.isNaN(latitude) && !Number.isNaN(longitude) &&
      latitude >= -90 && latitude <= 90 && longitude >= -180 && longitude <= 180;
  }

  private coordinateKey(latitude: number, longitude: number): string {
    return latitude.toFixed(6) + ',' + longitude.toFixed(6);
  }

  private currentLocationPoint(): FavoriteLocation {
    const location: GeoCoordinate = gcj02ToBd09({
      latitude: this.selectedLatitude,
      longitude: this.selectedLongitude
    });
    const address: string = this.displayAddress();
    return {
      label: address,
      latitude: Number(location.latitude.toFixed(6)),
      longitude: Number(location.longitude.toFixed(6)),
      address: address
    };
  }

  private isCurrentFavorite(): boolean {
    const selected: FavoriteLocation = this.currentLocationPoint();
    return this.favoriteLocations.some((item: FavoriteLocation): boolean =>
      Math.abs(item.latitude - selected.latitude) < 0.000001 &&
      Math.abs(item.longitude - selected.longitude) < 0.000001);
  }

  private toggleFavoriteLocation(): void {
    const selected: FavoriteLocation = this.currentLocationPoint();
    const state: AppState = AppState.getInstance();
    if (this.isCurrentFavorite()) {
      this.favoriteLocations = state.removeFavoriteLocation(selected.latitude, selected.longitude);
    } else {
      this.favoriteLocations = state.addFavoriteLocation(selected);
    }
  }

  private removeFavoriteLocation(location: FavoriteLocation): void {
    this.favoriteLocations = AppState.getInstance().removeFavoriteLocation(location.latitude, location.longitude);
  }

  private selectFavoriteLocation(location: FavoriteLocation): void {
    const selected: GeoCoordinate = bd09ToGcj02({
      latitude: location.latitude,
      longitude: location.longitude
    });
    this.selectCoordinate({
      latitude: selected.latitude,
      longitude: selected.longitude
    }, true, location.address);
    this.isFavoritesOpen = false;
  }

  private displayAddress(): string {
    return this.selectedAddress.trim().length > 0 ? this.selectedAddress.trim() : I18n.t('map_default_address');
  }

  private siteName(item: site.Site): string {
    return item.name !== undefined && item.name.length > 0 ? item.name : I18n.t('map_default_address');
  }

  private siteAddress(item: site.Site): string {
    if (item.formatAddress !== undefined && item.formatAddress.length > 0) {
      return item.formatAddress;
    }
    return this.siteName(item);
  }

  private siteKey(item: site.Site): string {
    const location: string = item.location === undefined ? '' :
      this.coordinateKey(item.location.latitude, item.location.longitude);
    return item.siteId + '_' + location;
  }

  private onCameraIdle(): void {
    if (this.isDisposed || this.mapController === null) {
      return;
    }
    const controller: map.MapComponentController | null = this.mapController;
    if (controller === null) {
      return;
    }
    const position: mapCommon.CameraPosition = controller.getCameraPosition();
    if (position === undefined || position === null || position.target === undefined || position.target === null) {
      return;
    }
    this.currentZoom = position.zoom;
    const key: string = this.coordinateKey(position.target.latitude, position.target.longitude);
    if (key !== this.coordinateKey(this.selectedLatitude, this.selectedLongitude)) {
      this.selectCoordinate(position.target, false);
    }
  }

  private selectCoordinate(coordinate: mapCommon.LatLng, isMoveCamera: boolean, preferredAddress: string = ''): void {
    if (this.isDisposed || coordinate === undefined || coordinate === null) {
      return;
    }
    if (!this.isValidCoordinate(coordinate.latitude, coordinate.longitude)) {
      return;
    }
    this.selectedLatitude = Number(coordinate.latitude.toFixed(6));
    this.selectedLongitude = Number(coordinate.longitude.toFixed(6));
    this.errorMessage = '';
    this.searchResults = [];
    if (preferredAddress.trim().length > 0) {
      this.geocodeSequence++;
      this.isResolvingAddress = false;
      this.selectedAddress = preferredAddress.trim();
    } else {
      this.resolveAddress();
    }
    if (isMoveCamera) {
      this.moveToSelection();
    }
  }

  private moveToSelection(): void {
    if (this.isDisposed || this.mapController === null) {
      return;
    }
    const target: mapCommon.LatLng = {
      latitude: this.selectedLatitude,
      longitude: this.selectedLongitude
    };
    this.mapController.animateCamera(map.newLatLng(target, Math.max(this.currentZoom, 16)), 250);
  }

  private resolveAddress(): void {
    const sequence: number = ++this.geocodeSequence;
    const latitude: number = this.selectedLatitude;
    const longitude: number = this.selectedLongitude;
    this.isResolvingAddress = true;
    const context: common.Context = this.getUIContext().getHostContext() as common.Context;
    safeCallOutcome<site.ReverseGeocodeResult>(async () => {
      return await site.reverseGeocode(context, {
        location: {
          latitude: latitude,
          longitude: longitude
        },
        radius: 200,
        isExtension: true
      });
    }).then((outcome: CallOutcome<site.ReverseGeocodeResult>) => {
      if (this.isDisposed || sequence !== this.geocodeSequence) {
        return;
      }
      this.isResolvingAddress = false;
      if (!outcome.isSuccess) {
        this.errorMessage = I18n.t('map_reverse_failed', outcome.error);
        return;
      }
      if (outcome.data !== null && outcome.data.addressDescription.trim().length > 0) {
        this.selectedAddress = outcome.data.addressDescription.trim();
      }
    });
  }

  private searchPlaces(): void {
    const query: string = this.searchQuery.trim();
    if (query.length === 0) {
      this.errorMessage = I18n.t('map_search_empty');
      return;
    }
    const sequence: number = ++this.searchSequence;
    this.isSearching = true;
    this.errorMessage = '';
    const context: common.Context = this.getUIContext().getHostContext() as common.Context;
    safeCallOutcome<site.SearchByTextResult>(async () => {
      return await site.searchByText(context, {
        query: query,
        location: {
          latitude: this.selectedLatitude,
          longitude: this.selectedLongitude
        },
        radius: 50000,
        pageIndex: 1,
        pageSize: 8
      });
    }).then((outcome: CallOutcome<site.SearchByTextResult>) => {
      if (this.isDisposed || sequence !== this.searchSequence) {
        return;
      }
      this.isSearching = false;
      if (!outcome.isSuccess) {
        this.searchResults = [];
        this.errorMessage = I18n.t('map_search_failed', outcome.error);
        return;
      }
      this.searchResults = outcome.data !== null && outcome.data.sites !== undefined ? outcome.data.sites : [];
      if (this.searchResults.length === 0) {
        this.errorMessage = I18n.t('map_no_results');
      }
    });
  }

  private selectSite(item: site.Site): void {
    if (item.location === undefined) {
      this.errorMessage = I18n.t('map_result_no_coordinate');
      return;
    }
    this.searchQuery = this.siteName(item);
    this.selectCoordinate(item.location, true, this.siteAddress(item));
  }

  private confirmSelection(): void {
    if (this.onConfirm === null) {
      return;
    }
    const selected: GeoCoordinate = gcj02ToBd09({
      latitude: this.selectedLatitude,
      longitude: this.selectedLongitude
    });
    if (this.isTeacherLocationAvailable) {
      const distance: number = distanceInMeters(selected, {
        latitude: this.teacherLatitude,
        longitude: this.teacherLongitude
      });
      if (distance > this.teacherRange) {
        this.errorMessage = I18n.t('map_out_of_range', Math.round(distance), Math.round(this.teacherRange));
        return;
      }
    }
    const point: LocationPoint = {
      latitude: Number(selected.latitude.toFixed(6)),
      longitude: Number(selected.longitude.toFixed(6)),
      address: this.displayAddress()
    };
    this.errorMessage = '';
    this.onConfirm(point);
    if (this.pathStack !== null) {
      this.pathStack.pop();
    }
  }
}
