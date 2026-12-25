import { ActivityViewStatus, Course, SignActivity } from '../model/Entities';
import { resolveActivityStatus } from '../common/AppState';
import { glassCardRow } from '../common/GlassTheme';

@Component
export struct StatusBadge {
  @Prop status: ActivityViewStatus = ActivityViewStatus.ENDED;

  build() {
    Text(this.statusText())
      .fontSize(12)
      .fontWeight(FontWeight.Medium)
      .fontColor(this.statusColor())
      .backgroundColor(this.statusBackground())
      .border({ width: 1, color: this.statusBorder() })
      .backgroundBlurStyle(BlurStyle.Thin)
      .padding({ left: 10, right: 10, top: 5, bottom: 5 })
      .borderRadius(14)
      .flexShrink(0)
  }

  private statusText(): Resource {
    if (this.status === ActivityViewStatus.SIGNED) {
      return $r('app.string.status_signed');
    }
    if (this.status === ActivityViewStatus.READY) {
      return $r('app.string.status_ready');
    }
    return $r('app.string.status_ended');
  }

  private statusColor(): ResourceColor {
    if (this.status === ActivityViewStatus.SIGNED) {
      return $r('app.color.success');
    }
    if (this.status === ActivityViewStatus.READY) {
      return $r('app.color.warning');
    }
    return $r('app.color.text_secondary');
  }

  private statusBackground(): ResourceColor {
    if (this.status === ActivityViewStatus.SIGNED) {
      return 'rgba(46,158,91,0.16)';
    }
    if (this.status === ActivityViewStatus.READY) {
      return 'rgba(237,138,26,0.18)';
    }
    return 'rgba(120,136,160,0.16)';
  }

  private statusBorder(): ResourceColor {
    if (this.status === ActivityViewStatus.SIGNED) {
      return 'rgba(46,158,91,0.30)';
    }
    if (this.status === ActivityViewStatus.READY) {
      return 'rgba(237,138,26,0.34)';
    }
    return 'rgba(120,136,160,0.26)';
  }
}

@Component
export struct CourseCard {
  @Prop course: Course;
  onTogglePreferred: (courseId: number) => void = () => {};
  onOpen: (course: Course) => void = () => {};

  build() {
    Row() {
      Column() {
        Text(this.course.courseName)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .alignSelf(ItemAlign.Start)

        Text(`${this.course.className}  ·  ${this.course.teacherName}`)
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .margin({ top: 6 })
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .alignSelf(ItemAlign.Start)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Column() {
        Text(this.course.isPreferred ? '★' : '☆')
          .fontSize(22)
          .fontColor(this.course.isPreferred ? '#F5A623' : 'rgba(120,136,160,0.55)')
          .onClick(() => {
            this.onTogglePreferred(this.course.courseId);
          })
          .padding({ left: 10, right: 2, top: 8, bottom: 8 })
      }
      .justifyContent(FlexAlign.Center)
      .flexShrink(0)

      Text('›')
        .fontSize(22)
        .fontColor($r('app.color.text_secondary'))
        .margin({ left: 2 })
        .flexShrink(0)
    }
    .width('100%')
    .padding({ left: 14, right: 12, top: 14, bottom: 14 })
    .attributeModifier(glassCardRow)
    .onClick(() => {
      this.onOpen(this.course);
    })
  }
}

@Component
export struct ActivityCard {
  @Prop activity: SignActivity;
  onOpen: (activity: SignActivity) => void = () => {};

  build() {
    Row() {
      Column() {
        Text(this.activity.name)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .alignSelf(ItemAlign.Start)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        Text(this.activity.courseName)
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .margin({ top: 6 })
          .alignSelf(ItemAlign.Start)

        Text(this.formatTime(this.activity.startTime))
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .margin({ top: 4 })
          .alignSelf(ItemAlign.Start)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      StatusBadge({ status: resolveActivityStatus(this.activity) })
        .margin({ left: 8 })
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 14, bottom: 14 })
    .attributeModifier(glassCardRow)
    .onClick(() => {
      this.onOpen(this.activity);
    })
  }

  private formatTime(timestamp: number): string {
    const date: Date = new Date(timestamp);
    const month: string = (date.getMonth() + 1).toString().padStart(2, '0');
    const day: string = date.getDate().toString().padStart(2, '0');
    const hour: string = date.getHours().toString().padStart(2, '0');
    const minute: string = date.getMinutes().toString().padStart(2, '0');
    return `${month}-${day} ${hour}:${minute}`;
  }
}

@Component
export struct EmptyStateView {
  @Prop message: ResourceStr = '';

  build() {
    Column() {
      Text('◌')
        .fontSize(38)
        .fontColor($r('app.color.primary'))
        .opacity(0.55)
      Text(this.message)
        .fontSize(14)
        .fontColor($r('app.color.text_secondary'))
        .margin({ top: 10 })
    }
    .width('100%')
    .padding({ top: 44, bottom: 44, left: 24, right: 24 })
    .justifyContent(FlexAlign.Center)
  }
}

@Component
export struct ErrorBanner {
  @Prop message: string = '';

  build() {
    if (this.message.length > 0) {
      Text(this.message)
        .width('100%')
        .fontSize(13)
        .fontColor('#B3261E')
        .backgroundColor('rgba(255,235,235,0.72)')
        .backgroundBlurStyle(BlurStyle.Thin)
        .border({ width: 1, color: 'rgba(255,255,255,0.72)' })
        .padding(12)
        .borderRadius(16)
        .margin({ bottom: 12 })
    }
  }
}
