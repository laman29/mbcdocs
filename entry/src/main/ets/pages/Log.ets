import { router } from '@kit.ArkUI';
import { AppLog } from '../common/AppLog';


@Entry
@Component
struct LogPage {
  @State lines: string[] = [];
  private timer: number = -1;
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.reload();
    this.timer = setInterval(() => {
      this.reload();
    }, 1000);
    setTimeout(() => {
      try {
        this.getUIContext().getFocusController().requestFocus('logList');
      } catch (err) {
      }
    }, 500);
  }

  aboutToDisappear(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  private reload(): void {
    const all = AppLog.instance().lines;
    const out: string[] = [];
    for (let i = all.length - 1; i >= 0; i--) {
      out.push(all[i]);
    }
    this.lines = out;
  }

  build() {
    Column() {
      Column() {
        Row() {
          Text('日志')
            .fontSize(15)
            .fontColor('#000000')
            .layoutWeight(1)
          Button('清空')
            .fontSize(13)
            .height(34)
            .focusable(false)
            .padding({ left: 14, right: 14 })
            .borderRadius(8)
            .backgroundColor('#F2F2F2')
            .fontColor('#000000')
            .margin({ right: 6 })
            .onClick(() => {
              AppLog.instance().clear();
              this.reload();
            })
          Button('返回')
            .fontSize(13)
            .height(34)
            .focusable(false)
            .padding({ left: 14, right: 14 })
            .borderRadius(8)
            .backgroundColor('#F2F2F2')
            .fontColor('#000000')
            .onClick(() => {
              router.back();
            })
        }
        .width('100%')
        .margin({ bottom: 6 })

        if (this.lines.length === 0) {
          Text('暂无日志')
            .fontSize(12)
            .fontColor('#999999')
            .layoutWeight(1)
        } else {
          List({ scroller: this.scroller }) {
            ForEach(this.lines, (l: string) => {
              ListItem() {
                Text(l)
                  .fontSize(10)
                  .fontColor('#000000')
                  .width('100%')
                  .textAlign(TextAlign.Start)
                  .lineHeight(14)
              }
            })
          }
          .layoutWeight(1)
          .width('100%')
          .id('logList')
          .scrollBar(BarState.Off)
          .focusable(true)
        .focusOnTouch(true)
          .defaultFocus(true)
          .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
        }
      }
      .width('70%')
      .height('100%')
      .padding({ top: 33, bottom: 33 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFFFFF')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }
}
