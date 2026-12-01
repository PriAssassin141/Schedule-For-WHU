import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:class_manager/state/app_state.dart';
import 'package:class_manager/theme/palette.dart';
import 'package:class_manager/theme/lens_material.dart';
import 'package:class_manager/widgets/app_background.dart';
import 'package:class_manager/widgets/glass.dart';
import 'package:class_manager/widgets/glass_dialog.dart';

/// 个性化页：完整复刻图二的设置项。
class PersonalizationScreen extends StatelessWidget {
  const PersonalizationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final settings = state.settings;
    final theme = themeColorOf(settings);
    final cards = settings.cardDisplay;
    final material = LensMaterial.identify(
      settings.refraction,
      settings.cardBlur,
      settings.dispersion,
    );

    return BackgroundedScaffold(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          // ---- 标题栏 ----
          Row(
            children: [
              GlassIconButton(
                icon: Icons.arrow_back_ios_new_rounded,
                size: 34,
                onTap: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 12),
              const Text(
                '个性化',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // ---- 个人姓名 ----
          _SectionTitle('个人姓名'),
          const SizedBox(height: 10),
          _NameCard(state: state),
          const SizedBox(height: 18),

          // ---- 日程卡片信息 ----
          _SectionTitle('日程卡片信息'),
          const SizedBox(height: 6),
          const Text(
            '用于待办和课程＋待办视图；空间不足时优先显示名称与时间，点开卡片查看完整详情',
            style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.5),
          ),
          const SizedBox(height: 10),
          LiquidGlass(
            key: const ValueKey('card_info_settings'),
            radius: BorderRadius.circular(22),
            padding: const EdgeInsets.symmetric(vertical: 6),
            tintAlphaOverride: 0.12,
            child: Column(
              children: [
                GlassSwitchRow(
                  key: const ValueKey('card_display_time'),
                  title: '起止时间',
                  value: cards.showTime,
                  onChanged: (v) => state.updateSettings(
                    settings.copyWith(cardDisplay: cards.copyWith(showTime: v)),
                  ),
                ),
                GlassSwitchRow(
                  key: const ValueKey('card_display_location'),
                  title: '地点',
                  value: cards.showLocation,
                  showDivider: true,
                  onChanged: (v) => state.updateSettings(
                    settings.copyWith(
                      cardDisplay: cards.copyWith(showLocation: v),
                    ),
                  ),
                ),
                GlassSwitchRow(
                  key: const ValueKey('card_display_teacher'),
                  title: '授课老师',
                  subtitle: '仅在课程填写了老师时显示',
                  value: cards.showTeacher,
                  showDivider: true,
                  onChanged: (v) => state.updateSettings(
                    settings.copyWith(
                      cardDisplay: cards.copyWith(showTeacher: v),
                    ),
                  ),
                ),
                GlassSwitchRow(
                  key: const ValueKey('card_display_category'),
                  title: '类型标签',
                  subtitle: '如课程、学习、工作及自定义类型',
                  value: cards.showCategory,
                  showDivider: true,
                  onChanged: (v) => state.updateSettings(
                    settings.copyWith(
                      cardDisplay: cards.copyWith(showCategory: v),
                    ),
                  ),
                ),
                GlassSwitchRow(
                  key: const ValueKey('card_display_duration'),
                  title: '持续时长',
                  value: cards.showDuration,
                  showDivider: true,
                  onChanged: (v) => state.updateSettings(
                    settings.copyWith(
                      cardDisplay: cards.copyWith(showDuration: v),
                    ),
                  ),
                ),
                GlassSwitchRow(
                  key: const ValueKey('card_display_description'),
                  title: '描述备注',
                  value: cards.showDescription,
                  showDivider: true,
                  onChanged: (v) => state.updateSettings(
                    settings.copyWith(
                      cardDisplay: cards.copyWith(showDescription: v),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // ---- 主题颜色 ----
          _SectionTitle('主题颜色'),
          const SizedBox(height: 10),
          LiquidGlass(
            radius: BorderRadius.circular(18),
            tintAlphaOverride: 0.18,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < kThemeColors.length; i++)
                  GestureDetector(
                    onTap: () => state.updateSettings(
                      settings.copyWith(themeColorIndex: i),
                    ),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: kThemeColors[i],
                        shape: BoxShape.circle,
                        border: settings.themeColorIndex == i
                            ? Border.all(color: Colors.white, width: 2.5)
                            : Border.all(
                                color: Colors.white.withValues(alpha: 0.25),
                              ),
                      ),
                      child: settings.themeColorIndex == i
                          ? const Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                              size: 17,
                            )
                          : null,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // ---- 玻璃效果大卡片：一行一项，细线分隔 ----
          LiquidGlass(
            radius: BorderRadius.circular(22),
            padding: const EdgeInsets.symmetric(vertical: 6),
            tintAlphaOverride: 0.12,
            child: Column(
              children: [
                GlassSwitchRow(
                  title: '显示网格',
                  subtitle: '关闭后课表背景的白色网格消失',
                  value: settings.showGrid,
                  onChanged: (v) =>
                      state.updateSettings(settings.copyWith(showGrid: v)),
                ),
                GlassSliderRow(
                  title: '背景模糊',
                  value: settings.backgroundBlur,
                  min: 0,
                  max: 1,
                  label: (v) => (v * 100).round().toString(),
                  onChanged: (v) => state.updateSettings(
                    settings.copyWith(backgroundBlur: v),
                  ),
                  showDivider: true,
                ),
                GlassSliderRow(
                  title: '卡片透明',
                  value: settings.cardTransparency,
                  min: 0,
                  max: 1,
                  label: (v) => (v * 100).round().toString(),
                  onChanged: (v) => state.updateSettings(
                    settings.copyWith(cardTransparency: v),
                  ),
                  showDivider: true,
                ),
                GlassSliderRow(
                  title: '卡片背景模糊',
                  value: settings.cardBlur,
                  min: 0,
                  max: 1,
                  label: (v) => (v * 100).round().toString(),
                  onChanged: (v) =>
                      state.updateSettings(settings.copyWith(cardBlur: v)),
                  showDivider: true,
                ),
                GlassSwitchRow(
                  title: '液态玻璃',
                  subtitle: '性能要求较高，可能导致卡顿',
                  value: settings.liquidGlass,
                  onChanged: (v) =>
                      state.updateSettings(settings.copyWith(liquidGlass: v)),
                  showDivider: true,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '玻璃材质',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      GlassSelect<String>(
                        key: const ValueKey('lens_material'),
                        title: 'Lens 玻璃材质',
                        value: material,
                        options: {
                          for (final preset in LensMaterial.presets.entries)
                            preset.key: preset.value.name,
                          if (material == 'custom') 'custom': '自定义',
                        },
                        onChanged: (value) {
                          final preset = LensMaterial.presets[value];
                          if (preset == null) return;
                          state.updateSettings(
                            settings.copyWith(
                              refraction: preset.refraction,
                              cardBlur: preset.blur,
                              dispersion: preset.dispersion,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                GlassSwitchRow(
                  title: '果冻效果',
                  subtitle: '按压时弹性回弹',
                  value: settings.jellyEffect,
                  onChanged: (v) =>
                      state.updateSettings(settings.copyWith(jellyEffect: v)),
                  showDivider: true,
                ),
                GlassSliderRow(
                  title: '饱和度',
                  value: settings.saturation,
                  min: 0,
                  max: 2,
                  label: (v) => v.toStringAsFixed(1),
                  onChanged: (v) =>
                      state.updateSettings(settings.copyWith(saturation: v)),
                  showDivider: true,
                ),
                GlassSliderRow(
                  title: '折射',
                  value: settings.refraction,
                  min: 0,
                  max: 1,
                  label: (v) => (v * 100).round().toString(),
                  onChanged: (v) =>
                      state.updateSettings(settings.copyWith(refraction: v)),
                  showDivider: true,
                ),
                GlassSliderRow(
                  title: '色散',
                  value: settings.dispersion,
                  min: 0,
                  max: 1,
                  label: (v) => (v * 100).round().toString(),
                  onChanged: (v) =>
                      state.updateSettings(settings.copyWith(dispersion: v)),
                  showDivider: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // ---- 背景图片 ----
          _SectionTitle('背景图片'),
          const SizedBox(height: 10),
          LiquidGlass(
            radius: BorderRadius.circular(18),
            tintAlphaOverride: 0.18,
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Row(
              children: [
                // 缩略图
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(12),
                    image:
                        settings.wallpaperPath != null &&
                            File(settings.wallpaperPath!).existsSync()
                        ? DecorationImage(
                            image: FileImage(File(settings.wallpaperPath!)),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child: settings.wallpaperPath == null
                      ? Icon(
                          Icons.image_rounded,
                          color: Colors.white.withValues(alpha: 0.6),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        settings.wallpaperPath == null ? '更改课表壁纸' : '已导入壁纸',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '从手机相册中选择壁纸',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.55),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => _pickWallpaper(context),
                  child: Text(
                    '选择图片',
                    style: TextStyle(color: theme, fontWeight: FontWeight.w800),
                  ),
                ),
                if (settings.wallpaperPath != null)
                  IconButton(
                    onPressed: () => state.updateSettings(
                      settings.copyWith(clearWallpaper: true),
                    ),
                    icon: Icon(
                      Icons.restart_alt_rounded,
                      color: Colors.white.withValues(alpha: 0.7),
                      size: 20,
                    ),
                    tooltip: '恢复默认',
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              '所有设置即时生效并保存在本地',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.45),
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickWallpaper(BuildContext context) async {
    final state = context.read<AppState>();
    final f = await FilePicker.pickFile(type: FileType.image);
    if (f == null) return;
    Uint8List? bytes;
    try {
      bytes = await f.readAsBytes();
    } catch (_) {
      if (f.path != null) {
        try {
          bytes = await File(f.path!).readAsBytes();
        } catch (_) {}
      }
    }
    if (bytes == null) return;
    try {
      final path = await state.importWallpaper(bytes, f.name);
      await state.updateSettings(state.settings.copyWith(wallpaperPath: path));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('壁纸已导入'),
            duration: Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('导入失败：$e')));
      }
    }
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.8),
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// 个人姓名输入卡片（用于「我的」页问候语）。
class _NameCard extends StatefulWidget {
  final AppState state;
  const _NameCard({required this.state});

  @override
  State<_NameCard> createState() => _NameCardState();
}

class _NameCardState extends State<_NameCard> {
  late final TextEditingController _ctl;

  @override
  void initState() {
    super.initState();
    _ctl = TextEditingController(text: widget.state.settings.userName);
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = themeColorOf(widget.state.settings);
    return LiquidGlass(
      radius: BorderRadius.circular(18),
      tintAlphaOverride: 0.18,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Icon(Icons.person_outline_rounded, size: 18, color: theme),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _ctl,
              style: const TextStyle(color: Colors.white, fontSize: 14.5),
              cursorColor: Colors.white,
              decoration: InputDecoration(
                hintText: '输入名字，用于「我的」页问候语',
                hintStyle: TextStyle(
                  color: Colors.white.withValues(alpha: 0.4),
                  fontSize: 13,
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onChanged: (v) => widget.state.updateSettings(
                widget.state.settings.copyWith(userName: v),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
