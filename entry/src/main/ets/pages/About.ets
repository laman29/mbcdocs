import { router } from '@kit.ArkUI';
import { popError } from '../common/Errors';


interface AboutItem {
  label: string;
  value: string;
}

@Entry
@Component
struct About {
  private scroller: Scroller = new Scroller();

  private items: AboutItem[] = [
    { label: '版本', value: 'v0-261212' },
    { label: 'qq交流群', value: '287438303' },
    { label: '开放源代码许可', value: 'MIT Lisence' },
    { label: '源代码仓库', value: 'https://github.com/laman29/mbcdocs' },
    { label: '项目成立时间', value: '2026.12.12' }
  ];

  aboutToAppear(): void {
    setTimeout(() => {
      try {
        this.getUIContext().getFocusController().requestFocus('aboutList');
      } catch (err) {
      }
    }, 400);
  }

  build() {
    Column() {
      Column() {
        Row() {
          Text('关于')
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
          ListItem() {
            Row() {
              Text('常见问题')
                .fontSize(13)
                .fontColor('#FFFFFF')
            }
            .width('100%')
            .height(38)
            .borderRadius(10)
            .backgroundColor('#000000')
            .focusable(false)
            .justifyContent(FlexAlign.Center)
            .margin({ bottom: 6 })
            .onClick(() => {
              router.pushUrl({ url: 'pages/Faq' }).catch((e: Object) => popError(getContext(this), e));
            })
          }
          ForEach(this.items, (it: AboutItem) => {
            ListItem() {
              Column() {
                Text(it.label)
                  .fontSize(11)
                  .fontColor('#777777')
                  .width('100%')
                  .textAlign(TextAlign.Start)
                Text(it.value)
                  .fontSize(12)
                  .fontColor('#000000')
                  .width('100%')
                  .textAlign(TextAlign.Start)
                  .margin({ top: 1 })
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')
              .padding({ top: 5, bottom: 5, left: 8, right: 8 })
              .borderRadius(10)
              .border({ width: 1, color: '#DDDDDD' })
              .margin({ bottom: 4 })
            }
          })
          ListItem() {
            Row() {
              Text('日志')
                .fontSize(13)
                .fontColor('#000000')
            }
            .width('100%')
            .height(38)
            .borderRadius(10)
            .backgroundColor('#FFFFFF')
            .border({ width: 1, color: '#000000' })
            .focusable(false)
            .justifyContent(FlexAlign.Center)
            .margin({ bottom: 6, top: 2 })
            .onClick(() => {
              router.pushUrl({ url: 'pages/Log' }).catch((e: Object) => popError(getContext(this), e));
            })
          }
          ListItem() {
            Row() {
              Text('更新历史')
                .fontSize(13)
                .fontColor('#000000')
            }
            .width('100%')
            .height(38)
            .borderRadius(10)
            .backgroundColor('#FFFFFF')
            .border({ width: 1, color: '#000000' })
            .focusable(false)
            .justifyContent(FlexAlign.Center)
            .margin({ bottom: 6 })
            .onClick(() => {
              router.pushUrl({ url: 'pages/Changelog' }).catch((e: Object) => popError(getContext(this), e));
            })
          }
          ListItem() {
            Row() {
              Text('记忆B细胞')
                .fontSize(13)
                .fontColor('#FFFFFF')
            }
            .width('100%')
            .height(38)
            .borderRadius(10)
            .backgroundColor('#000000')
            .focusable(false)
            .justifyContent(FlexAlign.Center)
            .onClick(() => {
              router.pushUrl({ url: 'pages/Mbc' }).catch((e: Object) => popError(getContext(this), e));
            })
          }
        }
        .layoutWeight(1)
        .width('100%')
        .id('aboutList')
        .scrollBar(BarState.Off)
        .focusable(true)
        .focusOnTouch(true)
        .defaultFocus(true)
        .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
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