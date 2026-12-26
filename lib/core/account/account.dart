/// The signed-in ExpTech account, and why a sign-in may not have worked.
library;

/// Who is signed in.
class Account {
  const Account({required this.id, required this.email});

  /// The account's id at ExpTech. It never changes; the email can.
  final String id;

  /// Empty when the server has none.
  final String email;

  /// What to call the account on screen.
  String get label => email.isEmpty ? id : email;

  @override
  bool operator ==(Object other) =>
      other is Account && other.id == id && other.email == email;

  @override
  int get hashCode => Object.hash(id, email);
}

/// Why the account is not in the state the user asked for.
enum AccountFailure {
  /// The sign-in server could not be reached.
  network,

  /// It answered, but not with something usable (5xx, rate limit, bad body).
  server,

  /// The sign-in came back refused, or did not match the one this app started.
  rejected,

  /// The account already holds as many API tokens as the server allows.
  tooManyTokens,

  /// No browser could show the sign-in page.
  noBrowser,

  /// The phone's key storage refused the token, so nothing was kept.
  storage,

  /// The server no longer accepts this phone's token — it was revoked from the
  /// account page, for instance.
  expired,
}

/// An [AccountFailure] on its way out of the network layer.
class AccountException implements Exception {
  const AccountException(this.failure, [this.detail]);

  final AccountFailure failure;

  /// For the log. Never a token, a code or an email.
  final String? detail;

  @override
  String toString() =>
      'AccountException(${failure.name}${detail == null ? '' : ': $detail'})';
}
