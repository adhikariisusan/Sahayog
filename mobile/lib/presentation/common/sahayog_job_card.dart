import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_status_chip.dart';

/// A job/request summary card. Shows only fields the backend actually
/// returns (title, description, offered amount, status) — no invented
/// distance, schedule, or photo count, since none of that data exists yet.
class SahayogJobCard extends StatelessWidget {
  const SahayogJobCard({super.key, required this.job, this.onTap, this.trailingActions});

  final Job job;
  final VoidCallback? onTap;
  final Widget? trailingActions;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      job.title,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SahayogStatusChip(status: job.status),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                job.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Text(
                'Rs. ${job.offeredAmount}',
                style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.accentBlue),
              ),
              if (trailingActions != null) ...[const SizedBox(height: 10), trailingActions!],
            ],
          ),
        ),
      ),
    );
  }
}
