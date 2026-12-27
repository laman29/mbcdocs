import { router } from '@kit.ArkUI';
import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { decodeUtf8, hexDump, isImage, isText, readHead } from '../common/FsUtil';
import { CrownScroller } from '../common/CrownScroller';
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
  @State imageScale: number = 1;
  private checkpoint: string = '';
  private savedText: string = '';
  private savingGuard: boolean = false;
  private fullPath: string = '';
  private maxBytes: number = 1024;
  private contentScroller: Scroller = new Scroller();
  private crownScroller: CrownScroller = new CrownScroller(this.contentScroller);
  private areaController: TextAreaController = new TextAreaController();
  private editCrownAccum: number = 0;
  private zoomAccum: number = 0;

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
      setTimeout(() => {
        try {
          if (!this.editing) {
            this.getUIContext().getFocusController().requestFocus('viewerScroll');
          }
        } catch (err) {
        }
      }, 900);
    } catch (e) {
      popError(getContext(this), e);
    }
  }

  onPageShow(): void {
    this.refocusViewer();
  }

  onPageHide(): void {
    this.crownScroller.stopFling();
  }

  aboutToDisappear(): void {
    this.crownScroller.stopFling();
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
      if (data !== undefined && data !== null && data.byteLength > 0) {
        fs.writeSync(file.fd, data.buffer);
      }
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
    this.editCrownAccum = 0;
    setTimeout(() => {
      try {
        this.getUIContext().getFocusController().requestFocus('viewerEditor');
      } catch (err) {
      }
    }, 250);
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
        if (this.editing) {
          this.getUIContext().getFocusController().requestFocus('viewerEditor');
        } else {
          this.getUIContext().getFocusController().requestFocus('viewerScroll');
        }
      } catch (err) {
      }
    }, 260);
  }

  private handleScrollCrown(event: CrownEvent): void {
    event.stopPropagation();
    this.crownScroller.handle(event);
  }

  private handleZoomCrown(event: CrownEvent): void {
    event.stopPropagation();
    if (event.action === CrownAction.END) {
      this.zoomAccum = 0;
      return;
    }
    if (event.action === CrownAction.BEGIN) {
      this.zoomAccum = 0;
    }
    this.zoomAccum += event.degree;
    const step = 10;
    while (this.zoomAccum >= step) {
      this.zoomAccum -= step;
      this.applyZoom(1.15);
    }
    while (this.zoomAccum <= -step) {
      this.zoomAccum += step;
      this.applyZoom(1 / 1.15);
    }
  }

  private applyZoom(factor: number): void {
    let s = this.imageScale * factor;
    if (s < 1) {
      s = 1;
    }
    if (s > 5) {
      s = 5;
    }
    this.imageScale = s;
  }

  private handleEditCrown(event: CrownEvent): void {
    event.stopPropagation();
    if (event.action === CrownAction.END) {
      this.editCrownAccum = 0;
      return;
    }
    if (event.action === CrownAction.BEGIN) {
      this.editCrownAccum = 0;
    }
    this.editCrownAccum += event.degree;
    const step = 4;
    while (this.editCrownAccum >= step) {
      this.editCrownAccum -= step;
      this.moveEditCaretByLines(-1);
    }
    while (this.editCrownAccum <= -step) {
      this.editCrownAccum += step;
      this.moveEditCaretByLines(1);
    }
  }

  private moveEditCaretByLines(delta: number): void {
    try {
      const text = this.editText;
      let caret = this.areaController.getCaretOffset().index;
      if (caret < 0) {
        caret = 0;
      }
      if (caret > text.length) {
        caret = text.length;
      }
      let lineStart = text.lastIndexOf('\n', caret - 1) + 1;
      let lineEnd = text.indexOf('\n', caret);
      if (lineEnd < 0) {
        lineEnd = text.length;
      }
      const col = caret - lineStart;
      let targetStart = lineStart;
      let targetEnd = lineEnd;
      if (delta > 0) {
        for (let i = 0; i < delta; i++) {
          if (targetEnd >= text.length) {
            break;
          }
          targetStart = targetEnd + 1;
          const e = text.indexOf('\n', targetStart);
          targetEnd = e < 0 ? text.length : e;
        }
      } else {
        const up = -delta;
        for (let i = 0; i < up; i++) {
          if (targetStart <= 0) {
            break;
          }
          targetEnd = targetStart - 1;
          const s = text.lastIndexOf('\n', targetEnd - 1);
          targetStart = s < 0 ? 0 : s + 1;
        }
      }
      let target = targetStart + col;
      if (target > targetEnd) {
        target = targetEnd;
      }
      this.areaController.caretPosition(target);
    } catch (e) {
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
              .focusable(false)
              .onClick(() => this.startEdit())
          }
          Button(tr(this.lang, 'back'))
            .fontSize(13)
            .height(34)
            .padding({ left: 14, right: 14 })
            .borderRadius(8)
            .backgroundColor('#F2F2F2')
            .fontColor('#000000')
            .focusable(false)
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
          TextArea({ text: this.editText, controller: this.areaController })
            .fontSize(11)
            .fontColor('#000000')
            .placeholderColor('#999999')
            .backgroundColor('#F7F7F7')
            .layoutWeight(1)
            .width('100%')
            .borderRadius(8)
            .focusable(true)
            .id('viewerEditor')
            .onDigitalCrown((event: CrownEvent) => {
              this.handleEditCrown(event);
            })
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
              .focusable(false)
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
              .focusable(false)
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
                .scale({ x: this.imageScale, y: this.imageScale })
            }
            .layoutWeight(1)
            .width('100%')
            .scrollBar(BarState.Off)
            .clip(true)
            .focusable(true)
            .focusOnTouch(true)
            .defaultFocus(true)
            .id('viewerScroll')
            .onDigitalCrown((event: CrownEvent) => {
              this.handleZoomCrown(event);
            })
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
              .padding({ bottom: 60 })
            }
            .layoutWeight(1)
            .width('100%')
            .align(Alignment.TopStart)
            .scrollBar(BarState.Off)
            .clip(true)
            .focusable(true)
            .focusOnTouch(true)
            .defaultFocus(true)
            .id('viewerScroll')
            .onDigitalCrown((event: CrownEvent) => {
              this.handleScrollCrown(event);
            })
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
      .width('60%')
      .height('100%')
      .padding({ top: 50, bottom: 40 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFFFFF')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .onDigitalCrown((event: CrownEvent) => {
      if (this.editing) {
        this.handleEditCrown(event);
      } else if (this.kind === 'image') {
        this.handleZoomCrown(event);
      } else {
        this.handleScrollCrown(event);
      }
    })
  }
}
