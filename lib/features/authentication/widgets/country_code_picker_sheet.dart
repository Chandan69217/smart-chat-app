import 'package:flutter/material.dart';

import '../../../core/extensions/context_extensions.dart';

class CountryCode {
  const CountryCode(this.flag, this.name, this.dialCode);
  final String flag;
  final String name;
  final String dialCode;
}

const kCountryCodes = [
  CountryCode('🇮🇳', 'India', '+91'),
  CountryCode('🇺🇸', 'United States', '+1'),
  CountryCode('🇬🇧', 'United Kingdom', '+44'),
  CountryCode('🇨🇦', 'Canada', '+1'),
  CountryCode('🇦🇺', 'Australia', '+61'),
  CountryCode('🇩🇪', 'Germany', '+49'),
  CountryCode('🇯🇵', 'Japan', '+81'),
];

Future<String?> showCountryCodePicker(BuildContext context, String selected) {
  final palette = context.palette;
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: palette.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) {
      final sheetPalette = ctx.palette;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: sheetPalette.outlineVariant,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Select Country Code',
                style: Theme.of(ctx).textTheme.headlineMedium?.copyWith(
                      color: sheetPalette.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: kCountryCodes.length,
                  itemBuilder: (context, index) {
                    final item = kCountryCodes[index];
                    final isCurrent = item.dialCode == selected;
                    return ListTile(
                      leading: Text(
                        item.flag,
                        style: const TextStyle(fontSize: 22),
                      ),
                      title: Text(
                        item.name,
                        style: TextStyle(
                          color: sheetPalette.onSurface,
                          fontWeight:
                              isCurrent ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                      trailing: Text(
                        item.dialCode,
                        style: TextStyle(
                          color: sheetPalette.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onTap: () => Navigator.pop(ctx, item.dialCode),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
