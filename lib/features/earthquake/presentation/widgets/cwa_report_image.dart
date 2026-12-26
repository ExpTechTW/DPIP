import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:dpip/app/theme/app_radius.dart';
import 'package:dpip/app/theme/app_spacing.dart';
import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/network/api_client.dart';
import 'package:dpip/core/permissions/system_settings.dart';
import 'package:dpip/core/platform/image/image_saver.dart';
import 'package:dpip/features/earthquake/presentation/widgets/report_image_save_feedback.dart';
import 'package:dpip/l10n/gen/app_localizations.dart';
import 'package:dpip/shared/widgets/async/loading_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

enum _ImageStatus { ready, unavailable, failed }

typedef _ImageResult = ({_ImageStatus status, Uint8List? bytes});

/// CWA products can be published after their report. Missing images are normal
/// data, not uncaught framework errors, and are never negatively cached here.
class CwaReportImage extends StatefulWidget {
  const CwaReportImage({
    super.key,
    required this.url,
    required this.fileName,
    required this.unavailableMessage,
    required this.saver,
  });

  final Uri url;
  final String fileName;
  final String unavailableMessage;
  final ImageSaver saver;

  @override
  State<CwaReportImage> createState() => _CwaReportImageState();
}

class _CwaReportImageState extends State<CwaReportImage> {
  late Future<_ImageResult> _result = _load();
  CancelToken? _cancelToken;
  bool _saving = false;

  @override
  void didUpdateWidget(CwaReportImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _result = _load();
  }

  @override
  void dispose() {
    _cancelToken?.cancel();
    super.dispose();
  }

  Future<_ImageResult> _load() async {
    _cancelToken?.cancel();
    final token = _cancelToken = CancelToken();
    try {
      final payload = await context.read<ApiClient>().getBytesAbsolute(
        widget.url.toString(),
        cancelToken: token,
      );
      // A 200 can contain an HTML error page or a corrupt PNG. Decode before
      // entering Flutter's image stream, which otherwise reports decoder errors
      // to FlutterError (and our fatal Crashlytics handler).
      final codec = await ui.instantiateImageCodec(payload.bytes);
      try {
        final frame = await codec.getNextFrame();
        frame.image.dispose();
      } finally {
        codec.dispose();
      }
      return (status: _ImageStatus.ready, bytes: payload.bytes);
    } on DioException catch (error) {
      return (
        status: error.response?.statusCode == 404
            ? _ImageStatus.unavailable
            : _ImageStatus.failed,
        bytes: null,
      );
    } catch (_) {
      // Network/decoding failures are recoverable UI state. Catch inside the
      // operation so no rejected Future can escape before a builder subscribes.
      return (status: _ImageStatus.failed, bytes: null);
    }
  }

  void _retry() {
    final result = _load();
    setState(() {
      _result = result;
    });
  }

  Future<void> _save(Uint8List bytes) async {
    if (_saving) return;
    final url = widget.url;
    setState(() => _saving = true);
    final result = await widget.saver.saveToGalleryIfCurrent(
      bytes: bytes,
      fileName: widget.fileName,
      isCurrent: () => mounted && widget.url == url,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (result == null || widget.url != url) return;
    final l10n = AppLocalizations.of(context);
    final failure = result.failureOrNull;
    final reason = failure == null ? null : imageSaveFailureReason(failure);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(reason?.message(l10n) ?? l10n.reportDetailImageSaved),
          action: reason == ImageSaveFailureReason.permissionSettingsRequired
              ? SnackBarAction(
                  label: l10n.permissionOpenSettings,
                  onPressed: openAppSettingsPage,
                )
              : null,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<_ImageResult>(
      future: _result,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return _placeholder(context);
        }
        final result = snapshot.data;
        if (result?.status != _ImageStatus.ready) {
          return _placeholder(
            context,
            result?.status == _ImageStatus.unavailable
                ? widget.unavailableMessage
                : l10n.reportDetailImageLoadFailed,
          );
        }
        return ClipRRect(
          borderRadius: AppRadius.medium,
          child: Stack(
            alignment: Alignment.topRight,
            children: [
              Image.memory(
                result!.bytes!,
                width: double.infinity,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) =>
                    _placeholder(context, l10n.reportDetailImageLoadFailed),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: IconButton.filledTonal(
                  onPressed: _saving ? null : () => _save(result.bytes!),
                  tooltip: l10n.reportDetailImageSave,
                  icon: _saving
                      ? const InlineLoading(size: 18)
                      : const Icon(Icons.download_rounded),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _placeholder(BuildContext context, [String? message]) {
    final colors = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: AppRadius.medium,
      child: Container(
        constraints: const BoxConstraints(minHeight: 200),
        width: double.infinity,
        color: colors.surfaceContainer,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: message == null
            ? const InlineLoading(size: 36)
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextButton.icon(
                    onPressed: _retry,
                    icon: const Icon(Icons.refresh_outlined),
                    label: Text(
                      AppLocalizations.of(context).reportDetailImageRetry,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
