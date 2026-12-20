import { router } from '@kit.ArkUI';
import { ArcList, ArcListItem } from '@kit.ArkUI';
import { popError } from '../common/Errors';
import { tr } from '../common/I18n';
import { changeLanguage, getLangOverride } from '../common/Prefs';

interface AboutItem {
  label: string;
  value: string;
}

@Entry
@Component
struct About {
  private scroller: Scroller = new Scroller();
  @StorageLink('mbcdocsLang') @Watch('onLangChange') lang: string = 'zh';
  @State items: AboutItem[] = [];
  @State langVisible: boolean = false;
  @State langOverride: string = '';

  aboutToAppear(): void {
    this.langOverride = getLangOverride();
    this.loadItems();
    setTimeout(() => {
      this.focusList();
    }, 400);
  }

  onLangChange(): void {
    this.langOverride = getLangOverride();
    this.loadItems();
  }

  onPageShow(): void {
    setTimeout(() => {
      this.focusList();
    }, 300);
  }

  onBackPress(): boolean {
    if (this.langVisible) {
      this.langVisible = false;
      this.refocusList();
      return true;
    }
    return false;
  }

  private focusList(): void {
    try {
      this.getUIContext().getFocusController().requestFocus('aboutList');
    } catch (err) {
    }
  }

  private refocusList(): void {
    setTimeout(() => {
      this.focusList();
    }, 260);
  }

  private loadItems(): void {
    const L = this.lang;
    this.items = [
      { label: tr(L, 'version_label'), value: tr(L, 'app_version') },
      { label: tr(L, 'qq_label'), value: '287438303' },
      { label: tr(L, 'license_label'), value: tr(L, 'license_value') },
      { label: tr(L, 'repo_label'), value: 'https://github.com/laman29/mbcdocs' },
      { label: tr(L, 'created_label'), value: '2026.12.12' }
    ];
  }

  private pickLang(override: string): void {
    changeLanguage(override);
    this.langOverride = override;
    this.langVisible = false;
    this.refocusList();
  }

  private go(url: string): void {
    router.pushUrl({ url: url }).catch((e: Object) => popError(getContext(this), e));
  }

  @Builder
  LangCard() {
    Column() {
      Text(tr(this.lang, 'language_title'))
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor('#000000')
      Button((this.langOverride === '' ? '✓ ' : '') + tr(this.lang, 'lang_follow'))
        .fontSize(13)
        .height(36)
        .width('100%')
        .borderRadius(10)
        .backgroundColor('#F2F2F2')
        .fontColor('#000000')
        .margin({ top: 8 })
        .onClick(() => {
          this.pickLang('');
        })
      Button((this.langOverride === 'zh' ? '✓ ' : '') + tr(this.lang, 'lang_zh'))
        .fontSize(13)
        .height(36)
        .width('100%')
        .borderRadius(10)
        .backgroundColor('#F2F2F2')
        .fontColor('#000000')
        .margin({ top: 6 })
        .onClick(() => {
          this.pickLang('zh');
        })
      Button((this.langOverride === 'en' ? '✓ ' : '') + tr(this.lang, 'lang_en'))
        .fontSize(13)
        .height(36)
        .width('100%')
        .borderRadius(10)
        .backgroundColor('#F2F2F2')
        .fontColor('#000000')
        .margin({ top: 6 })
        .onClick(() => {
          this.pickLang('en');
        })
      Button(tr(this.lang, 'cancel'))
        .fontSize(13)
        .height(34)
        .width('100%')
        .borderRadius(10)
        .backgroundColor('#000000')
        .fontColor('#FFFFFF')
        .margin({ top: 8 })
        .onClick(() => {
          this.langVisible = false;
          this.refocusList();
        })
    }
    .width('72%')
    .padding(12)
    .borderRadius(14)
    .backgroundColor('#FFFFFF')
    .border({ width: 1, color: '#000000' })
  }

  build() {
    Stack() {
      Column() {
        Column() {
          ArcList({ scroller: this.scroller, initialIndex: 2 }) {
            ArcListItem() {
              Row() {
                Text(tr(this.lang, 'about'))
                  .fontSize(15)
                  .fontColor('#000000')
                  .width('100%')
                  .textAlign(TextAlign.Center)
              }
              .width('100%')
              .height(44)
              .justifyContent(FlexAlign.Center)
            }
            .height(44)
            .autoScale(false)
            ArcListItem() {
              Row() {
                Text(tr(this.lang, 'faq_title'))
                  .fontSize(13)
                  .fontColor('#FFFFFF')
              }
              .width('100%')
              .height(38)
              .borderRadius(10)
              .backgroundColor('#000000')
              .justifyContent(FlexAlign.Center)
              .margin({ bottom: 6 })
              .onClick(() => {
                this.go('pages/Faq');
              })
              .gesture(LongPressGesture().onAction(() => {
              }))
            }
            .autoScale(true)
            ForEach(this.items, (it: AboutItem) => {
              ArcListItem() {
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
                .onClick(() => {
                })
                .gesture(LongPressGesture().onAction(() => {
                }))
              }
              .autoScale(true)
            })
            ArcListItem() {
              Row() {
                Text(tr(this.lang, 'log_title'))
                  .fontSize(13)
                  .fontColor('#000000')
              }
              .width('100%')
              .height(38)
              .borderRadius(10)
              .backgroundColor('#FFFFFF')
              .border({ width: 1, color: '#000000' })
              .justifyContent(FlexAlign.Center)
              .margin({ bottom: 6 })
              .onClick(() => {
                this.go('pages/Log');
              })
              .gesture(LongPressGesture().onAction(() => {
              }))
            }
            .autoScale(true)
            ArcListItem() {
              Row() {
                Text(tr(this.lang, 'changelog_title'))
                  .fontSize(13)
                  .fontColor('#000000')
              }
              .width('100%')
              .height(38)
              .borderRadius(10)
              .backgroundColor('#FFFFFF')
              .border({ width: 1, color: '#000000' })
              .justifyContent(FlexAlign.Center)
              .margin({ bottom: 6 })
              .onClick(() => {
                this.go('pages/Changelog');
              })
              .gesture(LongPressGesture().onAction(() => {
              }))
            }
            .autoScale(true)
            ArcListItem() {
              Row() {
                Text(tr(this.lang, 'privacy_title'))
                  .fontSize(13)
                  .fontColor('#000000')
              }
              .width('100%')
              .height(38)
              .borderRadius(10)
              .backgroundColor('#FFFFFF')
              .border({ width: 1, color: '#000000' })
              .justifyContent(FlexAlign.Center)
              .margin({ bottom: 6 })
              .onClick(() => {
                this.go('pages/Privacy');
              })
              .gesture(LongPressGesture().onAction(() => {
              }))
            }
            .autoScale(true)
            ArcListItem() {
              Row() {
                Text(tr(this.lang, 'mbc_title'))
                  .fontSize(13)
                  .fontColor('#FFFFFF')
              }
              .width('100%')
              .height(38)
              .borderRadius(10)
              .backgroundColor('#000000')
              .justifyContent(FlexAlign.Center)
              .margin({ bottom: 6 })
              .onClick(() => {
                this.go('pages/Mbc');
              })
              .gesture(LongPressGesture().onAction(() => {
              }))
            }
            .autoScale(true)
            ArcListItem() {
              Row() {
                Text(tr(this.lang, 'language_title'))
                  .fontSize(13)
                  .fontColor('#000000')
              }
              .width('100%')
              .height(38)
              .borderRadius(10)
              .backgroundColor('#FFFFFF')
              .border({ width: 1, color: '#000000' })
              .justifyContent(FlexAlign.Center)
              .onClick(() => {
                this.langVisible = true;
              })
              .gesture(LongPressGesture().onAction(() => {
              }))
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
          .id('aboutList')
          .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
        }
        .width('70%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#FFFFFF')
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)

      if (this.langVisible) {
        Column() {
          this.LangCard()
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
