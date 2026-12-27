import { getParas } from '../common/Content';
import { tr } from '../common/I18n';

@Entry
@Component
struct Mbc {
  private scroller: Scroller = new Scroller();
  @StorageLink('mbcdocsLang') @Watch('onLangChange') lang: string = 'zh';
  @State paras: string[] = [];

  aboutToAppear(): void {
    this.paras = getParas(this.lang);
    setTimeout(() => {
      this.focusList();
    }, 400);
  }

  onLangChange(): void {
    this.paras = getParas(this.lang);
  }

  onPageShow(): void {
    setTimeout(() => {
      this.focusList();
    }, 300);
  }

  private focusList(): void {
    try {
      this.getUIContext().getFocusController().requestFocus('mbcList');
    } catch (err) {
    }
  }

  build() {
    List({ scroller: this.scroller, initialIndex: 0 }) {
      ListItem() {
        Row() {
          Text(tr(this.lang, 'mbc_title'))
            .fontSize(15)
            .fontColor('#000000')
            .width('100%')
            .textAlign(TextAlign.Center)
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .padding({ top: 33, bottom: 6 })
        .focusable(false)
      }
      .focusable(false)
      ForEach(this.paras, (p: string) => {
        ListItem() {
          Row() {
            Text(p)
              .fontSize(11)
              .fontColor('#000000')
              .lineHeight(16)
              .width('64%')
              .textAlign(TextAlign.Start)
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .focusable(false)
          .padding({ top: 6, bottom: 6 })
        }
        .focusable(false)
      })
    }
    .width('100%')
    .height('100%')
    .id('mbcList')
    .scrollBar(BarState.Off)
    .clip(false)
    .cachedCount(40)
    .contentEndOffset(60)
    .focusable(true)
    .focusOnTouch(true)
    .defaultFocus(true)
    .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
    .backgroundColor('#FFFFFF')
  }
}
