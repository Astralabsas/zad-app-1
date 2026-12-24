/// What a photograph was being taken for — enough to read it if Android closes
/// the app while the camera is open.
enum PhotoPurpose {
  /// A receipt.
  receipt,

  /// A pantry shelf.
  pantry,

  /// A medicine box, for the pharmacy.
  medicine,

  /// A prescription, to set its reminders.
  prescription,

  /// A school timetable.
  timetable,

  /// A glucose meter's screen.
  meter,

  /// «مسح الدواء»: what this box is.
  medicineLookup,

  /// «مسح الدواء»: what this prescription's medicines cost.
  prescriptionPrices,
}
