import 'package:auth_katalog_app/core/config/app_config.dart';
import 'package:auth_katalog_app/core/utils/price_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

/// `intl` may emit a non-breaking space between the symbol and the digits
/// depending on the locale data; normalising keeps the assertions about the
/// *thousand separators* rather than about whitespace.
String normalize(String value) => value.replaceAll(' ', ' ').trim();

void main() {
  group('rupiah formatting', () {
    test('uses dots as thousand separators and no decimals', () {
      expect(normalize(PriceFormatter.rupiah(1250000)), 'Rp1.250.000');
      expect(normalize(PriceFormatter.rupiah(0)), 'Rp0');
      expect(normalize(PriceFormatter.rupiah(999)), 'Rp999');
      expect(normalize(PriceFormatter.rupiah(1000)), 'Rp1.000');
    });

    test('rounds instead of truncating', () {
      expect(normalize(PriceFormatter.rupiah(1500.6)), 'Rp1.501');
    });
  });

  group('usd to rupiah conversion', () {
    test('applies the documented display rate', () {
      expect(AppConfig.usdToIdrRate, 16000);
      expect(normalize(PriceFormatter.fromUsd(9.99)), 'Rp159.840');
      expect(normalize(PriceFormatter.fromUsd(1)), 'Rp16.000');
    });

    test('keeps the original USD price visible', () {
      expect(normalize(PriceFormatter.usd(9.99)), 'US\$9.99');
    });
  });

  group('discount', () {
    test('applies the percentage to the base price', () {
      expect(PriceFormatter.discountedUsd(100, 10), closeTo(90, 0.0001));
      expect(PriceFormatter.discountedUsd(9.99, 0), closeTo(9.99, 0.0001));
    });
  });
}
