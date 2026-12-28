import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Hero Header bo cong 28dp với sắc xanh rêu trầm chuyển sắc — điểm neo thị giác cho cả 5 màn hình
class CurvedHeroHeader extends StatelessWidget {
  final Widget child;
  final double bottomPadding;

  const CurvedHeroHeader({
    super.key,
    required this.child,
    this.bottomPadding = 56,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.mossDark, AppColors.mossMid],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, 12, 18, bottomPadding),
          child: child,
        ),
      ),
    );
  }
}
