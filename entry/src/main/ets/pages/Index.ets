import { router } from '@kit.ArkUI';
import { ArcList, ArcListItem } from '@kit.ArkUI';
import { fileIo as fs } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { FileEntry, humanSize, joinPath, listDirs, listFiles, relPath, seedDemo } from '../common/FsUtil';
import { TransferService } from '../common/TransferService';
import { AppLog } from '../common/AppLog';
import { popError, popInfo } from '../common/Errors';

@Entry
@Component
struct Index {
  private svc: TransferService = TransferService.instance();
  @State root: string = '';
  @State segs: string[] = [];
  @State files: FileEntry[] = [];
  @State dirs: string[] = [];
  @State idx: number = 1;
  @State tRunning: boolean = false;
  @State tStatus: string = '未启动';
  @State tAddr: string = '';
  @State wlanOk: boolean = true;
  @State renameVisible: boolean = false;
  @State renameName: string = '';
  @State renameOld: string = '';
  @State menuVisible: boolean = false;
  @State menuName: string = '';
  @State confirmVisible: boolean = false;
  @State confirmTitle: string = '';
  @State confirmMsg: string = '';
  @State confirmDanger: boolean = false;
  private confirmAction: () => void = () => {
  };
  private lastDone: number = -1;
  private pollTimer: number = -1;
  private minusScroller: Scroller = new Scroller();
  private fileScroller: Scroller = new Scroller();
  private plusScroller: Scroller = new Scroller();
  aboutToAppear(): void {
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      this.root = ctx.filesDir;
      this.svc.setRoot(this.root);
      this.svc.refreshIp();
      seedDemo(this.root);
      this.refresh();
      this.poll();
      this.pollTimer = setInterval(() => {
        this.poll();
      }, 500);
      setTimeout(() => {
        this.focusPage(1);
      }, 400);
      AppLog.instance().add('APP', `started, files dir ${this.root}`);
    } catch (e) {
      popError(getContext(this), e);
    }
  }

  onPageShow(): void {
    if (this.pollTimer < 0) {
      this.pollTimer = setInterval(() => {
        this.poll();
      }, 500);
    }
  }

  onPageHide(): void {
    if (this.pollTimer >= 0) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
  }

  private curDir(): string {
    return joinPath(this.root, this.segs);
  }

  private focusPage(i: number): void {
    try {
      if (i === 0) {
        this.getUIContext().getFocusController().requestFocus('minusList');
      } else if (i === 2) {
        this.getUIContext().getFocusController().requestFocus('plusScroll');
      } else if (i === 3) {
        this.getUIContext().getFocusController().requestFocus('aboutList');
      } else {
        this.getUIContext().getFocusController().requestFocus('fileList');
      }
    } catch (err) {
    }
  }

  private refresh(): void {
    try {
      const dir = this.curDir();
      this.files = listFiles(dir);
      this.dirs = listDirs(dir);
    } catch (e) {
      popError(getContext(this), e);
    }
  }

  private poll(): void {
    try {
      this.wlanOk = this.svc.wlanIp() !== '' || this.svc.running;
      this.tRunning = this.svc.running;
      this.tStatus = this.svc.status;
      this.tAddr = this.svc.running
        ? `${this.svc.ip}:${this.svc.port}`
        : (this.svc.ip === '' ? '--' : `${this.svc.ip}:--`);
      if (this.svc.doneCount !== this.lastDone) {
        this.lastDone = this.svc.doneCount;
        this.refresh();
      }
    } catch (e) {
    }
  }

  private compactPath(): string {
    if (this.segs.length <= 2) {
      return relPath(this.segs);
    }
    return '.../' + this.segs.slice(this.segs.length - 2).join('/') + '/';
  }

  private enterDir(name: string): void {
    this.segs = this.segs.concat([name]);
    this.refresh();
    this.idx = 0;
  }

  private goUp(): void {
    if (this.segs.length === 0) {
      return;
    }
    this.segs = this.segs.slice(0, this.segs.length - 1);
    this.refresh();
  }

  private openFile(f: FileEntry): void {
    try {
      router.pushUrl({
        url: 'pages/Viewer',
        params: { path: this.curDir() + '/' + f.name, name: f.name, size: f.size }
      });
    } catch (e) {
      popError(getContext(this), e);
    }
  }

  private showConfirm(title: string, msg: string, danger: boolean, action: () => void): void {
    this.confirmTitle = title;
    this.confirmMsg = msg;
    this.confirmDanger = danger;
    this.confirmAction = action;
    this.confirmVisible = true;
  }

  private beginRename(name: string): void {
    this.renameOld = name;
    this.renameName = name;
    this.renameVisible = true;
  }

  private doDelete(name: string): void {
    try {
      fs.unlinkSync(this.curDir() + '/' + name);
      AppLog.instance().add('FS', `deleted ${name}`);
      this.refresh();
    } catch (e) {
      popError(getContext(this), e);
    }
  }

  private doRename(newName: string): void {
    const target = this.curDir() + '/' + newName;
    if (newName === this.renameOld) {
      return;
    }
    if (newName.length === 0 || newName.indexOf('/') >= 0) {
      popInfo('重命名', '文件名不能为空，且不能包含 /');
      return;
    }
    let exists = false;
    try {
      exists = fs.accessSync(target);
    } catch (e) {
      exists = false;
    }
    if (!exists) {
      try {
        fs.renameSync(this.curDir() + '/' + this.renameOld, target);
        AppLog.instance().add('FS', `renamed ${this.renameOld} -> ${newName}`);
        this.refresh();
      } catch (e) {
        popError(getContext(this), e);
      }
      return;
    }
    this.showConfirm('文件已存在', `${newName} 已存在，是否覆盖？`, true, () => {
      try {
        fs.unlinkSync(target);
        fs.renameSync(this.curDir() + '/' + this.renameOld, target);
        this.refresh();
      } catch (e) {
        popError(getContext(this), e);
      }
    });
  }

  private startTransfer(): void {
    try {
      if (this.svc.wlanIp() === '') {
        return;
      }
      this.svc.start().then((ok: boolean) => {
        if (!ok) {
          popInfo('启动传输', '端口 55555-55559 都被占用，传输未启动。');
          this.svc.stop();
        }
      }).catch((e: Object) => {
        popError(getContext(this), e);
      });
    } catch (e) {
      popError(getContext(this), e);
    }
  }

  @Builder
  PageMinus() {
    Column() {
      Column() {
        ArcList({ scroller: this.minusScroller, initialIndex: 1 }) {
          ArcListItem() {
            Column() {
              Text(this.compactPath())
                .fontSize(13)
                .fontColor('#000000')
                .width('100%')
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .textAlign(TextAlign.Center)
              Text(`${this.dirs.length} 个子文件夹 · ${this.files.length} 个子文件`)
                .fontSize(10)
                .fontColor('#777777')
                .width('100%')
                .textAlign(TextAlign.Center)
                .margin({ top: 1 })
            }
            .alignItems(HorizontalAlign.Center)
            .width('72%')
            .height(52)
            .justifyContent(FlexAlign.Center)
            .padding({ left: 10, right: 10 })
          }
          .height(52)
          .autoScale(false)
          if (this.segs.length > 0) {
            ArcListItem() {
              Column() {
                Text('..')
                  .fontSize(14)
                  .fontColor('#000000')
                  .width('100%')
                Text('上一级')
                  .fontSize(10)
                  .fontColor('#777777')
                  .width('100%')
              }
              .alignItems(HorizontalAlign.Start)
              .width('72%')
              .height(52)
              .justifyContent(FlexAlign.Center)
              .padding({ left: 10, right: 10 })
              .borderRadius(10)
              .border({ width: 1, color: '#DDDDDD' })
              .margin({ bottom: 4 })
              .onClick(() => this.goUp())
            }
            .autoScale(true)
          }
          ForEach(this.dirs, (d: string) => {
            ArcListItem() {
              Column() {
                Text(d)
                  .fontSize(14)
                  .fontColor('#000000')
                  .width('100%')
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text('文件夹')
                  .fontSize(10)
                  .fontColor('#777777')
                  .width('100%')
                  .margin({ top: 1 })
              }
              .alignItems(HorizontalAlign.Start)
              .width('72%')
              .height(52)
              .justifyContent(FlexAlign.Center)
              .padding({ left: 10, right: 10 })
              .borderRadius(10)
              .border({ width: 1, color: '#DDDDDD' })
              .margin({ bottom: 4 })
              .onClick(() => this.enterDir(d))
            }
            .autoScale(true)
          })
          if (this.dirs.length === 0 && this.segs.length === 0) {
            ArcListItem() {
              Text('暂无子文件夹')
                .fontSize(12)
                .fontColor('#999999')
                .width('72%')
                .height(38)
                .textAlign(TextAlign.Center)
            }
            .autoScale(true)
          }
        }
        .layoutWeight(1)
        .width('100%')
        .scrollBar(BarState.Off)
        .clip(false)
        .focusable(true)
        .focusOnTouch(true)
        .id('minusList')
        .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
      }
      .width('100%')
      .height('100%')
      .padding({ top: 33 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }
  @Builder
  PageZero() {
    Column() {
      Column() {
        ArcList({ scroller: this.fileScroller, initialIndex: 2 }) {
          ArcListItem() {
            Text(relPath(this.segs))
              .fontSize(13)
              .fontColor('#000000')
              .width('100%')
              .textAlign(TextAlign.Center)
          }
          .height(44)
          .autoScale(false)
          ForEach(this.files, (f: FileEntry) => {
            ArcListItem() {
              Column() {
                Text(f.name)
                  .fontSize(14)
                  .fontColor('#000000')
                  .width('100%')
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(humanSize(f.size))
                  .fontSize(10)
                  .fontColor('#777777')
                  .width('100%')
              }
              .alignItems(HorizontalAlign.Start)
              .width('72%')
              .height(52)
              .justifyContent(FlexAlign.Center)
              .padding({ left: 10, right: 10 })
              .borderRadius(10)
              .border({ width: 1, color: '#DDDDDD' })
              .margin({ bottom: 4 })
              .onClick(() => this.openFile(f))
              .gesture(LongPressGesture().onAction(() => {
                this.menuName = f.name;
                this.menuVisible = true;
              }))
            }
            .autoScale(true)
          })
          if (this.files.length === 0) {
            ArcListItem() {
              Text('当前文件夹没有文件')
                .fontSize(12)
                .fontColor('#999999')
                .width('72%')
                .height(38)
                .textAlign(TextAlign.Center)
            }
            .autoScale(true)
          }
        }
        .layoutWeight(1)
        .width('100%')
        .scrollBar(BarState.Off)
        .clip(false)
        .focusable(true)
        .focusOnTouch(true)
        .id('fileList')
        .digitalCrownSensitivity(CrownSensitivity.MEDIUM)

      }
      .width('100%')
      .height('100%')
      .padding({ top: 33 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  PagePlus() {
    Column() {
      Scroll(this.plusScroller) {
        Column({ space: 6 }) {
          Button(this.wlanOk ? '启动传输' : '请先连接wifi')
            .fontSize(13)
            .height(34)
            .width('100%')
            .borderRadius(10)
            .backgroundColor(this.tRunning ? '#CCCCCC' : (this.wlanOk ? '#1E9E4A' : '#FFD400'))
            .fontColor(this.wlanOk && !this.tRunning ? '#FFFFFF' : '#000000')
            .enabled(!this.tRunning && this.wlanOk)
            .onClick(() => this.startTransfer())
          Text(this.tStatus)
            .fontSize(12)
            .fontColor('#000000')
            .width('100%')
            .textAlign(TextAlign.Center)
          Text(this.tAddr)
            .fontSize(11)
            .fontColor('#555555')
            .width('100%')
            .textAlign(TextAlign.Center)
          Button('停止传输')
            .fontSize(13)
            .height(34)
            .width('100%')
            .borderRadius(10)
            .backgroundColor(this.tRunning ? '#D32F2F' : '#CCCCCC')
            .fontColor('#FFFFFF')
            .enabled(this.tRunning)
            .onClick(() => {
              this.showConfirm('停止传输', '确认停止吗？', true, () => {
                this.svc.stop().then(() => {
                }).catch((e: Object) => {
                  popError(getContext(this), e);
                });
              });
            })
          Button('关于')
            .fontSize(13)
            .height(34)
            .width('100%')
            .borderRadius(10)
            .backgroundColor('#F2F2F2')
            .fontColor('#000000')
            .onClick(() => {
              router.pushUrl({ url: 'pages/About' }).catch((e: Object) => popError(getContext(this), e));
            })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
      }
      .width('70%')
      .height('100%')
      .padding({ top: 33, bottom: 33 })
      .scrollBar(BarState.Off)
      .id('plusScroll')
      .focusable(true)
      .focusOnTouch(true)
      .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }
  @Builder
  MenuCard() {
    Column() {
      Text(this.menuName)
        .fontSize(12)
        .fontColor('#000000')
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
        .textAlign(TextAlign.Center)
      Button('重命名')
        .fontSize(14)
        .height(36)
        .width('100%')
        .borderRadius(10)
        .backgroundColor('#F2F2F2')
        .fontColor('#000000')
        .margin({ top: 10 })
        .onClick(() => {
          this.menuVisible = false;
          this.beginRename(this.menuName);
        })
      Button('删除')
        .fontSize(14)
        .height(36)
        .width('100%')
        .borderRadius(10)
        .backgroundColor('#F2F2F2')
        .fontColor('#D32F2F')
        .margin({ top: 8 })
        .onClick(() => {
          this.menuVisible = false;
          const n = this.menuName;
          this.showConfirm('删除文件', `确定删除 ${n} 吗？删除后不可恢复。`, true, () => {
            this.doDelete(n);
          });
        })
      Button('取消')
        .fontSize(14)
        .height(36)
        .width('100%')
        .borderRadius(10)
        .backgroundColor('#000000')
        .fontColor('#FFFFFF')
        .margin({ top: 8 })
        .onClick(() => {
          this.menuVisible = false;
        })
    }
    .width('66%')
    .padding(12)
    .borderRadius(14)
    .backgroundColor('#FFFFFF')
    .border({ width: 1, color: '#000000' })
  }

  @Builder
  RenameCard() {
    Column() {
      Text('重命名')
        .fontSize(14)
        .fontColor('#000000')
      TextInput({ text: this.renameName })
        .fontSize(14)
        .height(40)
        .margin({ top: 8 })
        .backgroundColor('#F2F2F2')
        .borderRadius(8)
        .onChange((v: string) => {
          this.renameName = v;
        })
      Row({ space: 10 }) {
        Button('取消')
          .fontSize(14)
          .height(40)
          .layoutWeight(1)
          .borderRadius(10)
          .backgroundColor('#F2F2F2')
          .fontColor('#000000')
          .onClick(() => {
            this.renameVisible = false;
          })
        Button('确定')
          .fontSize(14)
          .height(40)
          .layoutWeight(1)
          .borderRadius(10)
          .backgroundColor('#000000')
          .fontColor('#FFFFFF')
          .onClick(() => {
            this.renameVisible = false;
            this.doRename(this.renameName.trim());
          })
      }
      .width('100%')
      .margin({ top: 10 })
    }
    .width('72%')
    .padding(14)
    .borderRadius(14)
    .backgroundColor('#FFFFFF')
    .border({ width: 1, color: '#000000' })
  }

  @Builder
  ConfirmCard() {
    Column() {
      Text(this.confirmTitle)
        .fontSize(14)
        .fontColor('#000000')
      Text(this.confirmMsg)
        .fontSize(12)
        .fontColor('#333333')
        .width('100%')
        .textAlign(TextAlign.Center)
        .margin({ top: 8 })
      Row({ space: 10 }) {
        Button('取消')
          .fontSize(14)
          .height(40)
          .layoutWeight(1)
          .borderRadius(10)
          .backgroundColor('#F2F2F2')
          .fontColor('#000000')
          .onClick(() => {
            this.confirmVisible = false;
          })
        Button('确定')
          .fontSize(14)
          .height(40)
          .layoutWeight(1)
          .borderRadius(10)
          .backgroundColor(this.confirmDanger ? '#D32F2F' : '#000000')
          .fontColor('#FFFFFF')
          .onClick(() => {
            this.confirmVisible = false;
            this.confirmAction();
          })
      }
      .width('100%')
      .margin({ top: 10 })
    }
    .width('72%')
    .padding(14)
    .borderRadius(14)
    .backgroundColor('#FFFFFF')
    .border({ width: 1, color: '#000000' })
  }

  build() {
    Stack() {
      Swiper() {
        this.PageMinus()
        this.PageZero()
        this.PagePlus()
      }
      .index(this.idx)
      .indicator(false)
      .loop(false)
      .duration(200)
      .onChange((i: number) => {
        this.idx = i;
        this.focusPage(i);
      })
      .width('100%')
      .height('100%')

      if (this.menuVisible) {
        Column() {
          this.MenuCard()
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#66000000')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      }

      if (this.renameVisible) {
        Column() {
          this.RenameCard()
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#66000000')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      }

      if (this.confirmVisible) {
        Column() {
          this.ConfirmCard()
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#66000000')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFFFFF')
  }
}
