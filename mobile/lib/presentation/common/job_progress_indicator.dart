import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';

/// An Accepted → In Progress → Completed tracker, so both sides always know
/// where a job stands without understanding the backend state machine.
class JobProgressIndicator extends StatelessWidget {
  const JobProgressIndicator({super.key, this.status = 'ACCEPTED'});

  final String status;

  static const _steps = ['ACCEPTED', 'IN_PROGRESS', 'COMPLETED'];
  static const _labels = ['Accepted', 'In Progress', 'Completed'];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final currentIndex = _steps.indexOf(status).clamp(0, _steps.length - 1);

    return Semantics(
      label: 'Job progress: ${_labels[currentIndex]}',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < _steps.length; i++) ...[
            if (i > 0)
              Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.only(top: 8),
                  decoration: BoxDecoration(
                    color: i <= currentIndex ? c.primary : c.border,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i <= currentIndex ? c.primary : c.surface,
                    border: Border.all(color: i <= currentIndex ? c.primary : c.border, width: 2),
                  ),
                  child: i < currentIndex ? Icon(Icons.check_rounded, size: 11, color: c.onPrimary) : null,
                ),
                const SizedBox(height: 5),
                Text(
                  _labels[i],
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: i == currentIndex ? FontWeight.w600 : FontWeight.w500,
                    color: i <= currentIndex ? c.primary : c.textMuted,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
