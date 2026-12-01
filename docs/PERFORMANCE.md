# 玻璃滚动性能与日期布局

日程卡片信息开关位于「个人姓名」下、「主题颜色」上。日程页年月标题缩小，范围导航行压至36逻辑像素；星期和月日合并一行，日期列标题高30逻辑像素，保留字体缩放与日期定位交互。

## 渲染调整

- 滚动容器内的玻璃通过手势识别器判断点按后再响应按压，不在每次手指移动时重建整块玻璃；装饰性面板不跟随触摸更新。鼠标反光、点按果冻和 dock 到位回弹保留。
- 时间轴卡片、清单、跨天横条分别建立共享模糊组，只让互不重叠的原生模糊卡片共享背景输入。浮层、嵌套父卡片和运行时光学 shader 不合组，避免相互污染。
- 壁纸增加独立重绘边界；壁纸、页面壳和玻璃只订阅设置对象，日期或任务变化不再额外触发这些组件的全局设置重建。

Flutter 的 [BackdropFilter 文档](https://api.flutter.dev/flutter/widgets/BackdropFilter-class.html)说明，相同配置及输入键可合并模糊处理，重叠滤镜应使用不同输入；[性能建议](https://docs.flutter.dev/perf/best-practices)说明了减少重建与昂贵离屏绘制的原因。此实现只在明确分组的滚动内容中采用该机制，没有将全页面所有玻璃放入同一组。

## 验证记录

固定 Android 平台语义、Impeller 渲染的四卡片列表，在30帧等量拖动中：

|指标|优化前（构建19）|优化后|
|---|---:|---:|
|GlassBackdrop 重建次数|40|0|
|已构建原生滤镜数|3|3|
|独立背景滤镜输入|3|0|
|共享背景输入|0|1|
|可合并后的模糊处理组数|3|1|

这组数据衡量固定场景的重建与渲染分组，不是手机 FPS。当前没有连接 Android 设备，尚未测量 vivo X300 Pro 的实际帧时与掉帧率。安装包应继续使用 release 模式在手机上验证上下滚动、横向滚动、连续切换日期及液态玻璃开关；使用 DevTools 或系统帧统计记录 UI/raster 帧时。

`flutter test --no-pub` 包含滚动无额外玻璃重建及共享输入的回归；`flutter test --no-pub --enable-impeller tools/glass_performance_test.dart` 另存对照指标到 `.packaging/glass-performance-current.json`。边角暗块、裁剪不变黑与中性色不偏绿的像素回归见 `test/glass_scroll_regression_test.dart`，需同时在普通测试和 Impeller 下运行。
