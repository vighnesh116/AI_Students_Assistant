class IdGenerator {
  IdGenerator._();

  static int _sequence = 0;

  static String next() {
    final timestamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final sequence = (_sequence++).toRadixString(36);
    return '$timestamp-$sequence';
  }
}
