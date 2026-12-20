const ZH: Record<string, string> = {
  'app_name': 'mbcdocs 记忆文档',
  'ok': '确定',
  'cancel': '取消',
  'back': '返回',
  'confirm': '确定',
  'delete': '删除',
  'rename': '重命名',
  'edit': '编辑',
  'save': '保存',
  'revert': '回档',
  'saved': '已保存',
  'close': '关闭',
  'clear': '清空',
  'refresh': '刷新',
  'open': '打开',
  'download': '下载',
  'error_title': '出错',
  'got_it': '知道了',
  'info_title': '提示',
  'home_root': '主文件夹/',
  'status_idle': '未启动',
  'status_none': '暂无任务',
  'status_uploaded': '成功上传{0}个文件',
  'status_remaining': '剩余{0}MiB，{1}',
  'status_eta': '还需{0}秒',
  'status_transferring': '传输中',
  'dir_summary': '{0} 个子文件夹 · {1} 个子文件',
  'parent_dir': '上一级',
  'folder': '文件夹',
  'no_subdirs': '暂无子文件夹',
  'no_files': '当前文件夹没有文件',
  'file_list_footer': '这里列出了该目录的所有文件',
  'dir_list_footer': '这里列出了该目录的所有文件夹',
  'connect_wifi': '请先连接wifi',
  'start_transfer': '启动传输',
  'stop_transfer': '停止传输',
  'about': '关于',
  'ports_busy': '端口 55555-55559 都被占用，传输未启动。',
  'stop_confirm_msg': '确认停止吗？',
  'rename_invalid': '文件名不能为空，且不能包含 /',
  'file_exists': '文件已存在',
  'overwrite_confirm': '{0} 已存在，是否覆盖？',
  'delete_confirm_msg': '确定删除 {0} 吗？删除后不可恢复。',
  'delete_file': '删除文件',
  'revert_confirm': '确定放弃当前修改，回到进入编辑时的内容吗？',
  'truncated_hint': '仅显示前 {0} 字节',
  'read_failed': '读取失败',
  'no_params': '没有参数',
  'faq_title': '常见问题',
  'log_title': '日志',
  'changelog_title': '更新历史',
  'mbc_title': '记忆B细胞',
  'privacy_title': '隐私政策',
  'language_title': '语言',
  'version_label': '版本',
  'qq_label': 'QQ 交流群',
  'license_label': '开放源代码许可',
  'license_value': 'MIT License',
  'repo_label': '源代码仓库',
  'created_label': '项目成立时间',
  'app_version': 'v0-261220',
  'lang_follow': '跟随系统',
  'lang_zh': '简体中文',
  'lang_en': 'English',
  'no_logs': '暂无日志',
  'privacy_dialog_title': '隐私政策提示',
  'privacy_dialog_body': '欢迎使用 mbcdocs 记忆文档！请在使用前仔细阅读并同意《隐私政策》。\n\n本应用不收集、不上传你的个人信息；你查看和编辑的文件仅保存在手表本地；网络仅用于同一 Wi-Fi 下的局域网传输。',
  'privacy_view_full': '查看完整《隐私政策》',
  'privacy_agree': '同意并继续',
  'privacy_disagree': '不同意并退出',
  'privacy_agree_button': '我同意上述隐私政策',
  'privacy_revoke_button': '撤销同意并退出软件',
  'privacy_first_run_intro': '使用本应用前，需要仔细阅读并同意以下隐私政策。',
  'privacy_effective': '生效日期：2026-12-20 · 版本：v0-261220',
  'new_folder': '新建文件夹',
  'new_file': '新建文件',
  'create': '创建',
  'name_invalid': '名称不能为空，且不能包含 /',
  'folder_exists': '文件夹已存在',
  'file_exists_overwrite_empty': '{0} 已存在，是否覆盖为空文件？',
  'default_new_folder': '新建文件夹',
  'default_new_file': '未命名.txt'
};

const EN: Record<string, string> = {
  'app_name': 'mbcdocs 记忆文档',
  'ok': 'OK',
  'cancel': 'Cancel',
  'back': 'Back',
  'confirm': 'OK',
  'delete': 'Delete',
  'rename': 'Rename',
  'edit': 'Edit',
  'save': 'Save',
  'revert': 'Revert',
  'saved': 'Saved',
  'close': 'Close',
  'clear': 'Clear',
  'refresh': 'Refresh',
  'open': 'Open',
  'download': 'Download',
  'error_title': 'Error',
  'got_it': 'OK',
  'info_title': 'Notice',
  'home_root': 'Home/',
  'status_idle': 'Not running',
  'status_none': 'No tasks',
  'status_uploaded': 'Uploaded {0} file(s)',
  'status_remaining': 'Remaining {0} MiB, {1}',
  'status_eta': '{0}s left',
  'status_transferring': 'Transferring',
  'dir_summary': '{0} folders · {1} files',
  'parent_dir': 'Parent',
  'folder': 'Folder',
  'no_subdirs': 'No folders',
  'no_files': 'This folder is empty',
  'file_list_footer': 'All files in this directory are listed here',
  'dir_list_footer': 'All folders in this directory are listed here',
  'connect_wifi': 'Connect Wi-Fi first',
  'start_transfer': 'Start transfer',
  'stop_transfer': 'Stop transfer',
  'about': 'About',
  'ports_busy': 'Ports 55555–55559 are in use. Transfer not started.',
  'stop_confirm_msg': 'Stop transfer?',
  'rename_invalid': 'Name cannot be empty or contain /',
  'file_exists': 'File already exists',
  'overwrite_confirm': '{0} already exists. Overwrite?',
  'delete_confirm_msg': 'Delete {0}? This cannot be undone.',
  'delete_file': 'Delete file',
  'revert_confirm': 'Discard current changes and restore the content from when editing began?',
  'truncated_hint': 'Showing first {0} bytes',
  'read_failed': 'Failed to read',
  'no_params': 'Missing parameters',
  'faq_title': 'FAQ',
  'log_title': 'Log',
  'changelog_title': 'Changelog',
  'mbc_title': 'Memory B Cells',
  'privacy_title': 'Privacy Policy',
  'language_title': 'Language',
  'version_label': 'Version',
  'qq_label': 'QQ Group',
  'license_label': 'Open Source License',
  'license_value': 'MIT License',
  'repo_label': 'Source Repository',
  'created_label': 'Created',
  'app_version': 'v0-261220',
  'lang_follow': 'Follow system',
  'lang_zh': '简体中文',
  'lang_en': 'English',
  'no_logs': 'No logs',
  'privacy_dialog_title': 'Privacy Policy',
  'privacy_dialog_body': 'Welcome to mbcdocs! Please read and agree to the Privacy Policy before continuing.\n\nThis app does not collect or upload your personal information. Files you view or edit stay on your watch, and the network is used only for local transfers on the same Wi-Fi network.',
  'privacy_view_full': 'View full Privacy Policy',
  'privacy_agree': 'Agree and continue',
  'privacy_disagree': 'Disagree and exit',
  'privacy_agree_button': 'Agree to Privacy Policy',
  'privacy_revoke_button': 'Revoke consent & exit',
  'privacy_first_run_intro': 'Before using this app, you need to read carefully and agree to the Privacy Policy below.',
  'privacy_effective': 'Effective: 2026-12-20 · Version: v0-261220',
  'new_folder': 'New folder',
  'new_file': 'New file',
  'create': 'Create',
  'name_invalid': 'Name cannot be empty or contain /',
  'folder_exists': 'Folder already exists',
  'file_exists_overwrite_empty': '{0} already exists. Overwrite with an empty file?',
  'default_new_folder': 'New folder',
  'default_new_file': 'Untitled.txt'
};

let currentLanguage: string = 'zh';

export function normalizeLang(lang: string): string {
  const low = lang.toLowerCase();
  if (low.startsWith('zh')) {
    return 'zh';
  }
  return 'en';
}

export function setCurrentLang(lang: string): void {
  currentLanguage = normalizeLang(lang);
}

export function getCurrentLang(): string {
  return currentLanguage;
}

export function tr(lang: string, key: string): string {
  const map: Record<string, string> = lang === 'en' ? EN : ZH;
  const v: string | undefined = map[key];
  if (v === undefined) {
    return key;
  }
  return v;
}

export function tr1(lang: string, key: string, arg: string): string {
  return tr(lang, key).split('{0}').join(arg);
}

export function tr2(lang: string, key: string, a: string, b: string): string {
  return tr(lang, key).split('{0}').join(a).split('{1}').join(b);
}
