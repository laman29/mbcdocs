import { router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { PrivacySection, getPrivacySections } from '../common/Content';
import { clearPrivacyAgreed, isPrivacyAgreed, setPrivacyAgreed } from '../common/Prefs';
import { tr } from '../common/I18n';
import { popError } from '../common/Errors';

interface PrivacyParams {
  firstRun?: boolean;
}

@Entry
@Component
struct Privacy {
  private scroller: Scroller = new Scroller();
  @StorageLink('mbcdocsLang') @Watch('onLangChange') lang: string = 'zh';
  @State sections: PrivacySection[] = [];
  private firstRun: boolean = false;

  aboutToAppear(): void {
    let first = !isPrivacyAgreed();
    try {
      const p = router.getParams() as PrivacyParams;
      if (p !== undefined && p !== null) {
        if (p.firstRun === true) {
          first = true;
        } else if (p.firstRun === false) {
          first = false;
        }
      }
    } catch (err) {
    }
    this.firstRun = first;
    this.sections = getPrivacySections(this.lang);
    setTimeout(() => {
      this.focusList();
    }, 400);
  }

  onLangChange(): void {
    this.sections = getPrivacySections(this.lang);
  }

  onPageShow(): void {
    setTimeout(() => {
      this.focusList();
    }, 300);
  }

  onBackPress(): boolean {
    if (this.firstRun) {
      return true;
    }
    return false;
  }

  private focusList(): void {
    try {
      this.getUIContext().getFocusController().requestFocus('privacyList');
    } catch (err) {
    }
  }

  private onAction(): void {
    if (this.firstRun) {
      setPrivacyAgreed();
      router.replaceUrl({ url: 'pages/Index' }).catch((e: Object) => popError(getContext(this), e));
      return;
    }
    clearPrivacyAgreed();
    this.exitApp();
  }

  private exitApp(): void {
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      ctx.terminateSelf().catch((e: Object) => {
      });
    } catch (e) {
    }
  }

  build() {
    List({ scroller: this.scroller, initialIndex: 0 }) {
      ListItem() {
        Row() {
          Column() {
            Text(tr(this.lang, 'privacy_title'))
              .fontSize(15)
              .fontColor('#000000')
              .width('100%')
              .textAlign(TextAlign.Center)
            Text(tr(this.lang, 'privacy_effective'))
              .fontSize(9)
              .fontColor('#777777')
              .width('100%')
              .textAlign(TextAlign.Start)
              .margin({ top: 2 })
            if (this.firstRun) {
              Text(tr(this.lang, 'privacy_first_run_intro'))
                .fontSize(11)
                .fontColor('#000000')
                .width('100%')
                .textAlign(TextAlign.Start)
                .lineHeight(16)
                .margin({ top: 8 })
            }
          }
          .width('70%')
          .alignItems(HorizontalAlign.Start)
          .focusable(false)
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .padding({ top: 33, bottom: 6 })
        .focusable(false)
      }
      .focusable(false)
      ForEach(this.sections, (s: PrivacySection) => {
        ListItem() {
          Row() {
            Column() {
              Text(s.title)
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor('#000000')
                .width('100%')
                .textAlign(TextAlign.Start)
              Text(s.body)
                .fontSize(10)
                .fontColor('#333333')
                .lineHeight(14)
                .width('100%')
                .textAlign(TextAlign.Start)
                .margin({ top: 2 })
            }
            .alignItems(HorizontalAlign.Start)
            .width('70%')
            .padding(8)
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
      ListItem() {
        Row() {
          Button(this.firstRun ? tr(this.lang, 'privacy_agree_button') : tr(this.lang, 'privacy_revoke_button'))
            .fontSize(12)
            .height(38)
            .width('70%')
            .borderRadius(10)
            .backgroundColor(this.firstRun ? '#000000' : '#F2F2F2')
            .fontColor(this.firstRun ? '#FFFFFF' : '#D32F2F')
            .border({ width: this.firstRun ? 0 : 1, color: '#D32F2F' })
            .focusable(false)
            .onClick(() => {
              this.onAction();
            })
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .padding({ top: 12, bottom: 4 })
        .focusable(false)
      }
      .focusable(false)
    }
    .width('100%')
    .height('100%')
    .id('privacyList')
    .scrollBar(BarState.Off)
    .clip(false)
    .cachedCount(40)
    .contentEndOffset(33)
    .focusable(true)
    .focusOnTouch(true)
    .defaultFocus(true)
    .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
    .backgroundColor('#FFFFFF')
  }
}
