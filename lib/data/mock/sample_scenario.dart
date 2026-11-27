/// Which sample data set to seed.
enum SeedVariant { normal, empty, expiredPlan, kycPending }

/// Switchable from Settings so every screen state can be reviewed.
enum SampleScenario {
  normal('Normal', 'A working merchant with sample data.'),
  newMerchant('New merchant', 'No listings, enquiries or customers yet.'),
  slow('Slow network', 'Every request takes a few seconds.'),
  offline('Offline', 'Requests fail as if there is no connection.'),
  error('Server errors', 'Requests fail with a server error.'),
  partial(
    'Reports failing',
    'Only analytics fail; the rest of the dashboard loads.',
  ),
  expiredPlan('Expired plan', 'Publishing is blocked until renewal.'),
  kycPending('KYC under review', 'Publishing is blocked until KYC passes.');

  const SampleScenario(this.label, this.description);
  final String label;
  final String description;

  SeedVariant get seed => switch (this) {
    newMerchant => SeedVariant.empty,
    expiredPlan => SeedVariant.expiredPlan,
    kycPending => SeedVariant.kycPending,
    _ => SeedVariant.normal,
  };
}
