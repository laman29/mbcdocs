import { router } from '@kit.ArkUI';


interface ChangeItem {
  title: string;
  details: string[];
}

const CHANGES: ChangeItem[] = [
  {
    title: 'v0-261213 · 构建 29（2026.12.13）',
    details: [
      '网页端新增文件面板：浏览/新建/重命名/移动/删除/下载（单文件与目录 zip）/在线编辑',
      '上传改为预提交 + merge，支持上传文件与上传文件夹',
      '大的上传与下载改为流式处理，30MB 不再内存溢出',
      '负一屏改用与零屏一致的卡片样式',
      '状态显示累计「成功上传N个文件」'
    ]
  },
  {    title: 'v0-261212 · 构建 28（2026.12.13）',
    details: [
      '网页端交互对齐 panel：单击文件夹直接进入、单击文件选中、双击文件直接编辑、右键等同单击',
      '修复：手机键盘弹出时遮住弹窗按钮，导致「创建」点了没反应（不再自动聚焦输入框）'
    ]
  },
  {    title: 'v0-261212 · 构建 27（2026.12.13）',
    details: [
      '负一屏改为与零屏一致的卡片样式（标题卡 + 名称/副标题卡片）',
      '网页端新增「新建文件」',
      '网页端新增预上传底栏：所选文件先排队，点「上传」进暂存，再合并到当前目录'
    ]
  },
  {    title: 'v0-261212 · 构建 26（2026.12.13）',
    details: [
      '网页端新增文件浏览器：目录列表/进入目录/上一级/新建文件夹',
      '上传改为预提交：先传暂存目录，点 merge 一次性合并到当前目录；同名弹确认后覆盖',
      '网页端支持重命名、移动、删除、下载（单文件 + 目录打包 zip）、在线编辑文本',
      '隐藏以 . 开头的内部文件'
    ]
  },
  {    title: 'v0-261212 · 构建 25（2026.12.13）',
    details: [
      '修复：保存成功后「返回」立即可用',
      '修复：有未保存修改时手势返回/系统返回同样被拦截'
    ]
  },
  {
    title: 'v0-261212 · 构建 24（2026.12.13）',
    details: [
      '编辑模式：底部改为「回档 / 保存」；进入编辑即记录存档点',
      '有未保存修改时「返回」不可用；保存后可用；回档确认后把存档点写回文件并退出编辑'
    ]
  },
  {
    title: 'v0-261212 · 构建 23（2026.12.13）',
    details: [
      '首次启动在主文件夹生成 3 个示例文件：笔记.md、读书笔记.txt、训练计划.json'
    ]
  },
  {
    title: 'v0-261212 · 构建 22（2026.12.13）',
    details: [
      '回退到「原生表冠」版本：四页为 List + focusable/focusOnTouch/defaultFocus/digitalCrownSensitivity，无手动滚动与诊断日志'
    ]
  },
  {
    title: 'v0-261212 · 构建 21（2026.12.13）',
    details: [
      '关于页改为弧面列表 ArcList（日志与正一屏保持普通布局）'
    ]
  },
  {
    title: 'v0-261212 · 构建 20（2026.12.13）',
    details: [
      '常见问题 / 更新历史 / 记忆B细胞 改为弧面列表 ArcList，使用系统原生表冠滚动'
    ]
  },
  {
    title: 'v0-261212 · 构建 19（2026.12.13）',
    details: [
      '清理：去掉表冠诊断日志与手动滚动代码，FAQ / 更新历史 / 记忆B细胞 改用原生表冠滚动',
      '原生表冠：focusable + focusOnTouch + defaultFocus + digitalCrownSensitivity'
    ]
  },
  {
    title: 'v0-261212 · 构建 18（2026.12.13）',
    details: [
      '兼容性提升到 HarmonyOS 6.0（compatibleSdkVersion 6.0.0(20)），不再兼容 5.x'
    ]
  },
  {
    title: 'v0-261212 · 构建 17（2026.12.13）',
    details: [
      '修复：常见问题、更新历史、记忆B细胞、日志改为 List，表冠可滚动（进入页面主动取焦，返回按钮不抢焦点）',
      '调整：零屏标题作为列表第一项，默认当前项为第二项；中心落到标题时自动回弹'
    ]
  },
  {
    title: 'v0-261212 · 构建 16（2026.12.13）',
    details: [
      '修复：正一屏 5 项内容竖直方向居中',
      '修复：更新历史页进入时主动请求焦点，表冠可滚动'
    ]
  },
  {
    title: 'v0-261212 · 构建 15（2026.12.13）',
    details: [
      '修复：关于页与更新历史页底部按安全区留白，内容不再贴到屏幕下边缘'
    ]
  },
  {
    title: 'v0-261212 · 构建 14（2026.12.13）',
    details: [
      '第零屏与负一屏改为弧面列表 ArcList（近大远小），支持表冠滚动'
    ]
  },
  {
    title: 'v0-261212 · 构建 13（2026.12.13）',
    details: [
      '改进：列表视口延伸到屏幕边缘，列表项只有完全滚出屏幕才消失（不再在安全区边缘截断）',
      '布局仍以安全区为基准：顶部标题从安全区顶部开始，左右宽度仍按安全区'
    ]
  },
  {
    title: 'v0-261212 · 构建 12（2026.12.13）',
    details: [
      '改进：列表只在安全区布局，内容不再在安全区边缘被截断，可滚动显示到安全区之外'
    ]
  },
  {
    title: 'v0-261212 · 构建 11（2026.12.13）',
    details: [
      '修复：表冠滚动改为「获得焦点 + 系统灵敏度」，切换页面时同步切换焦点',
      '修复：关于页「日志」「更新历史」「常见问题」「记忆B细胞」圆角与其他条目一致（8vp）',
      '修复：传输页 5 项在可视区内完整显示'
    ]
  },
  {
    title: 'v0-261212 · 构建 10（2026.12.13）',
    details: [
      '新增：所有可滚动页面支持表冠（数码表冠）滚动',
      '新增：关于页顶部「常见问题」按钮与帮助页'
    ]
  },
  {
    title: 'v0-261212 · 构建 9（2026.12.13）',
    details: [
      '优化：关于页、记忆B细胞页、更新历史页文字统一左对齐，更好读'
    ]
  },
  {
    title: 'v0-261212 · 构建 8（2026.12.13）',
    details: [
      '修复：重命名时总提示「文件已存在」（accessSync 返回值用错）'
    ]
  },
  {
    title: 'v0-261212 · 构建 7（2026.12.13）',
    details: [
      '新增：文本文件可编辑并保存（≤1MiB 整文件读写）',
      '超过 1MiB 的文本仍只读，查看仍只显示前 1024 字节'
    ]
  },
  {
    title: 'v0-261212 · 构建 6（2026.12.13）',
    details: [
      '改进：长按文件的菜单、删除/停止确认、重命名都改为自带白底黑字弹窗',
      '长按菜单固定为「重命名 / 删除 / 取消」三项'
    ]
  },
  {
    title: 'v0-261212 · 构建 5（2026.12.13）',
    details: [
      '修复：传输网页中文乱码（响应体按 UTF-8 编码）',
      '修复：页面按屏幕 70% 安全区排版，不再超出圆形边界',
      '优化：返回 / 清空 / 关于等按钮加大'
    ]
  },
  {
    title: 'v0-261212 · 构建 4（2026.12.13）',
    details: [
      '修复：内容超出手表圆形边界，现限制在直径的 1/√2 安全区内',
      '修复：应用列表名称显示为 label，现显示 mbcdocs'
    ]
  },
  {
    title: 'v0-261212 · 构建 3（2026.12.13）',
    details: [
      '修复：手表应用列表里的名称显示为 “label”',
      '原因：EntryAbility_label 资源值仍是模板占位符',
      '现在显示为 mbcdocs'
    ]
  },
  {
    title: 'v0-261212 · 构建 2（2026.12.13）',
    details: [
      '关于页新增「日志」「更新历史」两个入口',
      '日志页：显示运行日志，可滚动、可清空',
      '更新历史页：每次构建记录，新的在最上面'
    ]
  },
  {
    title: 'v0-261212 · 构建 1（2026.12.12）',
    details: [
      '首个版本：三屏界面（文件夹 / 文件 / 传输）',
      '局域网 HTTP 上传，端口 55555-55559 自动选择',
      '文件查看：txt（UTF-8）黑色文本、图片直显、其他蓝色十六进制，最多 1024 字节',
      '长按文件：重命名 / 删除 / 取消，删除与覆盖均有确认',
      '关于页与「记忆B细胞」页'
    ]
  }
];

@Entry
@Component
struct Changelog {
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    setTimeout(() => {
      try {
        this.getUIContext().getFocusController().requestFocus('chgList');
      } catch (err) {
      }
    }, 400);
  }

  build() {
    Column() {
      Column() {
        Row() {
          Text('更新历史')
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
          ForEach(CHANGES, (c: ChangeItem) => {
            ListItem() {
              Column() {
                Text(c.title)
                  .fontSize(11)
                  .fontColor('#000000')
                  .fontWeight(FontWeight.Bold)
                  .width('100%')
                  .textAlign(TextAlign.Start)
                ForEach(c.details, (d: string) => {
                  Text('· ' + d)
                    .fontSize(10)
                    .fontColor('#333333')
                    .width('100%')
                    .textAlign(TextAlign.Start)
                    .lineHeight(14)
                    .margin({ top: 2 })
                })
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')
              .padding(7)
              .borderRadius(10)
              .border({ width: 1, color: '#DDDDDD' })
              .margin({ bottom: 8 })
            }
          })
        }
        .layoutWeight(1)
        .width('100%')
        .id('chgList')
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