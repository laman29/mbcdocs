import { ChangeItem, getChanges } from '../common/Content';
import { tr } from '../common/I18n';

@Entry
@Component
struct Changelog {
  private scroller: Scroller = new Scroller();
  @StorageLink('mbcdocsLang') @Watch('onLangChange') lang: string = 'zh';
  @State changes: ChangeItem[] = [];

  aboutToAppear(): void {
    this.changes = getChanges(this.lang);
    setTimeout(() => {
      this.focusList();
    }, 400);
  }

  onLangChange(): void {
    this.changes = getChanges(this.lang);
  }

  onPageShow(): void {
    setTimeout(() => {
      this.focusList();
    }, 300);
  }

  private focusList(): void {
    try {
      this.getUIContext().getFocusController().requestFocus('chgList');
    } catch (err) {
    }
  }

  build() {
    List({ scroller: this.scroller, initialIndex: 0 }) {
      ListItem() {
        Row() {
          Text(tr(this.lang, 'changelog_title'))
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
      ForEach(this.changes, (c: ChangeItem) => {
        ListItem() {
          Row() {
            Column() {
              Text(c.title)
                .fontSize(11)
                .fontColor('#000000')
                .fontWeight(FontWeight.Bold)
                .width('100%')
                .textAlign(TextAlign.Start)
              ForEach(c.details, (d: string) => {
                Text('· ' + d)
                  .fontSize(10)
                  .fontColor('#333333')
                  .width('100%')
                  .textAlign(TextAlign.Start)
                  .lineHeight(14)
                  .margin({ top: 2 })
              })
            }
            .alignItems(HorizontalAlign.Start)
            .width('64%')
            .padding(7)
            .borderRadius(10)
            .border({ width: 1, color: '#DDDDDD' })
            .focusable(false)
            .margin({ bottom: 8 })
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .focusable(false)
        }
        .focusable(false)
      })
    }
    .width('100%')
    .height('100%')
    .id('chgList')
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
