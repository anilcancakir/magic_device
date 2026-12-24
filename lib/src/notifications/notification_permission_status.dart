/// What the system says about this app's notifications.
enum NotificationPermissionStatus {
  /// Notifications are on. Provisional and ephemeral authorisation on Apple's
  /// platforms count, and so does a platform without such a permission.
  allowed,

  /// Off, and the system still shows its dialog when asked: the person was
  /// never asked, or on Android turned it down once or switched it off in the
  /// settings.
  askable,

  /// Off, and the system will not ask again. Only its settings turn it on.
  ///
  /// Android does not tell a first dialog swiped away from a refusal, so that
  /// reads as refused too, although Android would still ask.
  refused,
}
