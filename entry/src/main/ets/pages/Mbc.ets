import { router } from '@kit.ArkUI';


const PARAS: string[] = [
  'mbc：记忆B细胞（memory B cell）',
  '淋巴细胞在机体的免疫反应中起着非常重要的作用，包括B淋巴细胞（简称B细胞）和T淋巴细胞（简称T细胞）。',
  'B细胞激活后可以产生抗体。由于抗体存在于体液中，所以这种主要靠抗体“作战”的方式称为体液免疫。',
  'B细胞受到两个信号的刺激后开始分裂、分化，大部分分化为浆细胞，小部分分化为记忆B细胞。细胞因子能促进B细胞的分裂、分化过程。',
  '记忆细胞可以在抗原消失后存活几年甚至几十年，当再次接触这种抗原时，能迅速增殖分化，分化后快速产生大量抗体。',
  '（记忆细胞需要分化才可以分泌抗体哦！）'
];

@Entry
@Component
struct Mbc {
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    setTimeout(() => {
      try {
        this.getUIContext().getFocusController().requestFocus('mbcList');
      } catch (err) {
      }
    }, 400);
  }

  build() {
    Column() {
      Column() {
        Row() {
          Text('记忆B细胞')
            .fontSize(15)
            .fontColor('#000000')
            .layoutWeight(1)
          Button('返回')
            .fontSize(13)
            .height(34)
            .focusable(false)
            .padding({ left: 16, right: 16 })
            .borderRadius(8)
            .backgroundColor('#F2F2F2')
            .fontColor('#000000')
            .onClick(() => {
              router.back();
            })
        }
        .width('100%')
        .margin({ bottom: 6 })

        List({ scroller: this.scroller }) {
          ForEach(PARAS, (p: string) => {
            ListItem() {
              Text(p)
                .fontSize(11)
                .fontColor('#000000')
                .lineHeight(16)
                .width('100%')
                .textAlign(TextAlign.Start)
                .margin({ bottom: 7 })
            }
          })
        }
        .layoutWeight(1)
        .width('100%')
        .id('mbcList')
        .scrollBar(BarState.Off)
        .focusable(true)
        .focusOnTouch(true)
        .defaultFocus(true)
        .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
        .onDigitalCrown((e: CrownEvent) => {
          try {
            this.scroller.scrollBy(0, -e.degree * 3);
          } catch (err) {
          }
        })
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