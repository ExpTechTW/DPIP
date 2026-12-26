/// [utc] at Taiwan's fixed +8 offset: its hour and minute read as Taipei wall
/// time whatever the device's timezone (the [DateTime] is flagged UTC).
DateTime taipeiTime(DateTime utc) => utc.toUtc().add(const Duration(hours: 8));
