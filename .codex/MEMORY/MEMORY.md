# 项目记忆索引

## 已确认决策

- [已确认的验收方式选择](决策点.md)：大型改造后的 App 启动与验证方式、适用范围及原因。

## 当前状态（2026-12-28）

macOS 深色 UI、排版模式联动动画、预览右键保存、图片统一命名及成功提示的“打开位置”已落地。最新完整测试 103 项通过，正式 Debug 构建成功并已启动；Finder 定位由用户手动验收确认通过，自动化没有完成该跳转步骤。原尺寸保存、暂停保持及菜单关闭此前已完成样例验收。沙盒保持开启，没有修改依赖。原有文件选择按钮仍待单独处理；完整过渡录像、Profile 性能与 Release 运行未验收。

- [最新：预览右键保存、原尺寸导出及真实运行验证](../Wiki/analyses/preview-export.md)

- [最新现场确认：空格异常在重新打开 App 后恢复](事实.md)，触发源尚未定位。

- [最新：排版模式联动动画、验证边界及原调试连接退出说明](../Wiki/analyses/layout-mode-motion.md)

- [改造范围、设计决策和业务边界](../Wiki/analyses/macos-ui-modernization.md#2-项目结构与不可改动边界)
- [当前测试和真实运行验证](../Wiki/analyses/macos-ui-modernization.md#5-验证结果)
- [未完成事项与复现方式](../Wiki/analyses/macos-ui-modernization.md#7-当前限制与未验证项)
- [上一轮：列表渐变边界、完整分隔线及纯图标排版](../Wiki/analyses/macos-ui-modernization.md#10-本轮标注修订2026-12-25)
- [上一轮：动态上下遮罩、进度轨道对齐及等尺寸无内缝色块](../Wiki/analyses/macos-ui-modernization.md#11-滚动边界与控件几何修订)
- [上一轮：16 高度短遮罩、卡片留白及单项提示措辞](../Wiki/analyses/macos-ui-modernization.md#12-短遮罩与素材卡片内边距修订)
- [上一轮：标题行打开入口、参数区帧数与第二行选中勾](../Wiki/analyses/macos-ui-modernization.md#13-文件入口总帧数与选中勾的位置修订)
- [上一轮：满尺寸色块、前景选中描边与标题按钮玻璃底](../Wiki/analyses/macos-ui-modernization.md#14-满尺寸色块前景描边及打开按钮玻璃背景)
- [上一轮：背景颜色改为折叠式下拉选择器](../Wiki/analyses/macos-ui-modernization.md#15-背景颜色改为折叠式下拉选择器)
- [上一轮：背景选择器保持固定灰色边框](../Wiki/analyses/macos-ui-modernization.md#16-背景选择器保持固定灰色边框)
- [最近修订：选色后空格冲突修复与滚动回归；滚动故障仍待具体输入方式复现](../Wiki/analyses/macos-ui-modernization.md#17-选色后空格冲突修复与滚动输入回归)
- [真实截图](../Resources/ui-review-2026-12-25/)

详细信息只维护在上述报告中，此处保留当前摘要和入口。
