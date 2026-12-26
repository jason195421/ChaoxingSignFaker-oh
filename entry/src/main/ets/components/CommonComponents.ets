import { ActivityViewStatus, Course, SignActivity } from '../model/Entities';
import { resolveSignType, SignType, signTypeName } from '../model/SignModels';
import { resolveActivityStatus } from '../common/AppState';
import { I18n } from '../common/I18n';

export function signTypeIcon(type: SignType): Resource {
  switch (type) {
    case SignType.PASSWORD:
      return $r('app.media.ic_binary');
    case SignType.GESTURE:
      return $r('app.media.ic_pattern_locking');
    case SignType.LOCATION:
      return $r('app.media.ic_map_pin');
    case SignType.QRCODE:
      return $r('app.media.ic_scan_qr_code');
    case SignType.PHOTO:
      return $r('app.media.ic_square_mouse_pointer');
    default:
      return $r('app.media.ic_clipboard_pen_line');
  }
}

@Component
export struct ListSearchField {
  @Link query: string;
  @Prop placeholder: ResourceStr = '';
  @State isFocused: boolean = false;

  build() {
    Row() {
      Image($r('app.media.ic_search'))
        .width(24)
        .height(24)
        .fillColor($r('app.color.text_secondary'))
        .margin({ left: 14 })
      TextInput({ text: this.query, placeholder: this.placeholder })
        .layoutWeight(1)
        .height(50)
        .padding({ left: 12, right: 8 })
        .fontSize(16)
        .fontColor($r('app.color.text_primary'))
        .placeholderColor($r('app.color.text_secondary'))
        .caretColor($r('app.color.primary'))
        .backgroundColor(Color.Transparent)
        .enterKeyType(EnterKeyType.Search)
        .onFocus(() => {
          this.isFocused = true;
        })
        .onBlur(() => {
          this.isFocused = false;
        })
        .onChange((value: string) => {
          this.query = value;
        })
      if (this.query.length > 0) {
        Button({ type: ButtonType.Circle }) {
          Image($r('app.media.ic_x'))
            .width(24)
            .height(24)
            .fillColor($r('app.color.text_secondary'))
        }
        .width(48)
        .height(48)
        .padding(0)
        .accessibilityText($r('app.string.action_clear_search'))
        .backgroundColor(Color.Transparent)
        .onClick(() => {
          this.query = '';
        })
      }
    }
    .width('100%')
    .height(56)
    .border({ width: this.isFocused ? 2 : 1, color: this.isFocused ? $r('app.color.primary') : $r('app.color.outline') })
    .borderRadius(18)
    .backgroundColor($r('app.color.page_background'))
  }
}

@Component
export struct StarButton {
  @Prop isPreferred: boolean = false;
  onToggle: () => void = () => {};

  build() {
    Button({ type: ButtonType.Circle }) {
      Image($r('app.media.ic_star_fill'))
        .width(24)
        .height(24)
        .fillColor(this.isPreferred ? $r('app.color.star') : $r('app.color.star_inactive'))
        .animation({ duration: 200 })
    }
    .width(48)
    .height(48)
    .padding(0)
    .margin({ right: 10 })
    .backgroundColor(Color.Transparent)
    .accessibilityText(this.isPreferred ? $r('app.string.unstar_item') : $r('app.string.star_item'))
    .onClick(() => {
      this.onToggle();
    })
  }
}

@Component
export struct CourseCard {
  @Prop course: Course;
  @Prop mergedCount: number = 1;
  onTogglePreferred: () => void = () => {};
  onOpen: () => void = () => {};

  build() {
    Row() {
      Row({ space: 14 }) {
        Stack() {
          Image($r('app.media.ic_square_stack'))
            .width(26)
            .height(26)
            .fillColor($r('app.color.primary'))
          if (this.course.imageUrl.length > 0) {
            Image(this.course.imageUrl.replace('http://', 'https://'))
              .width(55)
              .height(55)
              .objectFit(ImageFit.Cover)
          }
        }
        .width(55)
        .height(55)
        .backgroundColor($r('app.color.primary_soft'))
        .borderRadius(3)
        .clip(true)

        Column({ space: 2 }) {
          Row({ space: 2 }) {
            Text(this.course.courseName.replace(/\n/g, ''))
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.on_primary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .flexShrink(1)
            if (this.mergedCount > 1) {
              Text(`(x${this.mergedCount})`)
                .fontSize(11)
                .fontColor($r('app.color.on_primary'))
                .opacity(0.8)
                .flexShrink(0)
            }
          }
          .width('100%')
          if (this.course.teacherName.trim().length > 0) {
            Text(this.course.teacherName.replace(/\n/g, ''))
              .fontSize(14)
              .fontColor($r('app.color.on_primary'))
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          if (this.course.schools.trim().length > 0) {
            Text(this.course.schools.replace(/\n/g, ''))
              .fontSize(12)
              .fontColor($r('app.color.on_primary'))
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .layoutWeight(1)
      .padding({ left: 20, top: 10, bottom: 10 })
      .onClick(() => {
        this.onOpen();
      })
      StarButton({ isPreferred: this.course.isPreferred, onToggle: this.onTogglePreferred })
    }
    .width('100%')
    .backgroundColor($r('app.color.primary'))
    .borderRadius(18)
  }
}

@Component
export struct ActivityCard {
  @Prop activity: SignActivity;
  @Prop isShowCourse: boolean = false;
  onOpen: (activity: SignActivity) => void = () => {};

  build() {
    Row({ space: 4 }) {
      Stack({ alignContent: Alignment.TopEnd }) {
        Image(signTypeIcon(resolveSignType(this.activity.otherId)))
          .width(48)
          .height(48)
          .fillColor(this.activity.status === 1 ? $r('app.color.primary') : $r('app.color.divider'))
          .accessibilityText(signTypeName(resolveSignType(this.activity.otherId)))
        if (this.isRecent()) {
          Column()
            .width(16)
            .height(16)
            .borderRadius(8)
            .backgroundColor($r('app.color.recent_activity'))
            .border({ width: 3, color: $r('app.color.page_background') })
        }
      }

      Column() {
        Text(this.activity.name)
          .fontSize(16)
          .lineHeight(22)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.isShowCourse) {
          Text(this.activity.courseName)
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        Text(I18n.t('activity_start_time', this.formatTime(this.activity.startTime)))
          .fontSize(12)
          .lineHeight(15)
          .fontColor($r('app.color.text_secondary'))
        Text(I18n.t('activity_end_time', this.endText()))
          .fontSize(12)
          .lineHeight(15)
          .fontColor($r('app.color.text_secondary'))
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      if (this.isShowCourse) {
        Text(this.statusText())
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.on_primary_soft'))
          .backgroundColor($r('app.color.primary_soft'))
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .borderRadius(14)
      }
    }
    .width('100%')
    .padding({ top: 4, bottom: 4 })
    .onClick(() => {
      this.onOpen(this.activity);
    })
  }

  private isRecent(): boolean {
    const elapsed: number = Date.now() - this.activity.startTime;
    return this.activity.status === 1 && elapsed >= 0 && elapsed <= 600000;
  }

  private statusText(): Resource {
    const status = resolveActivityStatus(this.activity);
    if (status === ActivityViewStatus.SIGNED) {
      return $r('app.string.status_signed');
    }
    return status === ActivityViewStatus.READY ? $r('app.string.status_ready') : $r('app.string.status_ended');
  }

  private endText(): string {
    if (this.activity.nameFour.length > 0) {
      return this.activity.nameFour;
    }
    return this.activity.endTime > 0 ? this.formatTime(this.activity.endTime) : I18n.t('activity_manual_end');
  }

  private formatTime(timestamp: number): string {
    const date: Date = new Date(timestamp);
    const year: string = date.getFullYear() === new Date().getFullYear() ? '' : date.getFullYear() + '-';
    const month: string = (date.getMonth() + 1).toString().padStart(2, '0');
    const day: string = date.getDate().toString().padStart(2, '0');
    const hour: string = date.getHours().toString().padStart(2, '0');
    const minute: string = date.getMinutes().toString().padStart(2, '0');
    return `${year}${month}-${day} ${hour}:${minute}`;
  }
}

@Component
export struct EmptyStateView {
  @Prop message: ResourceStr = '';
  @Prop icon: Resource = $r('app.media.ic_circle_question_mark');

  build() {
    Column({ space: 8 }) {
      Image(this.icon)
        .width(48)
        .height(48)
        .fillColor($r('app.color.text_primary'))
      Text(this.message)
        .fontSize(16)
        .fontColor($r('app.color.text_primary'))
        .lineHeight(24)
        .textAlign(TextAlign.Center)
    }
    .width('100%')
    .padding({ top: 24, bottom: 24, left: 16, right: 16 })
    .justifyContent(FlexAlign.Center)
  }
}

@Component
export struct ErrorBanner {
  @Prop message: string = '';

  build() {
    if (this.message.length > 0) {
      Row({ space: 10 }) {
        Image($r('app.media.ic_triangle_alert'))
          .width(22)
          .height(22)
          .fillColor($r('app.color.danger'))
        Text(this.message)
          .layoutWeight(1)
          .fontSize(14)
          .lineHeight(20)
          .fontColor($r('app.color.danger'))
      }
      .width('100%')
      .backgroundColor($r('app.color.danger_soft'))
      .padding(12)
      .borderRadius(16)
      .margin({ bottom: 12 })
    }
  }
}
