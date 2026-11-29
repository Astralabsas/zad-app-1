/// The device flag: the system notification prompt was already raised once
/// during onboarding (first steps), so the first-run permissions sheet must
/// not raise it a second time.
library;

/// Device-store key; the value is an ISO timestamp.
const String kNotificationsAskedKey = 'notifications_asked_in_onboarding';
