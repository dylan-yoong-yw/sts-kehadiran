import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme.dart';
import '../../../models/app_settings.dart';
import '../../../state/app_settings_controller.dart';
import '../../../widgets/info_section.dart';
import 'settings_page.dart';

/// Profile → Accessibility: light or dark mode, and the text size.
/// Changes apply to the whole app at once and are saved to the user's
/// account (`users/{uid}/settings/app`).
class AccessibilityScreen extends StatelessWidget {
  const AccessibilityScreen({super.key});

  static const title = 'Accessibility';

  /// The text size as a percentage, e.g. "120%".
  static String percent(double scale) => '${(scale * 100).round()}%';

  static Future<void> _save(BuildContext context, AppSettings next) async {
    final saved = await context.read<AppSettingsController>().save(next);
    if (!saved && context.mounted) {
      showSettingsMessage(
        context,
        'Couldn’t save your setting. Check your connection and try again.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsController>().settings;
    final text = Theme.of(context).textTheme;
    return SettingsPage(
      title: title,
      children: [
        const SectionHeading('Display mode'),
        const SizedBox(height: 8),
        for (final mode in AppThemeMode.values) ...[
          _ModeOption(
            mode: mode,
            selected: settings.themeMode == mode,
            onTap: () => _save(context, settings.copyWith(themeMode: mode)),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 16),
        const SectionHeading('Text size'),
        const SizedBox(height: 8),
        SettingsCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Size',
                      style: text.titleSmall?.copyWith(color: AppColors.navy),
                    ),
                  ),
                  Text(
                    percent(settings.textScale),
                    key: const Key('text-size-value'),
                    style: text.titleSmall?.copyWith(color: AppColors.blue),
                  ),
                ],
              ),
              Row(
                children: [
                  ExcludeSemantics(
                    child: Text(
                      'A',
                      style: TextStyle(fontSize: 14, color: AppColors.navy),
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      key: const Key('text-size-slider'),
                      value: settings.textScale,
                      min: AppSettings.minTextScale,
                      max: AppSettings.maxTextScale,
                      divisions:
                          ((AppSettings.maxTextScale -
                                      AppSettings.minTextScale) /
                                  AppSettings.textScaleStep)
                              .round(),
                      label: percent(settings.textScale),
                      semanticFormatterCallback: percent,
                      // The whole app follows while dragging; saved when
                      // let go.
                      onChanged: (value) => context
                          .read<AppSettingsController>()
                          .preview(settings.copyWith(textScale: value)),
                      onChangeEnd: (value) =>
                          _save(context, settings.copyWith(textScale: value)),
                    ),
                  ),
                  ExcludeSemantics(
                    child: Text(
                      'A',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'This is how text looks across the app.',
                style: text.bodyLarge,
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  key: const Key('text-size-reset'),
                  onPressed: settings.textScale == 1.0
                      ? null
                      : () => _save(context, settings.copyWith(textScale: 1.0)),
                  child: const Text('Reset to 100%'),
                ),
              ),
            ],
          ),
        ),
        const SettingsNote(
          'Saved to your account, so they follow you to any phone you sign '
          'in on. Your phone’s own text size still applies on top.',
        ),
      ],
    );
  }
}

/// One of the display modes, as a selectable card.
class _ModeOption extends StatelessWidget {
  const _ModeOption({
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  final AppThemeMode mode;
  final bool selected;
  final VoidCallback onTap;

  IconData get _icon => switch (mode) {
    AppThemeMode.system => Icons.brightness_auto_rounded,
    AppThemeMode.light => Icons.light_mode_rounded,
    AppThemeMode.dark => Icons.dark_mode_rounded,
  };

  String get _description => switch (mode) {
    AppThemeMode.system => 'Follows your phone’s light or dark setting.',
    AppThemeMode.light => 'Dark text on white and light grey.',
    AppThemeMode.dark => 'Light text on dark grey, easier in low light.',
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // System previews the mode the phone is in now.
    final swatch = AppPalette.of(
      mode,
      MediaQuery.platformBrightnessOf(context),
    );
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      button: true,
      child: Material(
        color: selected ? AppColors.blueTint : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? AppColors.blue : AppColors.divider,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('mode-${mode.name}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                // A small preview of the mode's own colours.
                ExcludeSemantics(
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: swatch.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: swatch.divider),
                    ),
                    child: Icon(_icon, color: swatch.navy),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mode.label,
                        style: text.titleSmall?.copyWith(color: AppColors.navy),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _description,
                        style: text.bodyMedium?.copyWith(
                          color: AppColors.navyMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: selected ? AppColors.blue : AppColors.navyMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
