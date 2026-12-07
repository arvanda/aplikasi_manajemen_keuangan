/// Represents the lifecycle state of asynchronous data in a ViewModel.
enum ViewStatus { initial, loading, success, empty, error }

/// Generic immutable state container shared across ViewModels.
class UiState<T> {
  final ViewStatus status;
  final T? data;
  final String? errorMessage;

  const UiState._({required this.status, this.data, this.errorMessage});

  const UiState.initial() : this._(status: ViewStatus.initial);

  const UiState.loading({T? previousData})
    : this._(status: ViewStatus.loading, data: previousData);

  const UiState.success(T data)
    : this._(status: ViewStatus.success, data: data);

  const UiState.empty({T? data}) : this._(status: ViewStatus.empty, data: data);

  const UiState.error(String message, {T? previousData})
    : this._(
        status: ViewStatus.error,
        data: previousData,
        errorMessage: message,
      );

  bool get isInitial => status == ViewStatus.initial;
  bool get isLoading => status == ViewStatus.loading;
  bool get isSuccess => status == ViewStatus.success;
  bool get isEmpty => status == ViewStatus.empty;
  bool get isError => status == ViewStatus.error;
  bool get hasData => data != null;
}
