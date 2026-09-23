import 'package:checkin_flutter/core/widgets/app_logo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('renders the approved Mada Tech logo asset', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AppLogo()));

    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, const AssetImage('assets/images/app_icon.png'));
  });
}
