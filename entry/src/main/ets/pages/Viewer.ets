import { router } from '@kit.ArkUI';
import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { decodeUtf8, hexDump, isImage, isText, readHead } from '../common/FsUtil';
import { AppLog } from '../common/AppLog';
import { popError, popInfo } from '../common/Errors';

interface ViewerParams {
  path: string;
  name: string;
  size: number;
}

const EDIT_MAX: number = 1024 * 1024;

@Entry
@Component
struct Viewer {
  @State name: string = '';
  @State fileSize: number = 0;
  @State kind: string = 'hex';
  @State text: string = '';
  @State imageSrc: string = '';
  @State truncated: boolean = false;
  @State editing: boolean = false;
  @State editText: string = '';
  private fullPath: string = '';
  private maxBytes: number = 1024;
  private contentScroller: Scroller = new Scroller();

  aboutToAppear(): void {
    try {
      const p = router.getParams() as ViewerParams;
      if (p === undefined || p === null) {
        this.text = '没有参数';
        return;
      }
      this.fullPath = p.path;
      this.name = p.name;
      this.fileSize = p.size;
      this.load();
      setTimeout(() => {
        try {
          this.getUIContext().getFocusController().requestFocus('viewerScroll');
        } catch (err) {
        }
      }, 500);
    } catch (e) {
      popError(getContext(this), e);
    }
  }

  private load(): void {
    try {
      if (isImage(this.name)) {
        this.kind = 'image';
        this.imageSrc = 'file://' + this.fullPath;
        return;
      }
      if (isText(this.name) && this.fileSize <= EDIT_MAX) {
        const full = fs.readTextSync(this.fullPath);
        this.kind = 'text';
        this.text = full;
        this.truncated = false;
        return;
      }
      const buf = readHead(this.fullPath, this.maxBytes);
      this.truncated = this.fileSize > this.maxBytes;
      if (isText(this.name)) {
        const s = decodeUtf8(buf);
        if (s !== null) {
          this.kind = 'text';
          this.text = s;
          return;
        }
      }
      this.kind = 'hex';
      this.text = hexDump(buf);
    } catch (e) {
      popError(getContext(this), e);
      this.kind = 'text';
      this.text = '读取失败';
    }
  }

  private canEdit(): boolean {
    return this.kind === 'text' && isText(this.name) && this.fileSize <= EDIT_MAX;
  }

  private save(): void {
    try {
      const data = new util.TextEncoder().encodeInto(this.editText);
      const file = fs.openSync(this.fullPath,
        fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
      try {
        fs.writeSync(file.fd, data.buffer);
      } finally {
        fs.closeSync(file);
      }
      const st = fs.statSync(this.fullPath);
      this.fileSize = st.size;
      this.truncated = false;
      AppLog.instance().add('EDIT', `saved ${this.name}, ${this.fileSize} bytes`);
      this.editing = false;
      popInfo('已保存', `${this.name} 已保存（${this.fileSize} 字节）`);
    } catch (e) {
      popError(getContext(this), e);
    }
  }

  build() {
    Column() {
      Column() {
        Row() {
          Text(this.name)
            .fontSize(11)
            .fontColor('#555555')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          if (this.canEdit() && !this.editing) {
            Button('编辑')
              .fontSize(13)
              .height(34)
              .padding({ left: 12, right: 12 })
              .borderRadius(8)
              .backgroundColor('#000000')
              .fontColor('#FFFFFF')
              .margin({ left: 6, right: 6 })
              .onClick(() => {
                this.editText = this.text;
                this.editing = true;
              })
          }
          Button('返回')
            .fontSize(13)
            .height(34)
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

        if (this.editing) {
          TextArea({ text: this.editText })
            .fontSize(11)
            .fontColor('#000000')
            .placeholderColor('#999999')
            .backgroundColor('#F7F7F7')
            .layoutWeight(1)
            .width('100%')
            .borderRadius(8)
            .onChange((v: string) => {
              this.editText = v;
            })
          Row({ space: 10 }) {
            Button('取消')
              .fontSize(13)
              .height(34)
              .layoutWeight(1)
              .borderRadius(8)
              .backgroundColor('#F2F2F2')
              .fontColor('#000000')
              .onClick(() => {
                this.editing = false;
              })
            Button('保存')
              .fontSize(13)
              .height(34)
              .layoutWeight(1)
              .borderRadius(8)
              .backgroundColor('#000000')
              .fontColor('#FFFFFF')
              .onClick(() => {
                this.save();
              })
          }
          .width('100%')
          .margin({ top: 6 })
        } else {
          if (this.kind === 'image') {
            Scroll(this.contentScroller) {
              Image(this.imageSrc)
                .width('100%')
                .objectFit(ImageFit.Contain)
            }
            .layoutWeight(1)
            .width('100%')
            .scrollBar(BarState.Off)
            .focusable(true)
        .focusOnTouch(true)
        .defaultFocus(true)
        .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
          } else {
            Scroll(this.contentScroller) {
              Column() {
                Text(this.text)
                  .fontSize(10)
                  .fontColor(this.kind === 'text' ? '#000000' : '#1565C0')
                  .width('100%')
                  .textAlign(TextAlign.Start)
                  .lineHeight(14)
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
            .layoutWeight(1)
            .width('100%')
            .align(Alignment.TopStart)
            .scrollBar(BarState.Off)
            .focusable(true)
        .focusOnTouch(true)
        .defaultFocus(true)
        .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
          }

          if (this.truncated && this.kind !== 'image') {
            Text(`仅显示前 ${this.maxBytes} 字节`)
              .fontSize(9)
              .fontColor('#999999')
              .width('100%')
              .textAlign(TextAlign.Center)
              .margin({ top: 2 })
          }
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
