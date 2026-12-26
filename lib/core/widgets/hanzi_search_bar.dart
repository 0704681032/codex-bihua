import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class HanziSearchBar extends StatelessWidget {
  const HanziSearchBar({
    super.key,
    required this.controller,
    this.hintText = '请输入 1 ~ 20 个汉字进行查询',
    this.onSubmitted,
    this.onSearchTap,
    this.onCameraTap,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onSearchTap;
  final VoidCallback? onCameraTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFF4DCDC),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFDBB9B9), width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 72,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: <Widget>[
              // 纯图标按钮没有可读文字，靠 tooltip 给读屏和长按一个名字。
              Tooltip(
                message: '查询',
                child: InkWell(
                  onTap: onSearchTap,
                  borderRadius: BorderRadius.circular(20),
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(Icons.search_rounded, color: AppPalette.primaryBrown, size: 38),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: controller,
                  textInputAction: TextInputAction.search,
                  onSubmitted: onSubmitted,
                  cursorColor: AppPalette.primaryBrown,
                  style: const TextStyle(
                    fontSize: 22,
                    color: AppPalette.primaryBrownDark,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: hintText,
                    hintStyle: const TextStyle(
                      fontSize: 22,
                      color: AppPalette.primaryBrown,
                    ),
                  ),
                ),
              ),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) {
                  if (value.text.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  return Tooltip(
                    message: '清空',
                    child: InkWell(
                      onTap: controller.clear,
                      borderRadius: BorderRadius.circular(18),
                      child: const Padding(
                        padding: EdgeInsets.all(6),
                        child: Icon(
                          Icons.close_rounded,
                          color: AppPalette.primaryBrown,
                          size: 24,
                        ),
                      ),
                    ),
                  );
                },
              ),
              Tooltip(
                message: '拍照识字',
                child: InkWell(
                  onTap: onCameraTap,
                  borderRadius: BorderRadius.circular(20),
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(Icons.photo_camera_rounded, color: Color(0xFFEF9A00), size: 40),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
