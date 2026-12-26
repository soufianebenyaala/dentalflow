/// The local data of the signed-in account and its synchronization.
abstract interface class Workspace {
  Future<void> open(String accountId);

  Future<void> close();

  /// Deletes the local data. Changes that were not sent are lost, so the
  /// person must have chosen it.
  Future<void> erase(String accountId);

  /// Changes not confirmed by the server.
  Future<int> waitingChanges();

  /// Starts or resumes synchronization with a renewed session.
  Future<void> synchronize();
}
