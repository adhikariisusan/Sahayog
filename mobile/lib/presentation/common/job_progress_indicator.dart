import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';

/// A simple Accepted -> In Progress -> Completed step tracker so both
/// sides always know where a job stands, without needing to understand
/// the full backend state machine.
class JobProgressIndicator extends StatelessWidget {
  const JobProgressIndicator({super.key, this.status = 'ACCEPTED'});

  final String status;

  static const _steps = ['ACCEPTED', 'IN_PROGRESS', 'COMPLETED'];
  static const _labels = ['Accepted', 'In Progress', 'Completed'];

  @override
  Widget build(BuildContext context) {
    final currentIndex = _steps.indexOf(status).clamp(0, _steps.length - 1);

    return Row(
      children: [
        for (var i = 0; i < _steps.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Container(height: 2, color: i <= currentIndex ? AppColors.accentBlue : AppColors.border),
            ),
          Column(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i <= currentIndex ? AppColors.accentBlue : AppColors.border,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _labels[i],
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: i == currentIndex ? FontWeight.w700 : FontWeight.w500,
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
