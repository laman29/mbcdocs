# 边缘测试实机执行记录

- 日期：2026-12-25
- 设备：HUAWEI WATCH 5（`192.168.2.130:41365`）
- 版本：`v1.0.0`（版本流水号 `26122401`）
- 测试工具：`devecocli ui`（layout/click/longclick/swipe/press_key/cleartext/text/screenshot）、hdc
- 说明：本轮仅执行边缘组；未执行的案例在文末列出，未对用户原有文件做破坏性操作。测试过程中创建的 `_et_empty.txt` 和 `_et_del` 文件夹已清理。

## 已执行

| 编号 | 结果 | 实测记录 / 证据 |
|---|---|---|
| EDG-02 | 部分通过 | 主界面底部 `SwiperIndicator` 正常显示（layout 节点及截图）；EQ 列表顶部仅显示 `dsp_delay`，实测 `dsp_delay 164` 且不再显示标题/长按提示；自绘键盘按钮改为 `←`、`C`、`×`、`√`，16 个键位于 x=84..382、y=105..405，在圆形安全区内；数字 `0.7` 位于顶部居中区域；Viewer 头部按钮与文本区宽度收缩到 60% 安全宽度（x≈93..373）。Privacy 右端退出按钮未进入实测（导航误入 Mbc 页面）。 |
| EDG-03 | 失败后修复，复测通过 | 首次实测：打开新建空文件 `_et_empty.txt` → 编辑 → Revert → 确认，弹出 `Cannot read property byteLength of undefined` 错误弹窗（`TextEncoder.encodeInto('')` 返回 undefined，原代码访问 `data.byteLength`）。已修复 `Viewer.writeText` 对空编码结果判空后重新构建安装；再次执行同一流程，编辑页正常返回且无错误弹窗，文件仍为空。 |
| EDG-07 | 通过（空文件夹） | 新建文件夹 `_et_del`，长按显示 `Delete`；第一次确认：`Cancel` 左、`OK` 右；点 `OK` 后第二次确认按钮位置对调为 `OK` 左、`Cancel` 右；取消第二次确认后文件夹仍存在；重新执行并依次确认两次后文件夹被删除。非空递归删除未在本次夹具中验证。 |
| EDG-10 | 部分通过 | 打开均衡器滤波器编辑页，点击 Q 字段进入参数滑块面板，再点击数值打开自绘键盘；确认键盘按钮显示短符号且无截断；数值确认/超界规范化未在本次逐项覆盖。 |
| EDG-11 | 部分通过 | 音频 `Music/1220.m4a` 播放时打开均衡器，顶部显示 `dsp_delay 164`；播放界面 Loop/Timer 按钮均可见；dsp_delay 未恒等于 buffer。buffer=32/2048/4096、暂停/跳转清空、曲末排空未在本次逐一执行。 |
| EDG-17 | 部分通过 | 主界面三屏外层 `Swiper` 显示 `SwiperIndicator`（[161,402,305,466]），底部导航点可见；长文件名省略显示正常。默认项/空目录/快速切页边界未在本次全部覆盖。 |

## 本轮发现并修复的问题

- **EDG-03 空文件回档崩溃**：`entry/src/main/ets/pages/Viewer.ets` 的 `writeText` 在内容为空时，`TextEncoder().encodeInto('')` 返回 `undefined`，访问 `data.byteLength` 触发异常。已改为先判断 `data !== undefined && data !== null && data.byteLength > 0` 再写入，并重新构建安装验证。

## 未执行 / 待补测

- EDG-01 隐私退出（未完成导航进入 Privacy 页）
- EDG-04 大文本/二进制/Unicode 夹具
- EDG-05 脏数据返回拦截与保存/回档组合
- EDG-06 名称冲突与非法名
- EDG-08 移动边界状态机
- EDG-09 上传边界（80MB/断线/端口占用/ANR）
- EDG-12 DSP 缓存 >200MB/1GiB 清理
- EDG-13 播放模式边界与随机权重
- EDG-14 定时器边界与 0h0m
- EDG-15 后台长时任务/AVSession/熄屏保活
- EDG-16 文档 crown 滚动与图片缩放/编辑光标
- EDG-18 语言切换全页面文案
- EDG-19 退出与持久化
- EDG-20 错误/日志降级
