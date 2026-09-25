// Updating the profile picture: a failure must say what actually happened,
// not a fixed guess about the cause. Since Profile picture picking now goes
// through the same real camera/gallery flow job-attachment uploads use
// (see profile_screen.dart's _pickAndUploadAvatar), the OS picker itself is
// faked via ImagePickerPlatform — the officially supported seam — rather
// than mocking a raw platform channel.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_avatar.dart';
import 'package:sahayog_mobile/presentation/profile/profile_screen.dart';

import 'fakes.dart';

class _FakeImagePicker extends ImagePickerPlatform {
  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    return XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'me.jpg', mimeType: 'image/jpeg');
  }
}

Future<void> _openAndSaveAvatar(WidgetTester tester, Object failure) async {
  ImagePickerPlatform.instance = _FakeImagePicker();
  final userRepository = FakeUserRepository()..failure = failure;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [userRepositoryProvider.overrideWithValue(userRepository)],
      child: const MaterialApp(home: ProfileScreen()),
    ),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.byType(SahayogAvatar));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Choose from library'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a real rejection is shown honestly', (tester) async {
    await _openAndSaveAvatar(
      tester,
      const AppFailure(FailureKind.rejected, 'Unsupported file type: image/gif'),
    );

    expect(find.text('Unsupported file type: image/gif'), findsWidgets);
  });

  testWidgets('an unrelated failure is not replaced with a made-up cause', (tester) async {
    await _openAndSaveAvatar(tester, const AppFailure.offline());

    expect(find.text('No internet connection. Check your network and try again.'), findsWidgets);
    expect(find.text('Unable to update your picture. Please try again.'), findsNothing);
  });
}
