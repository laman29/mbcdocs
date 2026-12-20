import { AppLog } from '../common/AppLog';
import { tr } from '../common/I18n';

@Entry
@Component
struct LogPage {
  @StorageLink('mbcdocsLang') lang: string = 'zh';
  @State lines: string[] = [];
  private timer: number = -1;
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.reload();
    this.timer = setInterval(() => {
      this.reload();
    }, 1000);
    setTimeout(() => {
      this.focusList();
    }, 400);
  }

  aboutToDisappear(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  onPageShow(): void {
    setTimeout(() => {
      this.focusList();
    }, 300);
  }

  private focusList(): void {
    try {
      this.getUIContext().getFocusController().requestFocus('logList');
    } catch (err) {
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
    List({ scroller: this.scroller, initialIndex: 0 }) {
      ListItem() {
        Row() {
          Row() {
            Text(tr(this.lang, 'log_title'))
              .fontSize(15)
              .fontColor('#000000')
              .layoutWeight(1)
            Button(tr(this.lang, 'clear'))
              .fontSize(13)
              .height(34)
              .focusable(false)
              .padding({ left: 14, right: 14 })
              .borderRadius(8)
              .backgroundColor('#F2F2F2')
              .fontColor('#000000')
              .onClick(() => {
                AppLog.instance().clear();
                this.reload();
              })
          }
          .width('70%')
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .padding({ top: 33, bottom: 6 })
        .focusable(false)
      }
      .focusable(false)
      ForEach(this.lines, (l: string) => {
        ListItem() {
          Row() {
            Text(l)
              .fontSize(10)
              .fontColor('#000000')
              .width('70%')
              .textAlign(TextAlign.Start)
              .lineHeight(14)
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .focusable(false)
        }
        .focusable(false)
      })
      if (this.lines.length === 0) {
        ListItem() {
          Row() {
            Text(tr(this.lang, 'no_logs'))
              .fontSize(12)
              .fontColor('#999999')
              .width('70%')
              .textAlign(TextAlign.Center)
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .focusable(false)
        }
        .focusable(false)
      }
    }
    .width('100%')
    .height('100%')
    .id('logList')
    .scrollBar(BarState.Off)
    .clip(false)
    .cachedCount(40)
    .contentEndOffset(33)
    .focusable(true)
    .focusOnTouch(true)
    .defaultFocus(true)
    .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
    .backgroundColor('#FFFFFF')
  }
}
