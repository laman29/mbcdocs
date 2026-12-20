import { router } from '@kit.ArkUI';
import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { decodeUtf8, hexDump, isImage, isText, readHead } from '../common/FsUtil';
import { AppLog } from '../common/AppLog';
import { popError, popInfo } from '../common/Errors';
import { tr, tr1 } from '../common/I18n';

interface ViewerParams {
  path: string;
  name: string;
  size: number;
}

const EDIT_MAX: number = 1024 * 1024;

@Entry
@Component
struct Viewer {
  @StorageLink('mbcdocsLang') lang: string = 'zh';
  @State name: string = '';
  @State fileSize: number = 0;
  @State kind: string = 'hex';
  @State text: string = '';
  @State imageSrc: string = '';
  @State truncated: boolean = false;
  @State editing: boolean = false;
  @State editText: string = '';
  @State savedHint: boolean = false;
  @State dirtyFlag: boolean = false;
  private checkpoint: string = '';
  private savedText: string = '';
  private savingGuard: boolean = false;
  private fullPath: string = '';
  private maxBytes: number = 1024;
  private contentScroller: Scroller = new Scroller();

  aboutToAppear(): void {
    try {
      const p = router.getParams() as ViewerParams;
      if (p === undefined || p === null) {
        this.text = tr(this.lang, 'no_params');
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

  onPageShow(): void {
    this.refocusViewer();
  }

  onBackPress(): boolean {
    if (this.editing) {
      if (this.dirtyFlag) {
        return true;
      }
      this.editing = false;
      return true;
    }
    return false;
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
      this.text = tr(this.lang, 'read_failed');
    }
  }

  private canEdit(): boolean {
    return this.kind === 'text' && isText(this.name) && this.fileSize <= EDIT_MAX;
  }



  private writeText(content: string): void {
    const data = new util.TextEncoder().encodeInto(content);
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
  }

  private startEdit(): void {
    this.editText = this.text;
    this.checkpoint = this.text;
    this.savedText = this.text;
    this.editing = true;
    this.savedHint = false;
    this.dirtyFlag = false;
  }

  private save(): void {
    try {
      this.savingGuard = true;
      this.writeText(this.editText);
      this.text = this.editText;
      this.savedText = this.editText;
      this.savedHint = true;
      this.dirtyFlag = false;
      setTimeout(() => {
        this.savingGuard = false;
      }, 400);
      AppLog.instance().add('EDIT', `saved ${this.name}, ${this.fileSize} bytes`);
      setTimeout(() => {
        this.savedHint = false;
      }, 1500);
    } catch (e) {
      popError(getContext(this), e);
    }
  }

  private revert(): void {
    AlertDialog.show({
      title: tr(this.lang, 'revert'),
      message: tr(this.lang, 'revert_confirm'),
      primaryButton: {
        value: tr(this.lang, 'cancel'),
        action: () => {
        }
      },
      secondaryButton: {
        value: tr(this.lang, 'confirm'),
        fontColor: '#D32F2F',
        action: () => {
          try {
            this.writeText(this.checkpoint);
            this.text = this.checkpoint;
            this.editText = this.checkpoint;
            this.savedText = this.checkpoint;
            this.dirtyFlag = false;
            this.editing = false;
            this.refocusViewer();
            AppLog.instance().add('EDIT', `reverted ${this.name}`);
          } catch (e) {
            popError(getContext(this), e);
          }
        }
      }
    });
  }

  private quitEdit(): void {
    if (this.dirtyFlag) {
      return;
    }
    this.editing = false;
    this.refocusViewer();
  }

  private refocusViewer(): void {
    setTimeout(() => {
      try {
        this.getUIContext().getFocusController().requestFocus('viewerScroll');
      } catch (err) {
      }
    }, 260);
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
          if (this.savedHint) {
            Text(tr(this.lang, 'saved'))
              .fontSize(10)
              .fontColor('#1E9E4A')
              .margin({ right: 6 })
          }
          if (this.canEdit() && !this.editing) {
            Button(tr(this.lang, 'edit'))
              .fontSize(13)
              .height(34)
              .padding({ left: 12, right: 12 })
              .borderRadius(8)
              .backgroundColor('#000000')
              .fontColor('#FFFFFF')
              .margin({ left: 6, right: 6 })
              .onClick(() => this.startEdit())
          }
          Button(tr(this.lang, 'back'))
            .fontSize(13)
            .height(34)
            .padding({ left: 14, right: 14 })
            .borderRadius(8)
            .backgroundColor('#F2F2F2')
            .fontColor('#000000')
            .enabled(!this.editing || !this.dirtyFlag)
            .opacity(this.editing && this.dirtyFlag ? 0.4 : 1)
            .onClick(() => {
              if (this.editing) {
                this.quitEdit();
              } else {
                router.back();
              }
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
              if (this.savingGuard) {
                return;
              }
              this.editText = v;
              this.dirtyFlag = (v !== this.savedText);
            })
          Row({ space: 10 }) {
            Button(tr(this.lang, 'revert'))
              .fontSize(13)
              .height(34)
              .layoutWeight(1)
              .borderRadius(8)
              .backgroundColor('#F2F2F2')
              .fontColor('#D32F2F')
              .onClick(() => {
                this.revert();
              })
            Button(tr(this.lang, 'save'))
              .fontSize(13)
              .height(34)
              .layoutWeight(1)
              .borderRadius(8)
              .backgroundColor(this.dirtyFlag ? '#000000' : '#CCCCCC')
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
            .id('viewerScroll')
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
              .padding({ bottom: 33 })
            }
            .layoutWeight(1)
            .width('100%')
            .align(Alignment.TopStart)
            .scrollBar(BarState.Off)
            .focusable(true)
            .focusOnTouch(true)
            .defaultFocus(true)
            .id('viewerScroll')
            .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
          }

          if (this.truncated && this.kind !== 'image') {
            Text(tr1(this.lang, 'truncated_hint', `${this.maxBytes}`))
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
      .padding({ top: 33 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFFFFF')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }
}
