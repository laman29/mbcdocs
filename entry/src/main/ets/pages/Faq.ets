import { ArcList, ArcListItem } from '@kit.ArkUI';
import { QaItem, getQA } from '../common/Content';
import { tr } from '../common/I18n';

@Entry
@Component
struct Faq {
  private scroller: Scroller = new Scroller();
  @StorageLink('mbcdocsLang') @Watch('onLangChange') lang: string = 'zh';
  @State items: QaItem[] = [];

  aboutToAppear(): void {
    this.items = getQA(this.lang);
    setTimeout(() => {
      this.focusList();
    }, 400);
  }

  onLangChange(): void {
    this.items = getQA(this.lang);
  }

  onPageShow(): void {
    setTimeout(() => {
      this.focusList();
    }, 300);
  }

  private focusList(): void {
    try {
      this.getUIContext().getFocusController().requestFocus('faqList');
    } catch (err) {
    }
  }

  build() {
    Column() {
      ArcList({ scroller: this.scroller, initialIndex: 1 }) {
        ArcListItem() {
          Row() {
            Text(tr(this.lang, 'faq_title'))
              .fontSize(15)
              .fontColor('#000000')
              .width('100%')
              .textAlign(TextAlign.Center)
          }
          .width('100%')
          .height(44)
          .justifyContent(FlexAlign.Center)
        }
        .height(44)
        .autoScale(false)
        ForEach(this.items, (it: QaItem) => {
          ArcListItem() {
            Column() {
              Text('Q: ' + it.q)
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor('#000000')
                .width('100%')
                .textAlign(TextAlign.Start)
              Text('A: ' + it.a)
                .fontSize(11)
                .fontColor('#333333')
                .lineHeight(16)
                .width('100%')
                .textAlign(TextAlign.Start)
                .margin({ top: 3 })
            }
            .alignItems(HorizontalAlign.Start)
            .width('100%')
            .padding(8)
            .borderRadius(10)
            .border({ width: 1, color: '#DDDDDD' })
            .margin({ bottom: 4 })
            .onClick(() => {
            })
            .gesture(LongPressGesture().onAction(() => {
            }))
          }
          .autoScale(true)
        })
      }
      .width('70%')
      .height('100%')
      .scrollBar(BarState.Off)
      .clip(false)
      .cachedCount(40)
      .focusable(true)
      .focusOnTouch(true)
      .id('faqList')
      .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFFFFF')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }
}
