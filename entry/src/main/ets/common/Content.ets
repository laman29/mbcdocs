export interface QaItem {
  q: string;
  a: string;
}

export interface ChangeItem {
  title: string;
  details: string[];
}

export interface PrivacySection {
  title: string;
  body: string;
}

export function getQA(lang: string): QaItem[] {
  if (lang === 'en') {
    return [
      {
        q: 'Why does the web page fail to open or hang?',
        a: 'The watch disconnects Wi-Fi when the screen turns off. Enable "Always on" while transferring, then turn it off afterwards.'
      },
      {
        q: 'The transfer was interrupted. What should I do?',
        a: 'Incomplete files are not kept on the watch. Just upload them again.'
      },
      {
        q: 'Other questions / issues / suggestions',
        a: 'Join our QQ group: 287438303'
      }
    ];
  }
  return [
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
}

export function getParas(lang: string): string[] {
  if (lang === 'en') {
    return [
      'mbc: memory B cell',
      'Lymphocytes play a vital role in the immune response, including B lymphocytes (B cells) and T lymphocytes (T cells).',
      'Activated B cells produce antibodies. Because antibodies work in body fluids, this antibody-based defense is called humoral immunity.',
      'Stimulated by two signals, B cells divide and differentiate: most become plasma cells, and a small portion become memory B cells. Cytokines promote this process.',
      'Memory cells can survive for years or even decades after the antigen disappears. Upon re-exposure to the same antigen, they rapidly proliferate and differentiate, quickly producing large amounts of antibodies.',
      '(Memory cells need to differentiate before they can secrete antibodies!)'
    ];
  }
  return [
    'mbc：记忆B细胞（memory B cell）',
    '淋巴细胞在机体的免疫反应中起着非常重要的作用，包括B淋巴细胞（简称B细胞）和T淋巴细胞（简称T细胞）。',
    'B细胞激活后可以产生抗体。由于抗体存在于体液中，所以这种主要靠抗体“作战”的方式称为体液免疫。',
    'B细胞受到两个信号的刺激后开始分裂、分化，大部分分化为浆细胞，小部分分化为记忆B细胞。细胞因子能促进B细胞的分裂、分化过程。',
    '记忆细胞可以在抗原消失后存活几年甚至几十年，当再次接触这种抗原时，能迅速增殖分化，分化后快速产生大量抗体。',
    '（记忆细胞需要分化才可以分泌抗体哦！）'
  ];
}

const CHANGES_ZH: ChangeItem[] = [
  {
    title: 'v0-261217 · 构建 31（2026.12.17）',
    details: [
      '修复：重命名输入框文字颜色改为黑色，白底上清晰可见',
      '新增：手表端可直接新建文件与文件夹，入口位于列表第 2 项（标题之后）',
      '调整：左右切页恢复原生 Swiper 动效，列表滚动改回原生表冠惯性滚动'
    ]
  },
  {
    title: 'v0-261217 · 构建 30（2026.12.17）',
    details: [
      '新增：首次启动隐私政策弹窗与隐私政策页面',
      '新增：中英文双语界面，跟随系统并支持应用内切换',
      '新增：应用图标与启动页图标',
      '适配：所有界面支持旋转表冠滚动',
      '修复：主界面与负一屏列表居中锚点回到 50vh',
      '调整：主界面右滑先切到左侧页面，最左页右滑退出应用'
    ]
  },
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
  {
    title: 'v0-261212 · 构建 28（2026.12.13）',
    details: [
      '网页端交互对齐 panel：单击文件夹直接进入、单击文件选中、双击文件直接编辑、右键等同单击',
      '修复：手机键盘弹出时遮住弹窗按钮，导致「创建」点了没反应（不再自动聚焦输入框）'
    ]
  },
  {
    title: 'v0-261212 · 构建 27（2026.12.13）',
    details: [
      '负一屏改为与零屏一致的卡片样式（标题卡 + 名称/副标题卡片）',
      '网页端新增「新建文件」',
      '网页端新增预上传底栏：所选文件先排队，点「上传」进暂存，再合并到当前目录'
    ]
  },
  {
    title: 'v0-261212 · 构建 26（2026.12.13）',
    details: [
      '网页端新增文件浏览器：目录列表/进入目录/上一级/新建文件夹',
      '上传改为预提交：先传暂存目录，点 merge 一次性合并到当前目录；同名弹确认后覆盖',
      '网页端支持重命名、移动、删除、下载（单文件 + 目录打包 zip）、在线编辑文本',
      '隐藏以 . 开头的内部文件'
    ]
  },
  {
    title: 'v0-261212 · 构建 25（2026.12.13）',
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

const CHANGES_EN: ChangeItem[] = [
  {
    title: 'v0-261217 · Build 31 (2026.12.17)',
    details: [
      'Fixed: rename input text is now black and clearly visible on the white background',
      'Added: create files and folders directly on the watch from the second list item (right after the title)',
      'Changed: native Swiper animations restored for page swiping, and native crown inertia scrolling restored for lists'
    ]
  },
  {
    title: 'v0-261217 · Build 30 (2026.12.17)',
    details: [
      'Added: privacy policy dialog on first launch and a privacy policy page',
      'Added: Chinese/English UI that follows the system language with an in-app switch',
      'Added: app icon and start window icon',
      'Adapted: all screens support digital crown scrolling',
      'Fixed: the center anchor of the main and left lists is back at 50vh',
      'Changed: swipe right on the main screen goes to the left page; swipe right on the leftmost page exits the app'
    ]
  },
  {
    title: 'v0-261213 · Build 29 (2026.12.13)',
    details: [
      'Web: added file panel — browse, create, rename, move, delete, download (file or folder zip), and edit online',
      'Upload now stages files first and merges into the current folder; supports uploading files and folders',
      'Large uploads and downloads are streamed, so 30 MB no longer runs out of memory',
      'Left page now uses the same card style as the main page',
      'Status now shows cumulative "N files uploaded successfully"'
    ]
  },
  {
    title: 'v0-261212 · Build 28 (2026.12.13)',
    details: [
      'Web interactions aligned with panel: single-click folder opens, single-click file selects, double-click file edits, right-click behaves like single-click',
      'Fixed: the phone keyboard covered dialog buttons so "Create" did not respond (input is no longer auto-focused)'
    ]
  },
  {
    title: 'v0-261212 · Build 27 (2026.12.13)',
    details: [
      'Left page now uses the same card style as the main page (title card + name/subtitle cards)',
      'Web: added "New file"',
      'Web: added pre-upload tray — selected files queue first, click "Upload" to stage, then merge into the current folder'
    ]
  },
  {
    title: 'v0-261212 · Build 26 (2026.12.13)',
    details: [
      'Web: added file browser — list folders, enter folder, go up, create folder',
      'Uploads are staged first: upload to a temp folder, then merge into the current folder; conflicts prompt to overwrite',
      'Web supports rename, move, delete, download (file or folder zip), and online text editing',
      'Internal files starting with . are hidden'
    ]
  },
  {
    title: 'v0-261212 · Build 25 (2026.12.13)',
    details: [
      'Fixed: "Back" is immediately available after saving',
      'Fixed: gesture/system back is also intercepted when there are unsaved changes'
    ]
  },
  {
    title: 'v0-261212 · Build 24 (2026.12.13)',
    details: [
      'Edit mode: bottom actions are "Revert / Save"; entering edit records a checkpoint',
      'When there are unsaved changes, "Back" is disabled and enabled after saving; reverting writes the checkpoint back and exits edit mode'
    ]
  },
  {
    title: 'v0-261212 · Build 23 (2026.12.13)',
    details: [
      'First launch creates three sample files in the home folder: 笔记.md, 读书笔记.txt, 训练计划.json'
    ]
  },
  {
    title: 'v0-261212 · Build 22 (2026.12.13)',
    details: [
      'Reverted to the native-crown version: four pages use List + focusable/focusOnTouch/defaultFocus/digitalCrownSensitivity, with no manual scrolling or diagnostic logs'
    ]
  },
  {
    title: 'v0-261212 · Build 21 (2026.12.13)',
    details: [
      'About page switched to the arc list ArcList (Log and the main page keep the normal layout)'
    ]
  },
  {
    title: 'v0-261212 · Build 20 (2026.12.13)',
    details: [
      'FAQ / Changelog / Memory B Cells switched to ArcList, using native system crown scrolling'
    ]
  },
  {
    title: 'v0-261212 · Build 19 (2026.12.13)',
    details: [
      'Cleanup: removed crown diagnostic logs and manual scrolling code; FAQ / Changelog / Memory B Cells use native crown scrolling',
      'Native crown: focusable + focusOnTouch + defaultFocus + digitalCrownSensitivity'
    ]
  },
  {
    title: 'v0-261212 · Build 18 (2026.12.13)',
    details: [
      'Compatibility raised to HarmonyOS 6.0 (compatibleSdkVersion 6.0.0(20)); no longer supports 5.x'
    ]
  },
  {
    title: 'v0-261212 · Build 17 (2026.12.13)',
    details: [
      'Fixed: FAQ, Changelog, Memory B Cells, and Log now use List and scroll with the crown (focus requested on enter; Back button does not steal focus)',
      'Adjusted: the main page title is the first list item and the default item is the second; focus snapping to the title auto-rebounds'
    ]
  },
  {
    title: 'v0-261212 · Build 16 (2026.12.13)',
    details: [
      'Fixed: the five items on the right page are vertically centered',
      'Fixed: Changelog requests focus on enter so the crown can scroll'
    ]
  },
  {
    title: 'v0-261212 · Build 15 (2026.12.13)',
    details: [
      'Fixed: About and Changelog keep bottom safe-area padding so content no longer touches the screen edge'
    ]
  },
  {
    title: 'v0-261212 · Build 14 (2026.12.13)',
    details: [
      'Main and left pages switched to the arc list ArcList (near-large/far-small) with crown scrolling'
    ]
  },
  {
    title: 'v0-261212 · Build 13 (2026.12.13)',
    details: [
      'Improved: the list viewport extends to the screen edges; items disappear only after fully scrolling off-screen (no clipping at the safe-area edge)',
      'Layout still follows the safe area: the top title starts at the safe-area top and width follows the safe area'
    ]
  },
  {
    title: 'v0-261212 · Build 12 (2026.12.13)',
    details: [
      'Improved: the list lays out inside the safe area; content scrolls beyond the safe-area edge instead of being clipped there'
    ]
  },
  {
    title: 'v0-261212 · Build 11 (2026.12.13)',
    details: [
      'Fixed: crown scrolling now uses "focus + system sensitivity" and switches focus with pages',
      'Fixed: About page "Log", "Changelog", "FAQ", and "Memory B Cells" round corners match other items (8vp)',
      'Fixed: all five items on the transfer page fit on screen'
    ]
  },
  {
    title: 'v0-261212 · Build 10 (2026.12.13)',
    details: [
      'Added: all scrollable pages support the digital crown',
      'Added: "FAQ" button at the top of About and a help page'
    ]
  },
  {
    title: 'v0-261212 · Build 9 (2026.12.13)',
    details: [
      'Improved: About, Memory B Cells, and Changelog text left-aligned for readability'
    ]
  },
  {
    title: 'v0-261212 · Build 8 (2026.12.13)',
    details: [
      'Fixed: rename always reported "File already exists" (wrong accessSync return value)'
    ]
  },
  {
    title: 'v0-261212 · Build 7 (2026.12.13)',
    details: [
      'Added: text files can be edited and saved (whole-file read/write ≤1 MiB)',
      'Text files over 1 MiB remain read-only; viewing still shows only the first 1024 bytes'
    ]
  },
  {
    title: 'v0-261212 · Build 6 (2026.12.13)',
    details: [
      'Improved: long-press file menu, delete/stop confirmations, and rename use custom white-on-black dialogs',
      'Long-press menu fixed to "Rename / Delete / Cancel"'
    ]
  },
  {
    title: 'v0-261212 · Build 5 (2026.12.13)',
    details: [
      'Fixed: Chinese garbled in the transfer web page (response body encoded as UTF-8)',
      'Fixed: page laid out in the screen\'s 70% safe area, no longer exceeding the circular screen',
      'Improved: larger Back / Clear / About buttons'
    ]
  },
  {
    title: 'v0-261212 · Build 4 (2026.12.13)',
    details: [
      'Fixed: content exceeded the circular screen; now limited to the 1/√2 safe area of the diameter',
      'Fixed: app list name showed "label"; now shows mbcdocs'
    ]
  },
  {
    title: 'v0-261212 · Build 3 (2026.12.13)',
    details: [
      'Fixed: app name in the watch app list showed "label"',
      'Cause: the EntryAbility_label resource was still a template placeholder',
      'Now shows mbcdocs'
    ]
  },
  {
    title: 'v0-261212 · Build 2 (2026.12.13)',
    details: [
      'About page added "Log" and "Changelog" entries',
      'Log page: shows runtime logs, scrollable and clearable',
      'Changelog page: records each build, newest first'
    ]
  },
  {
    title: 'v0-261212 · Build 1 (2026.12.12)',
    details: [
      'First version: three screens (folders / files / transfer)',
      'LAN HTTP upload with automatic port selection 55555–55559',
      'File viewing: txt (UTF-8) as black text, images inline, other files as blue hex, up to 1024 bytes',
      'Long-press file: Rename / Delete / Cancel; deleting and overwriting both require confirmation',
      'About page and "Memory B Cells" page'
    ]
  }
];

const CHANGES_ZH_V1: ChangeItem[] = [
  {
    title: 'v1.0.0（2026.12.27）',
    details: [
      '文件管理：主屏/负一屏文件与文件夹列表、新建、重命名、移动、放进去、删除（文件夹二次确认）',
      '局域网传输：网页上传/下载、原始流式大文件上传（支持约 100MB+），多端口自动选择',
      '文档：文本查看/编辑/保存/回档、图片查看、十六进制查看；修复空文件回档崩溃',
      '音频：DSP 原生解码、均衡器编辑/叠加曲线/自绘键盘、播放模式（关闭/单曲/列表/随机）、定时播放、后台音频与 WAV 缓存',
      '视频：MP4 暂不支持视频画面，改为播放音频轨并显示提示；H.265/HEVC 不再尝试软解视频',
      '界面：圆形安全区适配、隐私页首启同意与右滑退出/返回、主界面三屏导航点、关于/日志/FAQ/更新历史页面',
      '稳定性：修复 100MB 上传主线程阻塞、HEVC 视频解码卡顿、隐私页表冠滚动、表格与弹窗超出圆形等问题'
    ]
  }
];

const CHANGES_EN_V1: ChangeItem[] = [
  {
    title: 'v1.0.0 (2026.12.27)',
    details: [
      'Files: file/folder lists on main and left screens, create, rename, move, move-into, delete (folders require double confirmation)',
      'LAN transfer: browser upload/download, raw streaming upload for large 100MB+ files, automatic port selection',
      'Documents: text view/edit/save/revert, image view, hex view; fixed crash when reverting an empty file',
      'Audio: native DSP decoding, equalizer editor/combined curve/custom keypad, play modes (off/single/list/shuffle), timer, background audio and WAV cache',
      'Video: MP4 video frames are not supported yet; plays the audio track with an on-screen note. HEVC/H.265 software video decoding removed',
      'UI: circular safe-area layout, first-run privacy consent and right-swipe exit/back, three-screen navigation dots, About/Log/FAQ/Changelog pages',
      'Stability: fixed 100MB upload blocking the main thread, HEVC decode stalls, privacy crown scrolling, and overflow beyond circular screens'
    ]
  }
];

export function getChanges(lang: string): ChangeItem[] {
  return lang === 'en' ? CHANGES_EN_V1 : CHANGES_ZH_V1;
}

const PRIVACY_ZH: PrivacySection[] = [
  {
    title: '概述',
    body: 'mbcdocs 记忆文档（以下简称“本应用”）是一款运行于 HarmonyOS 智能手表的本地文件管理与局域网传输工具。我们非常重视你的个人信息保护。'
  },
  {
    title: '核心结论',
    body: '本应用不收集、不上传、不共享你的任何个人信息，也不接入任何第三方统计、广告或推送 SDK。'
  },
  {
    title: '信息的收集',
    body: '本应用不收集设备识别码、手机号、位置、通讯录、相册、麦克风、摄像头等信息，不收集使用行为或崩溃统计，也没有账号体系。'
  },
  {
    title: '数据的存储与处理',
    body: '你通过局域网传输、查看或编辑的文件仅保存在本应用的手表私有沙箱目录内，不会上传到任何服务器或云端；卸载本应用会删除该目录下的全部文件。'
  },
  {
    title: '网络的使用',
    body: '本应用仅在手表的局域网 Wi-Fi 内监听本地端口（55555–55559），供同一局域网内的设备通过浏览器访问以上传文件；不通过公共互联网传输数据，也不会主动向外部服务器发起请求。'
  },
  {
    title: '权限说明',
    body: 'INTERNET：用于在局域网内监听本地端口，接收同一局域网设备上传的文件。\nGET_WIFI_INFO：用于获取当前局域网 IP 地址并显示给用户。\nGET_NETWORK_INFO：用于判断网络是否连接，提示用户先连接 Wi-Fi。\n以上权限仅用于上述本地功能。'
  },
  {
    title: '第三方共享',
    body: '本应用不向任何第三方提供、共享、转让或公开披露你的信息。'
  },
  {
    title: '未成年人保护',
    body: '本应用不收集任何个人信息。未成年人可在监护人指导下使用。'
  },
  {
    title: '你的权利',
    body: '你可以随时卸载本应用以终止使用并删除本地数据。'
  },
  {
    title: '联系我们',
    body: '如有疑问、意见或权利行使需求，可通过 QQ 交流群 287438303 或源代码仓库 https://github.com/laman29/mbcdocs 联系我们。'
  }
];

const PRIVACY_EN: PrivacySection[] = [
  {
    title: 'Overview',
    body: 'mbcdocs is a local file manager and LAN transfer tool for HarmonyOS smartwatches. We take your privacy seriously.'
  },
  {
    title: 'Core statement',
    body: 'This app does not collect, upload, or share any of your personal information, and does not use any third-party analytics, advertising, or push SDKs.'
  },
  {
    title: 'Information we do not collect',
    body: 'We do not collect device identifiers, phone numbers, location, contacts, photos, microphone or camera data, usage or crash statistics. There is no account system.'
  },
  {
    title: 'Data storage and processing',
    body: 'Files you transfer, view, or edit stay in the app\'s private sandbox directory on your watch. They are never uploaded to any server or cloud. Uninstalling the app deletes all files in that directory.'
  },
  {
    title: 'Network use',
    body: 'The app listens only on local ports (55555–55559) over Wi-Fi so devices on the same LAN can access it through a browser to upload files. It does not send data over the public internet or make outbound requests to external servers.'
  },
  {
    title: 'Permissions',
    body: 'INTERNET: listen on local ports and receive files uploaded by devices on the same LAN.\nGET_WIFI_INFO: read the current LAN IP address and show it to the user.\nGET_NETWORK_INFO: check network connectivity and prompt the user to connect to Wi-Fi.\nThese permissions are used only for the local features above.'
  },
  {
    title: 'Third-party sharing',
    body: 'We do not provide, share, transfer, or publicly disclose your information to any third party.'
  },
  {
    title: 'Minors',
    body: 'This app does not collect personal information. Minors should use it under the guidance of a guardian.'
  },
  {
    title: 'Your rights',
    body: 'You can uninstall the app at any time to stop using it and delete local data.'
  },
  {
    title: 'Contact us',
    body: 'For questions, feedback, or exercising your rights, join our QQ group 287438303 or open an issue at https://github.com/laman29/mbcdocs.'
  }
];

export function getPrivacySections(lang: string): PrivacySection[] {
  return lang === 'en' ? PRIVACY_EN : PRIVACY_ZH;
}
