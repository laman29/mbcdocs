import { router } from '@kit.ArkUI';
import { ArcList, ArcListItem } from '@kit.ArkUI';
import { fileIo as fs } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { FileEntry, humanSize, isMediaFile, joinPath, listDirs, listFiles, relPath, seedDemo } from '../common/FsUtil';
import { TransferService } from '../common/TransferService';
import { AppLog } from '../common/AppLog';
import { popError, popInfo } from '../common/Errors';
import { tr, tr1, tr2 } from '../common/I18n';

@Entry
@Component
struct Index {
  private svc: TransferService = TransferService.instance();
  @StorageLink('mbcdocsLang') lang: string = 'zh';
  @State root: string = '';
  @State segs: string[] = [];
  @State files: FileEntry[] = [];
  @State dirs: string[] = [];
  @State idx: number = 1;
  @State tRunning: boolean = false;
  @State tStatus: string = '';
  @State tAddr: string = '';
  @State wlanOk: boolean = true;
  @State renameVisible: boolean = false;
  @State renameName: string = '';
  @State renameOld: string = '';
  private renameIsDir: boolean = false;
  @State menuVisible: boolean = false;
  @State menuName: string = '';
  @State menuIsDir: boolean = false;
  @State moveActive: boolean = false;
  @State moveName: string = '';
  @State moveIsDir: boolean = false;
  private moveFrom: string = '';
  @State confirmVisible: boolean = false;
  @State confirmTitle: string = '';
  @State confirmMsg: string = '';
  @State confirmDanger: boolean = false;
  @State confirmSwap: boolean = false;
  @State createVisible: boolean = false;
  @State createKind: string = 'file';
  @State createName: string = '';
  private confirmAction: () => void = () => {
  };
  private lastDone: number = -1;
  private pollTimer: number = -1;
  private started: boolean = false;
  private touchStartIdx: number = -1;
  private touchStartX: number = 0;
  private touchStartY: number = 0;
  private touchLastX: number = 0;
  private touchLastY: number = 0;
  private minusScroller: Scroller = new Scroller();
  private fileScroller: Scroller = new Scroller();
  private plusScroller: Scroller = new Scroller();
  private dirCenter: number = 2;
  private fileCenter: number = 2;
  private dirCenterStack: number[] = [];
  private fileCenterStack: number[] = [];

  aboutToAppear(): void {
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      this.root = ctx.filesDir;
      this.svc.setRoot(this.root);
      this.svc.refreshIp();
      this.tStatus = tr(this.lang, 'status_idle');
      this.startApp();
    } catch (e) {
      popError(getContext(this), e);
    }
  }

  aboutToDisappear(): void {
    this.stopPoll();
  }

  onPageShow(): void {
    if (this.started) {
      this.refresh();
    }
    if (this.started && this.pollTimer < 0) {
      this.pollTimer = setInterval(() => {
        this.poll();
      }, 500);
    }
    setTimeout(() => {
      this.focusPage(this.idx);
    }, 300);
  }

  onPageHide(): void {
    this.stopPoll();
  }

  onBackPress(): boolean {
    if (this.menuVisible) {
      this.menuVisible = false;
      return true;
    }
    if (this.renameVisible) {
      this.renameVisible = false;
      return true;
    }
    if (this.confirmVisible) {
      this.confirmVisible = false;
      return true;
    }
    if (this.createVisible) {
      this.createVisible = false;
      return true;
    }
    if (this.idx > 0) {
      this.idx = this.idx - 1;
      setTimeout(() => {
        this.focusPage(this.idx);
      }, 260);
      return true;
    }
    return false;
  }

  private stopPoll(): void {
    if (this.pollTimer >= 0) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
  }

  private startApp(): void {
    if (this.started) {
      return;
    }
    this.started = true;
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      seedDemo(this.root, ctx.resourceManager);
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

  private exitApp(): void {
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      ctx.terminateSelf().catch((e: Object) => {
      });
    } catch (e) {
    }
  }

  private refocusPage(): void {
    setTimeout(() => {
      this.focusPage(this.idx);
    }, 260);
  }

  private modalOpen(): boolean {
    return this.menuVisible || this.renameVisible || this.confirmVisible || this.createVisible;
  }

  private onRootTouch(event: TouchEvent): void {
    try {
      if (event.type === TouchType.Down) {
        if (this.modalOpen()) {
          this.touchStartIdx = -1;
          return;
        }
        if (event.touches.length > 0) {
          const t = event.touches[0];
          this.touchStartIdx = this.idx;
          this.touchStartX = t.windowX;
          this.touchStartY = t.windowY;
          this.touchLastX = t.windowX;
          this.touchLastY = t.windowY;
        }
        return;
      }
      if (event.type === TouchType.Move) {
        if (event.touches.length > 0) {
          this.touchLastX = event.touches[0].windowX;
          this.touchLastY = event.touches[0].windowY;
        }
        return;
      }
      if (event.type === TouchType.Up) {
        if (event.changedTouches.length > 0) {
          this.touchLastX = event.changedTouches[0].windowX;
          this.touchLastY = event.changedTouches[0].windowY;
        }
        if (!this.modalOpen() && this.touchStartIdx === 0) {
          const dx = this.touchLastX - this.touchStartX;
          const dy = this.touchLastY - this.touchStartY;
          if (dx > 60 && Math.abs(dx) > Math.abs(dy)) {
            this.touchStartIdx = -1;
            this.exitApp();
            return;
          }
        }
        this.touchStartIdx = -1;
        return;
      }
      if (event.type === TouchType.Cancel) {
        this.touchStartIdx = -1;
      }
    } catch (err) {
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

  private moveSource(): string {
    return this.moveFrom + '/' + this.moveName;
  }

  private canMoveHere(): boolean {
    if (!this.moveActive) {
      return false;
    }
    if (!this.moveIsDir) {
      return true;
    }
    const src = this.moveSource();
    const cwd = this.curDir();
    return cwd !== src && !cwd.startsWith(src + '/');
  }

  private canPutInto(name: string): boolean {
    if (!this.moveActive || !this.canMoveHere()) {
      return false;
    }
    const target = this.curDir() + '/' + name;
    if (this.moveIsDir) {
      const src = this.moveSource();
      return target !== src && !target.startsWith(src + '/');
    }
    return true;
  }

  private isMoveItem(name: string, isDir: boolean): boolean {
    return this.moveActive && this.moveName === name && this.moveIsDir === isDir && this.moveFrom === this.curDir();
  }

  private beginMove(name: string, isDir: boolean): void {
    this.moveActive = true;
    this.moveName = name;
    this.moveIsDir = isDir;
    this.moveFrom = this.curDir();
    this.menuVisible = false;
    this.refocusPage();
  }

  private cancelMove(): void {
    this.moveActive = false;
    this.moveName = '';
    this.moveIsDir = false;
    this.moveFrom = '';
  }

  private doMoveTo(targetDir: string): void {
    if (!this.moveActive) {
      return;
    }
    const src = this.moveSource();
    const dst = targetDir + '/' + this.moveName;
    if (src === dst) {
      this.cancelMove();
      this.refocusPage();
      return;
    }
    if (this.moveIsDir && (targetDir === src || targetDir.startsWith(src + '/'))) {
      return;
    }
    if (fs.accessSync(dst)) {
      popInfo(tr(this.lang, 'move'), tr(this.lang, 'folder_exists'));
      return;
    }
    try {
      fs.renameSync(src, dst);
      AppLog.instance().add('FS', `moved ${this.moveName} to ${targetDir}`);
      this.cancelMove();
      this.refresh();
      this.refocusPage();
    } catch (e) {
      popError(getContext(this), e);
    }
  }

  private poll(): void {
    try {
      this.wlanOk = this.svc.wlanIp() !== '' || this.svc.running;
      this.tRunning = this.svc.running;
      this.tStatus = this.svc.running ? this.svc.status : tr(this.lang, 'status_idle');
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
      return relPath(this.segs, this.lang);
    }
    return '.../' + this.segs.slice(this.segs.length - 2).join('/') + '/';
  }

  private resetListCenter(dirIndex: number, fileIndex: number): void {
    this.dirCenter = dirIndex;
    this.fileCenter = fileIndex;
    setTimeout(() => {
      try {
        this.minusScroller.scrollToIndex(dirIndex, false);
        this.fileScroller.scrollToIndex(fileIndex, false);
      } catch (err) {
      }
    }, 100);
  }

  private enterDir(name: string): void {
    this.dirCenterStack.push(this.dirCenter);
    this.fileCenterStack.push(this.fileCenter);
    this.segs = this.segs.concat([name]);
    this.refresh();
    this.idx = 0;
    this.resetListCenter(2, 2);
  }

  private goUp(): void {
    if (this.segs.length === 0) {
      return;
    }
    const dirTarget = this.dirCenterStack.pop() ?? 2;
    const fileTarget = this.fileCenterStack.pop() ?? 2;
    this.segs = this.segs.slice(0, this.segs.length - 1);
    this.refresh();
    this.resetListCenter(dirTarget, fileTarget);
  }

  private openFile(f: FileEntry): void {
    try {
      const fullPath: string = this.curDir() + '/' + f.name;
      const url: string = isMediaFile(fullPath, f.name) ? 'pages/Player' : 'pages/Viewer';
      router.pushUrl({
        url: url,
        params: { path: fullPath, name: f.name, size: f.size }
      });
    } catch (e) {
      popError(getContext(this), e);
    }
  }

  private showConfirm(title: string, msg: string, danger: boolean, action: () => void, swap: boolean = false): void {
    this.confirmTitle = title;
    this.confirmMsg = msg;
    this.confirmDanger = danger;
    this.confirmAction = action;
    this.confirmSwap = swap;
    this.confirmVisible = true;
  }

  private rmRecursive(path: string): void {
    const st = fs.statSync(path);
    if (st.isDirectory()) {
      const names = fs.listFileSync(path);
      for (const n of names) {
        this.rmRecursive(path + '/' + n);
      }
      fs.rmdirSync(path);
    } else {
      fs.unlinkSync(path);
    }
  }

  private doDeleteFolder(name: string): void {
    try {
      this.rmRecursive(this.curDir() + '/' + name);
      AppLog.instance().add('FS', `deleted folder ${name}`);
      this.refresh();
    } catch (e) {
      popError(getContext(this), e);
    }
  }

  private beginRename(name: string): void {
    this.renameOld = name;
    this.renameName = name;
    this.renameIsDir = this.menuIsDir;
    this.renameVisible = true;
  }

  private beginCreate(kind: string): void {
    this.createKind = kind;
    this.createName = kind === 'dir'
      ? tr(this.lang, 'default_new_folder')
      : tr(this.lang, 'default_new_file');
    this.createVisible = true;
  }

  private closeCreate(): void {
    this.createVisible = false;
    this.refocusPage();
  }

  private writeEmptyFile(target: string, name: string): void {
    try {
      const file = fs.openSync(target, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
      fs.closeSync(file);
      AppLog.instance().add('FS', `created file ${name}`);
      this.refresh();
      this.refocusPage();
    } catch (e) {
      popError(getContext(this), e);
    }
  }

  private doCreate(): void {
    const name = this.createName.trim();
    if (name.length === 0 || name.indexOf('/') >= 0) {
      popInfo(tr(this.lang, 'create'), tr(this.lang, 'name_invalid'));
      return;
    }
    const target = this.curDir() + '/' + name;
    let exists = false;
    try {
      exists = fs.accessSync(target);
    } catch (e) {
      exists = false;
    }
    if (this.createKind === 'dir') {
      if (exists) {
        popInfo(tr(this.lang, 'new_folder'), tr(this.lang, 'folder_exists'));
        return;
      }
      try {
        fs.mkdirSync(target);
        AppLog.instance().add('FS', `created folder ${name}`);
        this.refresh();
        this.refocusPage();
      } catch (e) {
        popError(getContext(this), e);
      }
      return;
    }
    if (exists) {
      this.showConfirm(tr(this.lang, 'file_exists'), tr1(this.lang, 'file_exists_overwrite_empty', name), true, () => {
        this.writeEmptyFile(target, name);
      });
      return;
    }
    this.writeEmptyFile(target, name);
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
      popInfo(tr(this.lang, 'rename'), tr(this.lang, 'rename_invalid'));
      return;
    }
    let exists = false;
    try {
      exists = fs.accessSync(target);
    } catch (e) {
      exists = false;
    }
    if (this.renameIsDir) {
      if (exists) {
        popInfo(tr(this.lang, 'rename'), tr(this.lang, 'folder_exists'));
        return;
      }
      try {
        fs.renameSync(this.curDir() + '/' + this.renameOld, target);
        AppLog.instance().add('FS', `renamed folder ${this.renameOld} -> ${newName}`);
        this.refresh();
      } catch (e) {
        popError(getContext(this), e);
      }
      return;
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
    this.showConfirm(tr(this.lang, 'file_exists'), tr1(this.lang, 'overwrite_confirm', newName), true, () => {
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
          popInfo(tr(this.lang, 'start_transfer'), tr(this.lang, 'ports_busy'));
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
        ArcList({ scroller: this.minusScroller, initialIndex: 2 }) {
          ArcListItem() {
            Column() {
              Text(this.compactPath())
                .fontSize(13)
                .fontColor('#000000')
                .width('100%')
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .textAlign(TextAlign.Center)
              Text(tr2(this.lang, 'dir_summary', `${this.dirs.length}`, `${this.files.length}`))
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
          ArcListItem() {
            Row() {
              Text('+')
                .fontSize(16)
                .fontColor('#000000')
                .margin({ right: 8 })
              Text(tr(this.lang, 'new_folder'))
                .fontSize(14)
                .fontColor('#000000')
            }
            .width('72%')
            .height(52)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
            .borderRadius(10)
            .border({ width: 1, color: '#000000' })
            .margin({ bottom: 4 })
            .onClick(() => this.beginCreate('dir'))
          }
          .autoScale(true)
          if (this.segs.length > 0) {
            ArcListItem() {
              Column() {
                Text('..')
                  .fontSize(14)
                  .fontColor('#000000')
                  .width('100%')
                Text(tr(this.lang, 'parent_dir'))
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
                Text(tr(this.lang, 'folder'))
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
              .backgroundColor(this.isMoveItem(d, true) ? '#B3E5FC' : '#FFFFFF')
              .border({ width: 1, color: '#DDDDDD' })
              .margin({ bottom: 4 })
              .onClick(() => this.enterDir(d))
              .gesture(LongPressGesture().onAction(() => {
                this.menuName = d;
                this.menuIsDir = true;
                this.menuVisible = true;
              }))
            }
            .autoScale(true)
          })
          if (this.dirs.length === 0 && this.segs.length === 0) {
            ArcListItem() {
              Text(tr(this.lang, 'no_subdirs'))
                .fontSize(12)
                .fontColor('#999999')
                .width('72%')
                .height(38)
                .textAlign(TextAlign.Center)
            }
            .autoScale(true)
          }
          ArcListItem() {
            Text(tr(this.lang, 'dir_list_footer'))
              .fontSize(10)
              .fontColor('#999999')
              .width('72%')
              .textAlign(TextAlign.Center)
              .padding({ top: 8, bottom: 8 })
          }
          .autoScale(true)
        }
        .layoutWeight(1)
        .width('100%')
        .scrollBar(BarState.Off)
        .clip(false)
        .cachedCount(40)
        .focusable(true)
        .focusOnTouch(true)
        .translate({ y: 1 })
        .id('minusList')
        .onScrollIndex((start: number, end: number, center: number) => {
          this.dirCenter = center;
        })
        .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
      }
      .width('100%')
      .height('100%')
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
            Text(relPath(this.segs, this.lang))
              .fontSize(13)
              .fontColor('#000000')
              .width('100%')
              .textAlign(TextAlign.Center)
          }
          .height(44)
          .autoScale(false)
          ArcListItem() {
            Row() {
              Text('+')
                .fontSize(16)
                .fontColor('#000000')
                .margin({ right: 8 })
              Text(this.canMoveHere() ? tr(this.lang, 'move_here') : tr(this.lang, 'new_file'))
                .fontSize(14)
                .fontColor(this.canMoveHere() ? '#1976D2' : '#000000')
            }
            .width('72%')
            .height(52)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
            .borderRadius(10)
            .border({ width: 1, color: this.canMoveHere() ? '#1976D2' : '#000000' })
            .margin({ bottom: 4 })
            .onClick(() => {
              if (this.canMoveHere()) {
                this.doMoveTo(this.curDir());
              } else {
                this.beginCreate('file');
              }
            })
          }
          .autoScale(true)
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
              .backgroundColor(this.isMoveItem(f.name, false) ? '#B3E5FC' : '#FFFFFF')
              .border({ width: 1, color: '#DDDDDD' })
              .margin({ bottom: 4 })
              .onClick(() => this.openFile(f))
              .gesture(LongPressGesture().onAction(() => {
                this.menuName = f.name;
                this.menuIsDir = false;
                this.menuVisible = true;
              }))
            }
            .autoScale(true)
          })
          if (this.files.length === 0) {
            ArcListItem() {
              Text(tr(this.lang, 'no_files'))
                .fontSize(12)
                .fontColor('#999999')
                .width('72%')
                .height(38)
                .textAlign(TextAlign.Center)
            }
            .autoScale(true)
          }
          ArcListItem() {
            Text(tr(this.lang, 'file_list_footer'))
              .fontSize(10)
              .fontColor('#999999')
              .width('72%')
              .textAlign(TextAlign.Center)
              .padding({ top: 8, bottom: 8 })
          }
          .autoScale(true)
        }
        .layoutWeight(1)
        .width('100%')
        .scrollBar(BarState.Off)
        .clip(false)
        .cachedCount(40)
        .focusable(true)
        .focusOnTouch(true)
        .translate({ y: 1 })
        .id('fileList')
        .onScrollIndex((start: number, end: number, center: number) => {
          this.fileCenter = center;
        })
        .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
      }
      .width('100%')
      .height('100%')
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
          Button(this.wlanOk ? tr(this.lang, 'start_transfer') : tr(this.lang, 'connect_wifi'))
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
          Button(tr(this.lang, 'stop_transfer'))
            .fontSize(13)
            .height(34)
            .width('100%')
            .borderRadius(10)
            .backgroundColor(this.tRunning ? '#D32F2F' : '#CCCCCC')
            .fontColor('#FFFFFF')
            .enabled(this.tRunning)
            .onClick(() => {
              this.showConfirm(tr(this.lang, 'stop_transfer'), tr(this.lang, 'stop_confirm_msg'), true, () => {
                this.svc.stop().then(() => {
                }).catch((e: Object) => {
                  popError(getContext(this), e);
                });
              });
            })
          Button(tr(this.lang, 'about'))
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
      Button(tr(this.lang, 'rename'))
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
      if (this.moveActive && this.menuIsDir && this.canPutInto(this.menuName)) {
        Button(tr(this.lang, 'put_in'))
          .fontSize(14)
          .height(36)
          .width('100%')
          .borderRadius(10)
          .backgroundColor('#E3F2FD')
          .fontColor('#1976D2')
          .margin({ top: 8 })
          .onClick(() => {
            this.menuVisible = false;
            this.doMoveTo(this.curDir() + '/' + this.menuName);
          })
      } else if (this.moveActive) {
        Button(tr(this.lang, 'cancel_select'))
          .fontSize(14)
          .height(36)
          .width('100%')
          .borderRadius(10)
          .backgroundColor('#F2F2F2')
          .fontColor('#000000')
          .margin({ top: 8 })
          .onClick(() => {
            this.menuVisible = false;
            this.cancelMove();
            this.refocusPage();
          })
      } else {
        Button(tr(this.lang, 'move'))
          .fontSize(14)
          .height(36)
          .width('100%')
          .borderRadius(10)
          .backgroundColor('#F2F2F2')
          .fontColor('#1976D2')
          .margin({ top: 8 })
          .onClick(() => {
            this.beginMove(this.menuName, this.menuIsDir);
          })
      }
      Button(tr(this.lang, 'delete'))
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
          const isDir = this.menuIsDir;
          const title = isDir ? tr(this.lang, 'delete_folder') : tr(this.lang, 'delete_file');
          this.showConfirm(title, tr1(this.lang, 'delete_confirm_msg', n), true, () => {
            if (isDir) {
              this.showConfirm(title, tr1(this.lang, 'delete_confirm_msg', n), true, () => {
                this.doDeleteFolder(n);
              }, true);
            } else {
              this.doDelete(n);
            }
          });
        })
      Button(tr(this.lang, 'cancel'))
        .fontSize(14)
        .height(36)
        .width('100%')
        .borderRadius(10)
        .backgroundColor('#000000')
        .fontColor('#FFFFFF')
        .margin({ top: 8 })
        .onClick(() => {
          this.menuVisible = false;
          this.refocusPage();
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
      Text(tr(this.lang, 'rename'))
        .fontSize(14)
        .fontColor('#000000')
      TextInput({ text: this.renameName })
        .fontSize(14)
        .fontColor('#000000')
        .placeholderColor('#999999')
        .height(40)
        .margin({ top: 8 })
        .backgroundColor('#F2F2F2')
        .borderRadius(8)
        .onChange((v: string) => {
          this.renameName = v;
        })
      Row({ space: 10 }) {
        Button(tr(this.lang, 'cancel'))
          .fontSize(14)
          .height(40)
          .layoutWeight(1)
          .borderRadius(10)
          .backgroundColor('#F2F2F2')
          .fontColor('#000000')
          .onClick(() => {
            this.renameVisible = false;
            this.refocusPage();
          })
        Button(tr(this.lang, 'confirm'))
          .fontSize(14)
          .height(40)
          .layoutWeight(1)
          .borderRadius(10)
          .backgroundColor('#000000')
          .fontColor('#FFFFFF')
          .onClick(() => {
            this.renameVisible = false;
            this.doRename(this.renameName.trim());
            this.refocusPage();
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
  CreateCard() {
    Column() {
      Text(this.createKind === 'dir' ? tr(this.lang, 'new_folder') : tr(this.lang, 'new_file'))
        .fontSize(14)
        .fontColor('#000000')
      TextInput({ text: this.createName })
        .fontSize(14)
        .fontColor('#000000')
        .placeholderColor('#999999')
        .height(40)
        .margin({ top: 8 })
        .backgroundColor('#F2F2F2')
        .borderRadius(8)
        .onChange((v: string) => {
          this.createName = v;
        })
      Row({ space: 10 }) {
        Button(tr(this.lang, 'cancel'))
          .fontSize(14)
          .height(40)
          .layoutWeight(1)
          .borderRadius(10)
          .backgroundColor('#F2F2F2')
          .fontColor('#000000')
          .onClick(() => {
            this.closeCreate();
          })
        Button(tr(this.lang, 'create'))
          .fontSize(14)
          .height(40)
          .layoutWeight(1)
          .borderRadius(10)
          .backgroundColor('#000000')
          .fontColor('#FFFFFF')
          .onClick(() => {
            this.createVisible = false;
            this.doCreate();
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
        if (this.confirmSwap) {
          Button(tr(this.lang, 'confirm'))
            .fontSize(14)
            .height(40)
            .layoutWeight(1)
            .borderRadius(10)
            .backgroundColor(this.confirmDanger ? '#D32F2F' : '#000000')
            .fontColor('#FFFFFF')
            .onClick(() => {
              this.confirmVisible = false;
              this.confirmAction();
              this.refocusPage();
            })
          Button(tr(this.lang, 'cancel'))
            .fontSize(14)
            .height(40)
            .layoutWeight(1)
            .borderRadius(10)
            .backgroundColor('#F2F2F2')
            .fontColor('#000000')
            .onClick(() => {
              this.confirmVisible = false;
              this.refocusPage();
            })
        } else {
          Button(tr(this.lang, 'cancel'))
            .fontSize(14)
            .height(40)
            .layoutWeight(1)
            .borderRadius(10)
            .backgroundColor('#F2F2F2')
            .fontColor('#000000')
            .onClick(() => {
              this.confirmVisible = false;
              this.refocusPage();
            })
          Button(tr(this.lang, 'confirm'))
            .fontSize(14)
            .height(40)
            .layoutWeight(1)
            .borderRadius(10)
            .backgroundColor(this.confirmDanger ? '#D32F2F' : '#000000')
            .fontColor('#FFFFFF')
            .onClick(() => {
              this.confirmVisible = false;
              this.confirmAction();
              this.refocusPage();
            })
        }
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
      .indicator(true)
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

      if (this.createVisible) {
        Column() {
          this.CreateCard()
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
    .onTouch((event: TouchEvent) => {
      this.onRootTouch(event);
    })
  }
}
