import 'package:intl/intl.dart';

import '../config/app_config.dart';

/// Money path. Kept out of the widgets so the formatting rules are unit
/// testable and applied identically on the list and the detail screen.
abstract final class PriceFormatter {
  const PriceFormatter._();

  static final NumberFormat _rupiah = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp',
    decimalDigits: 0,
  );

  static final NumberFormat _usd = NumberFormat.currency(
    locale: 'en_US',
    symbol: r'US$',
    decimalDigits: 2,
  );

  /// `1250000` -> `Rp1.250.000`
  static String rupiah(num amountInIdr) => _rupiah.format(amountInIdr);

  /// dummyjson prices are USD; convert with the documented display rate.
  static String fromUsd(num priceInUsd) =>
      rupiah((priceInUsd * AppConfig.usdToIdrRate).round());

  /// `9.99` -> `US$9.99`, shown as a secondary line so the conversion is
  /// transparent to the user instead of silently faking the currency.
  static String usd(num priceInUsd) => _usd.format(priceInUsd);

  /// Price after `discountPercentage`, still expressed in USD.
  static double discountedUsd(num priceInUsd, num discountPercentage) =>
      priceInUsd * (1 - discountPercentage / 100);
}
