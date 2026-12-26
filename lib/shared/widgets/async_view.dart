import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/empty_view.dart';
import 'package:dpip/shared/widgets/error_view.dart';
import 'package:dpip/shared/widgets/freshness_banner.dart';
import 'package:dpip/shared/widgets/loading_view.dart';
import 'package:material_ui/material_ui.dart';

/// Renders a one-shot `Future<Result<T>>` to the async-state contract:
/// waiting → loading, [Ok] → [builder] (or [empty] when [isEmpty]), [Err] →
/// error with "couldn't load data, please try again" and a **retry** button.
/// An [Ok] that is a saved copy ([Ok.stale] — the source was unreachable)
/// renders like any other, under a [FreshnessBanner] saying how old it is:
/// shown, but never as current.
/// Pairs with the repository `Result` contract so a feature never hand-rolls a
/// `FutureBuilder` that drops the error case into a blank screen.
///
/// [future] is a **factory**, not a `Future`, so the built-in retry can re-run
/// it — the error state always has a working button without the caller wiring
/// one. This is the app's global data-fetch error handling: every API-backed
/// screen inherits the same failure UI and recovery.
class AsyncView<T> extends StatefulWidget {
  const AsyncView({
    super.key,
    required this.future,
    required this.builder,
    this.loading,
    this.error,
    this.empty,
    this.isEmpty,
    this.refreshSignal,
    this.pullToRefresh = false,
  });

  /// Produces the request. Re-invoked on retry.
  final Future<Result<T>> Function() future;

  /// Builds the UI for a successful value.
  final Widget Function(BuildContext context, T value) builder;

  /// Overrides the loading state.
  final WidgetBuilder? loading;

  /// Overrides the error state (gets the failure and a retry callback).
  final Widget Function(
    BuildContext context,
    Failure failure,
    VoidCallback retry,
  )?
  error;

  /// Overrides the empty state (shown when [isEmpty] returns true).
  final WidgetBuilder? empty;

  /// Marks a successful value as "empty" so [empty] is shown instead of
  /// [builder] (e.g. an empty list).
  final bool Function(T value)? isEmpty;

  /// Re-runs [future] whenever this fires — the screen's "refresh now" signal
  /// (see `RefreshOnAppear`: entering the tab, or returning from the background).
  ///
  /// The previous value stays on screen while the new one loads, so a routine
  /// refresh never flashes the screen back to a spinner.
  final Listenable? refreshSignal;

  /// Lets the reader pull the content down to re-run [future], the way
  /// [refreshSignal] does. The indicator stays until the new result lands —
  /// success, failure, or a `304` the ETag cache turns back into the saved
  /// body — and the content already on screen stays under it meanwhile.
  ///
  /// The [builder]'s scrollable has to scroll when its content is short
  /// (`AlwaysScrollableScrollPhysics`), or a list of one card cannot be
  /// pulled. The empty state is made pullable here.
  final bool pullToRefresh;

  @override
  State<AsyncView<T>> createState() => _AsyncViewState<T>();
}

class _AsyncViewState<T> extends State<AsyncView<T>> {
  late Future<Result<T>> _future;

  /// Carries the content — its scroll position, a row the reader opened —
  /// across the [FreshnessBanner] coming or going, which moves the content to
  /// another place in the tree.
  final _contentKey = GlobalKey();

  /// The last value that loaded successfully, kept so a refresh renders the
  /// existing content under the spinner instead of tearing the screen down to a
  /// loading state — pulling to check for news should never first take away the
  /// news you already had.
  T? _loaded;

  /// Whether [_loaded] is a saved copy, so it keeps its banner while a
  /// refresh is in flight.
  Staleness? _loadedStale;

  @override
  void initState() {
    super.initState();
    _future = widget.future();
    widget.refreshSignal?.addListener(_refresh);
  }

  @override
  void didUpdateWidget(covariant AsyncView<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) {
      oldWidget.refreshSignal?.removeListener(_refresh);
      widget.refreshSignal?.addListener(_refresh);
    }
  }

  @override
  void dispose() {
    widget.refreshSignal?.removeListener(_refresh);
    super.dispose();
  }

  /// Re-runs the request, keeping the current content on screen until the new
  /// value lands.
  void _refresh() {
    if (!mounted) return;
    setState(() {
      _future = widget.future();
    });
  }

  /// Re-runs the request for a pull, completing when its result is in.
  ///
  /// Repositories return a [Result] and do not throw; a raw error still ends
  /// the pull rather than leaving the indicator spinning.
  Future<void> _pull() {
    _refresh();
    return _future.then<void>((_) {}, onError: (Object _) {});
  }

  /// [child], when the reader may pull, filled into an always-scrollable box
  /// so a view that does not scroll by itself can still be pulled.
  Widget _pullable(Widget child) {
    if (!widget.pullToRefresh) return child;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: constraints.hasBoundedHeight ? constraints.maxHeight : 0,
          ),
          child: child,
        ),
      ),
    );
  }

  /// The success UI for [value] — the empty state when [AsyncView.isEmpty] says
  /// so, else the caller's builder.
  Widget _content(BuildContext context, T value, Staleness? stale) {
    _loaded = value;
    _loadedStale = stale;
    final content = KeyedSubtree(
      key: _contentKey,
      child: (widget.isEmpty?.call(value) ?? false)
          ? _pullable(
              widget.empty?.call(context) ??
                  EmptyView(
                    icon: Icons.inbox_outlined,
                    message: AppLocalizations.of(context).commonEmpty,
                  ),
            )
          : widget.builder(context, value),
    );
    if (stale == null) return content;
    final banner = FreshnessBanner.saved(staleness: stale);
    // Most hosts give this view a bounded box and a scrollable builder, which
    // needs the rest of the height; one laid out in a column of its own sizes
    // to its content instead.
    return LayoutBuilder(
      builder: (context, constraints) => constraints.hasBoundedHeight
          ? Column(
              children: [
                banner,
                Expanded(child: content),
              ],
            )
          : Column(mainAxisSize: MainAxisSize.min, children: [banner, content]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Not keyed by request: a new future is re-subscribed to by itself, and a
    // key would rebuild the content from scratch — at the top — every refresh.
    final view = FutureBuilder<Result<T>>(
      future: _future,
      builder: (context, snapshot) {
        // While a request is out the snapshot still holds the last one's data,
        // so this goes by the state alone.
        if (snapshot.connectionState != ConnectionState.done) {
          final previous = _loaded;
          if (previous != null) {
            return _content(context, previous, _loadedStale);
          }
          return widget.loading?.call(context) ?? const LoadingView();
        }
        // Repositories return Result and don't throw; a raw error here is
        // unexpected, but surface the failure state rather than a blank.
        if (snapshot.hasError || !snapshot.hasData) {
          return ErrorView(headline: l10n.commonFetchFailed, onRetry: _refresh);
        }
        return switch (snapshot.data!) {
          Ok(:final value, :final stale) => _content(context, value, stale),
          Err(:final failure) =>
            widget.error?.call(context, failure, _refresh) ??
                ErrorView(headline: l10n.commonFetchFailed, onRetry: _refresh),
        };
      },
    );
    // Outside the FutureBuilder: a pull can swap what is under it (the error,
    // the empty state), and the indicator has to outlive that until it ends.
    return widget.pullToRefresh
        ? RefreshIndicator(onRefresh: _pull, child: view)
        : view;
  }
}
