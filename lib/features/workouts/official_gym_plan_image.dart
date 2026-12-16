import 'package:flutter/material.dart';

/// The original source file is bundled byte-for-byte, with no resized variant.
class OfficialGymPlanImage extends StatelessWidget {
  const OfficialGymPlanImage({
    super.key,
    this.sourceAsset = asset,
    this.title = 'GYM PLAN',
  });
  final String sourceAsset;
  final String title;

  static const programId = 'gym-plan-default';
  static const asset = 'assets/workouts/gym-plan-original.jpg';

  Widget picture() => Image.asset(
    sourceAsset,
    fit: BoxFit.contain,
    semanticLabel: title,
    matchTextDirection: false,
  );

  @override
  Widget build(BuildContext context) {
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    void open() => Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: Text(title)),
          body: SafeArea(
            child: SizedBox.expand(
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 8,
                child: Center(child: picture()),
              ),
            ),
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // GestureDetector adds no ink, filter or overlay over the original.
        GestureDetector(onTap: open, child: picture()),
        TextButton.icon(
          onPressed: open,
          icon: const Icon(Icons.zoom_in),
          label: Text(
            ar ? 'فتح بملء الشاشة والتكبير' : 'Open full screen and zoom',
          ),
        ),
      ],
    );
  }
}
