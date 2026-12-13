import { router } from '@kit.ArkUI';

interface QaItem {
  q: string;
  a: string;
}

const QA: QaItem[] = [
  {
    q: '为什么网页访问进不去/卡住了？',
    a: '手表熄屏会自动断网。请启用手表“常亮”功能，传完之后再关闭。'
  },
  {
    q: '传输中断了，怎么办？',
    a: '未完成传输的文件，不会保留在手表上，重新传输即可。'
  },
  {
    q: '其他问题/异常/改进建议',
    a: '请加qq交流群：287438303'
  }
];

@Entry
@Component
struct Faq {
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    setTimeout(() => {
      try {
        this.getUIContext().getFocusController().requestFocus('faqList');
      } catch (err) {
      }
    }, 400);
  }

  build() {
    Column() {
      Column() {
        Row() {
          Text('常见问题')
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
          ForEach(QA, (it: QaItem) => {
            ListItem() {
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
              .margin({ bottom: 8 })
            }
          })
        }
        .layoutWeight(1)
        .width('100%')
        .id('faqList')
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