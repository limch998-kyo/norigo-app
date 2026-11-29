/// First Tuesday at least four weeks after today's date in Japan and Korea.
/// The UTC value represents a calendar date, independent of device timezone.
DateTime defaultStayCheckIn([DateTime? now]) {
  final jst = (now ?? DateTime.now()).toUtc().add(const Duration(hours: 9));
  final earliest = DateTime.utc(jst.year, jst.month, jst.day + 28);
  return earliest.add(
    Duration(days: (DateTime.tuesday - earliest.weekday) % 7),
  );
}

({String checkIn, String checkOut}) stayDates({
  String? checkIn,
  String? checkOut,
}) {
  DateTime? date(String? value) =>
      value == null ? null : DateTime.tryParse('${value}T00:00:00Z');
  String iso(DateTime day) => day.toIso8601String().substring(0, 10);
  const nights = Duration(days: 3);
  final departure = date(checkOut);
  final arrival =
      date(checkIn) ?? departure?.subtract(nights) ?? defaultStayCheckIn();
  return (
    checkIn: iso(arrival),
    checkOut: iso(departure ?? arrival.add(nights)),
  );
}
