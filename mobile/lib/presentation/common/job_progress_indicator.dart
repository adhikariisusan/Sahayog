import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';

/// An Accepted → In Progress → Completed step tracker, so both sides always
/// know where a job stands without needing to understand the full backend
/// state machine.
class JobProgressIndicator extends StatelessWidget {
  const JobProgressIndicator({super.key, this.status = 'ACCEPTED'});

  final String status;

  static const _steps = ['ACCEPTED', 'IN_PROGRESS', 'COMPLETED'];
  static const _labels = ['Accepted', 'In Progress', 'Completed'];

  @override
  Widget build(BuildContext context) {
    final currentIndex = _steps.indexOf(status).clamp(0, _steps.length - 1);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < _steps.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.only(top: 8),
                decoration: BoxDecoration(
                  color: i <= currentIndex ? AppColors.accentBlue : AppColors.border,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
            ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i <= currentIndex ? AppColors.accentBlue : AppColors.surface,
                  border: Border.all(
                    color: i <= currentIndex ? AppColors.accentBlue : AppColors.border,
                    width: 2,
                  ),
                ),
                child: i < currentIndex
                    ? const Icon(Icons.check_rounded, size: 11, color: Colors.white)
                    : null,
              ),
              const SizedBox(height: 5),
              Text(
                _labels[i],
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: i == currentIndex ? FontWeight.w600 : FontWeight.w500,
                  color: i <= currentIndex ? AppColors.accentBlue : AppColors.textMuted,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
