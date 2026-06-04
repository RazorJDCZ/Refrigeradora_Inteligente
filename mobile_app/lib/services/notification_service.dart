class NotificationService {
  Future<void> initialize() async {
    // TODO: Activar flutter_local_notifications cuando se configuren permisos nativos.
  }

  bool shouldShowWeightReminder(DateTime lastWeightUpdate) {
    return DateTime.now().difference(lastWeightUpdate).inDays >= 30;
  }
}
