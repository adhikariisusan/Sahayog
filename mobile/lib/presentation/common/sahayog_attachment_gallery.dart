import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/job_attachment.dart';

/// A horizontal row of attachment thumbnails. Read-only — uploading is a
/// separate concern (see [pickAttachmentSource]) so this widget works for
/// both the client's own view and a provider's read-only one.
class SahayogAttachmentGallery extends StatelessWidget {
  const SahayogAttachmentGallery({super.key, required this.attachments});

  final List<JobAttachment> attachments;

  static const double _thumbnailSize = 76;

  @override
  Widget build(BuildContext context) {
    if (attachments.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: _thumbnailSize,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: attachments.length,
        separatorBuilder: (context, index) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) => _Thumbnail(attachment: attachments[index]),
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.attachment});

  final JobAttachment attachment;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // A picture that fails to load must not leave a blank gap — the fact
    // that a photo exists is still real information, even if this one
    // render can't show it right now.
    final fallback = Container(
      color: c.surfaceSubtle,
      alignment: Alignment.center,
      child: Icon(Icons.broken_image_outlined, color: c.textMuted, size: 20),
    );

    return Container(
      width: SahayogAttachmentGallery._thumbnailSize,
      height: SahayogAttachmentGallery._thumbnailSize,
      decoration: BoxDecoration(
        color: c.surfaceSubtle,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: c.borderSoft),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.network(
        attachment.url,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
        loadingBuilder: (context, child, progress) => progress == null
            ? child
            : Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: c.textMuted),
                ),
              ),
      ),
    );
  }
}

/// Offers a Camera / Photo Library choice and returns the picked file, or
/// null if the user cancelled at either step.
///
/// Downscales on the way out (`imageQuality`, `maxWidth`/`maxHeight`) —
/// a modern phone photo at full resolution routinely exceeds the backend's
/// 8MB attachment cap, so compressing here is what makes "take a photo and
/// attach it" actually work rather than fail with a size-limit error every
/// time.
Future<XFile?> pickAttachmentSource(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: context.colors.surface,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: AppSpacing.lg),
                decoration: BoxDecoration(
                  color: context.colors.border,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
            ),
            ListTile(
              leading: Icon(Icons.photo_camera_outlined, color: context.colors.primary),
              title: const Text('Take a photo'),
              onTap: () => Navigator.of(context).pop(ImageSource.camera),
            ),
            ListTile(
              leading: Icon(Icons.photo_library_outlined, color: context.colors.primary),
              title: const Text('Choose from library'),
              onTap: () => Navigator.of(context).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    ),
  );
  if (source == null) return null;

  return ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 85);
}
