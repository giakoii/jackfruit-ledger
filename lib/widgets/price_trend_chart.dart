import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/ledger_calculator.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

/// Biểu đồ đường biến động giá mít vẽ hoàn toàn bằng CustomPainter thuần (YAGNI & KISS)
class PriceTrendChart extends StatelessWidget {
  final PriceChartData data;
  final Color lineColor;

  const PriceTrendChart({
    super.key,
    required this.data,
    this.lineColor = AppColors.mossDark,
  });

  @override
  Widget build(BuildContext context) {
    if (data.points.isEmpty) {
      return Container(
        height: 190,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.creamBg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Text(
          'Chưa có dữ liệu giá cho loại mít này',
          style: TextStyle(
            fontSize: 16,
            color: AppColors.mutedInk,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _PeakPill(
              label: 'Cao nhất: ${AppFormatters.formatShortPrice(data.highPrice)}',
              bg: AppColors.emeraldBg,
              fg: AppColors.emerald,
            ),
            const SizedBox(width: 10),
            _PeakPill(
              label: 'Thấp nhất: ${AppFormatters.formatShortPrice(data.lowPrice)}',
              bg: AppColors.terracottaBg,
              fg: AppColors.terracotta,
            ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 210,
          width: double.infinity,
          child: CustomPaint(
            painter: _PriceLinePainter(
              points: data.points,
              lineColor: lineColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _PeakPill extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;

  const _PeakPill({
    required this.label,
    required this.bg,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: fg,
          fontFeatures: AppTheme.tabularNums,
        ),
      ),
    );
  }
}

class _PriceLinePainter extends CustomPainter {
  final List<PriceRoundPoint> points;
  final Color lineColor;

  _PriceLinePainter({
    required this.points,
    required this.lineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double padLeft = 16;
    const double padRight = 16;
    const double padTop = 34;
    const double padBottom = 34;

    final chartWidth = size.width - padLeft - padRight;
    final chartHeight = size.height - padTop - padBottom;
    if (chartWidth <= 0 || chartHeight <= 0) return;

    int minP = points.first.price;
    int maxP = points.first.price;
    for (final p in points) {
      if (p.price < minP) minP = p.price;
      if (p.price > maxP) maxP = p.price;
    }

    // Mở rộng biên trên/dưới một chút để đường giá không dính sát viền
    final span = math.max(maxP - minP, 2000);
    final displayMin = math.max(0, minP - (span * 0.2).round());
    final displayMax = maxP + (span * 0.2).round();
    final displayRange = math.max(displayMax - displayMin, 1);

    // 1. Vẽ 3 đường lưới ngang kem ấm
    final gridPaint = Paint()
      ..color = AppColors.dividerSoft
      ..strokeWidth = 1.0;

    for (int i = 0; i <= 3; i++) {
      final y = padTop + (chartHeight / 3) * i;
      canvas.drawLine(
        Offset(padLeft, y),
        Offset(size.width - padRight, y),
        gridPaint,
      );
    }

    // 2. Tính tọa độ từng điểm
    final offsets = <Offset>[];
    for (int i = 0; i < points.length; i++) {
      final dx = points.length == 1
          ? padLeft + chartWidth / 2
          : padLeft + (chartWidth / (points.length - 1)) * i;
      final ratio = (points[i].price - displayMin) / displayRange;
      final dy = padTop + chartHeight * (1.0 - ratio);
      offsets.add(Offset(dx, dy));
    }

    // 3. Vẽ vùng phủ bóng nhẹ dưới đường giá
    if (offsets.length >= 2) {
      final areaPath = Path()..moveTo(offsets.first.dx, padTop + chartHeight);
      for (final o in offsets) {
        areaPath.lineTo(o.dx, o.dy);
      }
      areaPath
        ..lineTo(offsets.last.dx, padTop + chartHeight)
        ..close();

      final areaPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withAlpha(56),
            lineColor.withAlpha(3),
          ],
        ).createShader(Rect.fromLTWH(padLeft, padTop, chartWidth, chartHeight));
      canvas.drawPath(areaPath, areaPaint);

      // 4. Vẽ đường cong mượt nối các điểm
      final linePath = Path()..moveTo(offsets.first.dx, offsets.first.dy);
      for (int i = 0; i < offsets.length - 1; i++) {
        final curr = offsets[i];
        final next = offsets[i + 1];
        final midX = (curr.dx + next.dx) / 2;
        linePath.cubicTo(midX, curr.dy, midX, next.dy, next.dx, next.dy);
      }
      final linePaint = Paint()
        ..color = lineColor
        ..strokeWidth = 3.2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(linePath, linePaint);
    }

    // 5. Vẽ chấm tròn, nhãn giá phía trên và nhãn giờ/ngày phía dưới
    final maxLabels = points.length <= 6 ? 1 : (points.length / 5).ceil();

    for (int i = 0; i < offsets.length; i++) {
      final o = offsets[i];
      final showLabel = i == 0 || i == offsets.length - 1 || (i % maxLabels == 0);

      // Viền trắng + nhân màu rêu
      canvas.drawCircle(o, 6.5, Paint()..color = AppColors.ivoryCard);
      canvas.drawCircle(o, 4.5, Paint()..color = lineColor);

      if (showLabel) {
        // Nhãn giá trên điểm
        final priceText = AppFormatters.formatShortPrice(points[i].price);
        final pricePainter = TextPainter(
          text: TextSpan(
            text: priceText,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: AppColors.charcoalInk,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        final pillW = pricePainter.width + 12;
        final pillH = pricePainter.height + 6;
        final pillLeft = (o.dx - pillW / 2).clamp(4.0, size.width - pillW - 4.0);
        final pillTop = (o.dy - pillH - 10).clamp(2.0, size.height - pillH - 36.0);

        final rrect = RRect.fromRectAndRadius(
          Rect.fromLTWH(pillLeft, pillTop, pillW, pillH),
          const Radius.circular(8),
        );
        canvas.drawRRect(rrect, Paint()..color = AppColors.creamTint);
        pricePainter.paint(canvas, Offset(pillLeft + 6, pillTop + 3));

        // Nhãn thời gian trục X
        final xPainter = TextPainter(
          text: TextSpan(
            text: points[i].label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.mutedInk,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        final xLeft = (o.dx - xPainter.width / 2)
            .clamp(2.0, size.width - xPainter.width - 2.0);
        xPainter.paint(canvas, Offset(xLeft, padTop + chartHeight + 10));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PriceLinePainter oldDelegate) {
    return !listEquals(oldDelegate.points, points) ||
        oldDelegate.lineColor != lineColor;
  }
}
