import 'dart:async';
import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ui/app_ui.dart';
import '../sessions/session_controller.dart';
import '../terminal/terminal.dart' as terminal;
import 'sftp_file_actions.dart';
import 'sftp_image_preview.dart';

final sftpDirectoryDataSourceProvider = Provider<SftpDirectoryDataSource>((
  ref,
) {
  return TerminalRuntimeSftpDirectoryDataSource(
    ref.watch(terminalRuntimeControllerProvider),
  );
});

final sftpFileActionsProvider = Provider<SftpFileActions>((ref) {
  final actions = SftpFileActions();
  ref.onDispose(actions.dispose);
  return actions;
});

abstract interface class SftpDirectoryDataSource {
  SftpDirectoryLoadOperation startListDirectory(SftpDirectoryRequest request);
}

abstract interface class SftpFileDataSource {
  Future<void> downloadFile(SftpFileTransferRequest request);

  Future<void> uploadFile(SftpFileTransferRequest request);

  Future<void> createDirectory(SftpEntryMutationRequest request);

  Future<void> deleteEntry(SftpEntryMutationRequest request);
}

final class SftpDirectoryLoadOperation {
  SftpDirectoryLoadOperation({
    required this.future,
    required VoidCallback this._onCancel,
  });

  final Future<SftpDirectorySnapshot> future;
  VoidCallback? _onCancel;

  void cancel() {
    final onCancel = _onCancel;
    _onCancel = null;
    onCancel?.call();
  }
}

abstract interface class SftpRenameDataSource {
  Future<void> renameEntry(
    SftpSessionTarget target,
    String source,
    String destination,
  );
}

class TerminalRuntimeSftpDirectoryDataSource
    implements
        SftpDirectoryDataSource,
        SftpFileDataSource,
        SftpRenameDataSource {
  const TerminalRuntimeSftpDirectoryDataSource(this.runtime);

  final terminal.TerminalRuntimeController runtime;

  void _checkTarget(SftpSessionTarget target) {
    if (!runtime.hasSession(target.sessionId) ||
        (target.sessionEpoch != null &&
            runtime.sessionEpochFor(target.sessionId) != target.sessionEpoch)) {
      throw const SftpDirectoryUnavailableException(
        'The terminal session changed. Open the remote location again.',
      );
    }
  }

  @override
  SftpDirectoryLoadOperation startListDirectory(SftpDirectoryRequest request) {
    _checkTarget(request.target);
    final cancellation = terminal.TerminalSftpCancellation();
    return SftpDirectoryLoadOperation(
      future: _listDirectory(request, cancellation),
      onCancel: cancellation.cancel,
    );
  }

  Future<SftpDirectorySnapshot> _listDirectory(
    SftpDirectoryRequest request,
    terminal.TerminalSftpCancellation cancellation,
  ) async {
    try {
      final snapshot = await runtime.listSftpDirectory(
        request.target.sessionId,
        request.path,
        cancellation: cancellation,
        contextId: request.target.contextId,
      );
      _checkTarget(request.target);
      return SftpDirectorySnapshot(
        path: snapshot.path,
        entries: snapshot.entries
            .map(
              (entry) => SftpDirectoryEntry(
                name: entry.name,
                kind: switch (entry.kind) {
                  terminal.TerminalSftpDirectoryEntryKind.directory =>
                    SftpDirectoryEntryKind.directory,
                  terminal.TerminalSftpDirectoryEntryKind.file =>
                    SftpDirectoryEntryKind.file,
                  terminal.TerminalSftpDirectoryEntryKind.symbolicLink =>
                    SftpDirectoryEntryKind.symbolicLink,
                  terminal.TerminalSftpDirectoryEntryKind.other =>
                    SftpDirectoryEntryKind.other,
                },
                sizeBytes: entry.sizeBytes,
                modifiedAt: entry.modifiedAt,
                permissions: entry.permissions,
              ),
            )
            .toList(growable: false),
      );
    } on terminal.TerminalSftpException catch (error) {
      throw SftpDirectoryUnavailableException(error.message);
    }
  }

  @override
  Future<void> downloadFile(SftpFileTransferRequest request) {
    _checkTarget(request.target);
    return _translateFileOperation(
      request.target,
      runtime.downloadSftpFile(
        request.target.sessionId,
        request.remotePath,
        request.localPath,
        contextId: request.target.contextId,
      ),
    );
  }

  @override
  Future<void> uploadFile(SftpFileTransferRequest request) {
    _checkTarget(request.target);
    return _translateFileOperation(
      request.target,
      runtime.uploadSftpFile(
        request.target.sessionId,
        request.localPath,
        request.remotePath,
        contextId: request.target.contextId,
      ),
    );
  }

  @override
  Future<void> createDirectory(SftpEntryMutationRequest request) {
    _checkTarget(request.target);
    return _translateFileOperation(
      request.target,
      runtime.createSftpDirectory(
        request.target.sessionId,
        request.remotePath,
        contextId: request.target.contextId,
      ),
    );
  }

  @override
  Future<void> deleteEntry(SftpEntryMutationRequest request) {
    _checkTarget(request.target);
    return _translateFileOperation(
      request.target,
      runtime.deleteSftpEntry(
        request.target.sessionId,
        request.remotePath,
        isDirectory: request.isDirectory,
        contextId: request.target.contextId,
      ),
    );
  }

  @override
  Future<void> renameEntry(
    SftpSessionTarget target,
    String source,
    String destination,
  ) {
    _checkTarget(target);
    return _translateFileOperation(
      target,
      runtime.renameSftpEntry(
        target.sessionId,
        source,
        destination,
        contextId: target.contextId,
      ),
    );
  }

  Future<void> _translateFileOperation(
    SftpSessionTarget target,
    Future<void> operation,
  ) async {
    try {
      await operation;
      _checkTarget(target);
    } on terminal.TerminalSftpException catch (error) {
      throw SftpDirectoryUnavailableException(error.message);
    }
  }
}

class SftpDirectoryUnavailableException implements Exception {
  const SftpDirectoryUnavailableException(this.message);

  final String message;

  @override
  String toString() => message;
}

@immutable
class SftpSessionTarget {
  const SftpSessionTarget({
    required this.sessionId,
    required this.profileName,
    required this.host,
    required this.user,
    required this.port,
    this.contextId = 'root',
    this.sessionEpoch,
  });

  final String sessionId;
  final String profileName;
  final String host;
  final String user;
  final int port;
  final String contextId;
  final int? sessionEpoch;

  /// Separate busy paths and editor watchers across shell contexts.
  String get operationScopeId {
    final incarnation = sessionEpoch == null
        ? sessionId
        : '$sessionId@$sessionEpoch';
    return contextId == 'root' ? incarnation : '$incarnation/$contextId';
  }

  String get displayAddress {
    final normalizedHost = host.contains(':') ? '[$host]' : host;
    final userPrefix = user.trim().isEmpty ? '' : '${user.trim()}@';
    return '$userPrefix$normalizedHost:$port';
  }

  @override
  bool operator ==(Object other) {
    return other is SftpSessionTarget &&
        other.sessionId == sessionId &&
        other.sessionEpoch == sessionEpoch &&
        other.contextId == contextId &&
        other.profileName == profileName &&
        other.host == host &&
        other.user == user &&
        other.port == port;
  }

  @override
  int get hashCode => Object.hash(
    sessionId,
    sessionEpoch,
    contextId,
    profileName,
    host,
    user,
    port,
  );
}

@immutable
class SftpDirectoryRequest {
  const SftpDirectoryRequest({required this.target, required this.path});

  final SftpSessionTarget target;
  final String path;
}

@immutable
class SftpFileTransferRequest {
  const SftpFileTransferRequest({
    required this.target,
    required this.remotePath,
    required this.localPath,
  });

  final SftpSessionTarget target;
  final String remotePath;
  final String localPath;
}

@immutable
class SftpEntryMutationRequest {
  const SftpEntryMutationRequest({
    required this.target,
    required this.remotePath,
    required this.isDirectory,
  });

  final SftpSessionTarget target;
  final String remotePath;
  final bool isDirectory;
}

@immutable
class SftpDirectorySnapshot {
  const SftpDirectorySnapshot({required this.path, required this.entries});

  final String path;
  final List<SftpDirectoryEntry> entries;
}

enum SftpDirectoryEntryKind { directory, file, symbolicLink, other }

@immutable
class SftpDirectoryEntry {
  const SftpDirectoryEntry({
    required this.name,
    required this.kind,
    this.sizeBytes,
    this.modifiedAt,
    this.permissions,
  });

  final String name;
  final SftpDirectoryEntryKind kind;
  final int? sizeBytes;
  final DateTime? modifiedAt;
  final String? permissions;

  bool get isDirectory => kind == SftpDirectoryEntryKind.directory;
  bool get isFile => kind == SftpDirectoryEntryKind.file;
}

class SftpSupportingPaneLayout extends StatelessWidget {
  const SftpSupportingPaneLayout({
    super.key,
    required this.primary,
    required this.supportingPane,
    required this.onDismissSupportingPane,
  });

  static const double dockedBreakpoint = 840;
  static const double minimumDockedWidth = 300;
  static const double maximumDockedWidth = 420;
  static const double maximumModalWidth = 380;

  final Widget primary;
  final Widget? supportingPane;
  final VoidCallback onDismissSupportingPane;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final pane = supportingPane;
        if (context.usesMobileNavigation) {
          return Stack(
            fit: StackFit.expand,
            children: [
              Offstage(
                offstage: pane != null,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: ExcludeFocus(
                      excluding: pane != null,
                      child: primary,
                    ),
                  ),
                ),
              ),
              if (pane != null) Positioned.fill(child: FocusScope(child: pane)),
            ],
          );
        }
        if (pane == null) return primary;
        final palette = context.appTheme;
        if (constraints.maxWidth >= dockedBreakpoint) {
          final paneWidth = (constraints.maxWidth * 0.34).clamp(
            minimumDockedWidth,
            maximumDockedWidth,
          );
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: primary),
              VerticalDivider(
                key: const Key('sftp-right-panel-divider'),
                width: 1,
                thickness: 1,
                color: palette.border,
              ),
              SizedBox(
                key: const Key('sftp-right-panel-container'),
                width: paneWidth,
                child: pane,
              ),
            ],
          );
        }

        final paneWidth = (constraints.maxWidth * 0.88).clamp(
          0.0,
          maximumModalWidth,
        );
        return Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(child: ExcludeFocus(child: primary)),
            Positioned.fill(
              child: Semantics(
                button: true,
                label: context.l10n.closeSftpPanel,
                child: GestureDetector(
                  key: const Key('sftp-right-panel-scrim'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onDismissSupportingPane,
                  child: ColoredBox(color: palette.inactiveScrim),
                ),
              ),
            ),
            PositionedDirectional(
              top: 0,
              bottom: 0,
              end: 0,
              width: paneWidth,
              child: DecoratedBox(
                key: const Key('sftp-right-panel-container'),
                decoration: BoxDecoration(
                  boxShadow: palette.elevation.floating,
                ),
                // FocusScopeNode defaults to a closed loop for sequential
                // traversal. Together with ExcludeFocus above this keeps the
                // modal sheet keyboard-modal without relying on route APIs.
                child: FocusScope(child: pane),
              ),
            ),
          ],
        );
      },
    );
  }
}

class SftpSidePanel extends StatefulWidget {
  const SftpSidePanel({
    super.key,
    required this.target,
    required this.dataSource,
    required this.fileActions,
    required this.onClose,
    this.initialPath = '/',
    this.highlightedName,
    this.pickUploadFile,
  });

  final String initialPath;
  final Future<XFile?> Function()? pickUploadFile;
  final String? highlightedName;
  final SftpSessionTarget target;
  final SftpDirectoryDataSource dataSource;
  final SftpFileActions fileActions;
  final VoidCallback onClose;

  @override
  State<SftpSidePanel> createState() => _SftpSidePanelState();
}

class _SftpSidePanelState extends State<SftpSidePanel> {
  String _path = '/';
  late Future<SftpDirectorySnapshot> _snapshot;
  SftpDirectoryLoadOperation? _loadOperation;
  StreamSubscription<SftpFileActionEvent>? _fileActionSubscription;
  StreamSubscription<SftpRemotePathBusyEvent>? _busySubscription;
  final Set<String> _busyPaths = <String>{};

  SftpFileDataSource? get _fileDataSource {
    final dataSource = widget.dataSource;
    return dataSource is SftpFileDataSource
        ? dataSource as SftpFileDataSource
        : null;
  }

  @override
  void initState() {
    super.initState();
    _path = _normalizeSftpPath(widget.initialPath);
    _listenForFileActionEvents();
    _reload();
  }

  @override
  void didUpdateWidget(SftpSidePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.target != widget.target ||
        oldWidget.dataSource != widget.dataSource ||
        oldWidget.initialPath != widget.initialPath ||
        oldWidget.highlightedName != widget.highlightedName) {
      _locationRevision++;
      _path = _normalizeSftpPath(widget.initialPath);
      _busyPaths.clear();
      _reload();
    }
    if (oldWidget.fileActions != widget.fileActions) {
      _locationRevision++;
      unawaited(_fileActionSubscription?.cancel());
      unawaited(_busySubscription?.cancel());
      _listenForFileActionEvents();
    }
  }

  void _listenForFileActionEvents() {
    _fileActionSubscription = widget.fileActions.events.listen((event) {
      if (!mounted || event.sessionId != widget.target.operationScopeId) {
        return;
      }
      final name = event.remotePath.split('/').last;
      _showMessage(switch (event.kind) {
        SftpFileActionEventKind.downloaded => context.l10n.sftpDownloaded(name),
        SftpFileActionEventKind.editOpened => context.l10n.sftpEditingLocally(
          name,
        ),
        SftpFileActionEventKind.uploaded => context.l10n.sftpUploaded(name),
        SftpFileActionEventKind.failed => event.message,
      }, failed: event.kind == SftpFileActionEventKind.failed);
      if (event.kind == SftpFileActionEventKind.uploaded &&
          _parentSftpPath(event.remotePath) == _path) {
        _refresh();
      }
    });
    _busySubscription = widget.fileActions.busyEvents.listen((event) {
      if (!mounted || event.sessionId != widget.target.operationScopeId) {
        return;
      }
      setState(() {
        if (event.isBusy) {
          _busyPaths.add(event.remotePath);
        } else {
          _busyPaths.remove(event.remotePath);
        }
      });
    });
    final unresolved = widget.fileActions
        .unresolvedFailuresForSession(widget.target.operationScopeId)
        .toList(growable: false);
    if (unresolved.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _showMessage(unresolved.last.message, failed: true);
        }
      });
    }
  }

  void _reload() {
    _loadOperation?.cancel();
    try {
      final operation = widget.dataSource.startListDirectory(
        SftpDirectoryRequest(target: widget.target, path: _path),
      );
      _loadOperation = operation;
      _snapshot = operation.future;
    } catch (error, stackTrace) {
      _loadOperation = null;
      _snapshot = Future<SftpDirectorySnapshot>.error(error, stackTrace);
    }
  }

  @override
  void dispose() {
    _loadOperation?.cancel();

    unawaited(_fileActionSubscription?.cancel());
    unawaited(_busySubscription?.cancel());
    super.dispose();
  }

  void _refresh() {
    setState(_reload);
  }

  int _locationRevision = 0;
  String _filter = '';
  bool _locationIsCurrent(int revision) =>
      mounted && revision == _locationRevision;

  void _requireLocation(int revision) {
    if (!_locationIsCurrent(revision)) {
      throw const SftpDirectoryUnavailableException(
        'The remote location changed. Start the action again.',
      );
    }
  }

  void _openPath(String path) {
    if (_path == _normalizeSftpPath(path)) return;
    setState(() {
      _locationRevision++;
      _filter = '';
      _path = _normalizeSftpPath(path);
      _reload();
    });
  }

  bool _uploading = false;
  Future<void> _uploadFile([XFile? droppedFile]) async {
    if (_uploading) return;
    final source = _fileDataSource;
    if (source == null) return;
    final revision = _locationRevision;
    final target = widget.target;
    final directory = _path;
    setState(() => _uploading = true);
    try {
      final file =
          droppedFile ?? await (widget.pickUploadFile?.call() ?? openFile());
      if (!mounted || file == null || !_locationIsCurrent(revision)) return;
      if (file.name.isEmpty ||
          file.name.contains('/') ||
          file.name.contains(r'\') ||
          file.name == '..') {
        throw StateError('Invalid filename');
      }
      final remotePath = _childSftpPath(directory, file.name);
      // Upload may overwrite an existing remote file. Make the destination explicit.
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AppDialogScaffold(
          width: 440,
          title: Localizations.localeOf(context).languageCode == 'zh'
              ? '上传文件'
              : 'Upload file',
          body: Text(
            '$remotePath\n${Localizations.localeOf(context).languageCode == 'zh' ? '如果同名文件已存在，将被替换。' : 'An existing file with this name will be replaced.'}',
          ),
          footer: OverflowBar(
            alignment: MainAxisAlignment.end,
            spacing: 8,
            children: [
              AppActionButton(
                tone: AppActionTone.secondary,
                onPressed: () => Navigator.pop(context, false),
                label: MaterialLocalizations.of(context).cancelButtonLabel,
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(MaterialLocalizations.of(context).okButtonLabel),
              ),
            ],
          ),
        ),
      );
      if (confirmed != true || !_locationIsCurrent(revision)) return;
      await widget.fileActions.runRemoteOperation(
        sessionId: target.operationScopeId,
        remotePath: remotePath,
        operation: () {
          _requireLocation(revision);
          return source.uploadFile(
            SftpFileTransferRequest(
              target: target,
              remotePath: remotePath,
              localPath: file.path,
            ),
          );
        },
      );
      if (mounted && _locationIsCurrent(revision)) {
        _refresh();
        _showMessage(context.l10n.sftpUploaded(file.name));
      }
    } on Object catch (error) {
      if (mounted && _locationIsCurrent(revision)) {
        final prefix = Localizations.localeOf(context).languageCode == 'zh'
            ? '上传失败'
            : 'Upload failed';
        _showMessage('$prefix: $error', failed: true);
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _openFile(SftpDirectoryEntry entry) async {
    if (!isSftpPreviewImage(entry.name)) return _downloadFile(entry);
    final source = _fileDataSource;
    if (source == null) return;
    final revision = _locationRevision;
    final target = widget.target;
    final remotePath = _childSftpPath(_path, entry.name);
    await showDialog<void>(
      context: context,
      builder: (_) => SftpImagePreview(
        name: entry.name,
        load: () async {
          _requireLocation(revision);
          final temporary = await Directory.systemTemp.createTemp(
            'trail-image-',
          );
          try {
            final file = File('${temporary.path}/preview');
            await source.downloadFile(
              SftpFileTransferRequest(
                target: target,
                remotePath: remotePath,
                localPath: file.path,
              ),
            );
            _requireLocation(revision);
            return await file.readAsBytes();
          } finally {
            await temporary.delete(recursive: true);
          }
        },
        onDownload: () async {
          if (_locationIsCurrent(revision)) await _downloadFile(entry);
        },
      ),
    );
  }

  Future<void> _downloadFile(SftpDirectoryEntry entry) async {
    final revision = _locationRevision;
    final target = widget.target;
    final directory = _path;
    final dataSource = _fileDataSource;
    if (dataSource == null || !entry.isFile) {
      return;
    }
    final remotePath = _childSftpPath(directory, entry.name);
    await _withBusyPath(remotePath, () {
      return widget.fileActions.downloadAs(
        sessionId: target.operationScopeId,
        remotePath: remotePath,
        suggestedName: entry.name,
        download: (localPath) {
          _requireLocation(revision);
          return dataSource.downloadFile(
            SftpFileTransferRequest(
              target: target,
              remotePath: remotePath,
              localPath: localPath,
            ),
          );
        },
      );
    });
  }

  Future<void> _editLocally(SftpDirectoryEntry entry) async {
    final target = widget.target;
    final directory = _path;
    final dataSource = _fileDataSource;
    if (dataSource == null || !entry.isFile) {
      return;
    }
    final remotePath = _childSftpPath(directory, entry.name);
    await _withBusyPath(remotePath, () {
      return widget.fileActions.editLocally(
        sessionId: target.operationScopeId,
        remotePath: remotePath,
        fileName: entry.name,
        download: (localPath) => dataSource.downloadFile(
          SftpFileTransferRequest(
            target: target,
            remotePath: remotePath,
            localPath: localPath,
          ),
        ),
        upload: (localPath) => dataSource.uploadFile(
          SftpFileTransferRequest(
            target: target,
            remotePath: remotePath,
            localPath: localPath,
          ),
        ),
      );
    });
  }

  Future<void> _withBusyPath(
    String remotePath,
    Future<Object?> Function() action,
  ) async {
    if (widget.fileActions.isRemotePathBusy(
      widget.target.operationScopeId,
      remotePath,
    )) {
      return;
    }
    try {
      await action();
    } on Object {
      // File-action services publish a concise user-facing failure event.
    }
  }

  Future<void> _showEntryMenu(
    SftpDirectoryEntry entry,
    Offset globalPosition,
  ) async {
    final overlay = Overlay.of(context).context.findRenderObject();
    if (overlay is! RenderBox) {
      return;
    }
    final revision = _locationRevision;
    final remotePath = _childSftpPath(_path, entry.name);
    final isBusy = widget.fileActions.isRemotePathBusy(
      widget.target.operationScopeId,
      remotePath,
    );
    final action = await showMenu<_SftpEntryMenuAction>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 0, 0),
        Offset.zero & overlay.size,
      ),
      items: <PopupMenuEntry<_SftpEntryMenuAction>>[
        if (context.usesMobileNavigation)
          PopupMenuItem(
            enabled: false,
            child: Text(
              entry.name,
              style: TextStyle(
                color: context.appTheme.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        if (context.usesMobileNavigation) const PopupMenuDivider(),
        PopupMenuItem<_SftpEntryMenuAction>(
          key: const Key('sftp-context-copy-full-path'),
          value: _SftpEntryMenuAction.copyFullPath,
          child: Text(context.l10n.copyFullPath),
        ),
        if (entry.isFile)
          PopupMenuItem<_SftpEntryMenuAction>(
            key: const Key('sftp-context-download'),
            value: _SftpEntryMenuAction.download,
            enabled: _fileDataSource != null && !isBusy,
            child: Text(
              Localizations.localeOf(context).languageCode == 'zh'
                  ? '下载文件'
                  : 'Download file',
            ),
          ),
        if (entry.isFile && !context.usesMobileNavigation)
          PopupMenuItem<_SftpEntryMenuAction>(
            key: const Key('sftp-context-edit-locally'),
            value: _SftpEntryMenuAction.editLocally,
            enabled: _fileDataSource != null && !isBusy,
            child: Text(context.l10n.editLocally),
          ),
        if (!context.usesMobileNavigation) const PopupMenuDivider(),
        if (!context.usesMobileNavigation)
          PopupMenuItem<_SftpEntryMenuAction>(
            key: const Key('sftp-context-create-directory'),
            value: _SftpEntryMenuAction.createDirectory,
            enabled: _fileDataSource != null,
            child: Text(context.l10n.createDirectory),
          ),
        if (widget.dataSource is SftpRenameDataSource)
          PopupMenuItem(
            value: _SftpEntryMenuAction.rename,
            enabled: !isBusy,
            child: Text(
              Localizations.localeOf(context).languageCode == 'zh'
                  ? '重命名'
                  : 'Rename',
            ),
          ),
        if (_fileDataSource != null)
          PopupMenuItem<_SftpEntryMenuAction>(
            key: const Key('sftp-context-delete'),
            value: _SftpEntryMenuAction.delete,
            enabled: _fileDataSource != null && !isBusy,
            child: Text(context.l10n.delete),
          ),
      ],
    );
    if (!_locationIsCurrent(revision) || action == null) {
      return;
    }
    switch (action) {
      case _SftpEntryMenuAction.copyFullPath:
        await Clipboard.setData(ClipboardData(text: remotePath));
        if (mounted) {
          _showMessage(context.l10n.copiedPath(remotePath));
        }
      case _SftpEntryMenuAction.download:
        await _downloadFile(entry);
      case _SftpEntryMenuAction.editLocally:
        await _editLocally(entry);
      case _SftpEntryMenuAction.createDirectory:
        await _createDirectory();
      case _SftpEntryMenuAction.rename:
        await _renameEntry(entry, revision, remotePath);
      case _SftpEntryMenuAction.delete:
        await _deleteEntry(entry);
    }
  }

  Future<void> _renameEntry(
    SftpDirectoryEntry entry,
    int revision,
    String source,
  ) async {
    final target = widget.target;
    final backend = widget.dataSource as SftpRenameDataSource;
    final zh = Localizations.localeOf(context).languageCode == 'zh';
    var name = entry.name;
    final next = await showDialog<String>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, refresh) => AppDialogScaffold(
          width: 440,
          title: zh ? '重命名' : 'Rename',
          body: TextFormField(
            initialValue: entry.name,
            autofocus: true,
            decoration: InputDecoration(labelText: context.l10n.name),
            onChanged: (value) => refresh(() => name = value),
          ),
          footer: OverflowBar(
            alignment: MainAxisAlignment.end,
            children: [
              AppActionButton(
                tone: AppActionTone.secondary,
                onPressed: () => Navigator.pop(dialog),
                label: context.l10n.cancel,
              ),
              FilledButton(
                onPressed:
                    name.trim().isEmpty ||
                        name == entry.name ||
                        name.contains('/') ||
                        name.contains('\u0000') ||
                        name == '.' ||
                        name == '..'
                    ? null
                    : () => Navigator.pop(dialog, name),
                child: Text(zh ? '重命名' : 'Rename'),
              ),
            ],
          ),
        ),
      ),
    );
    if (next == null || !_locationIsCurrent(revision)) return;
    final destination = _childSftpPath(_path, next);
    try {
      await widget.fileActions.runRemoteOperation(
        sessionId: target.operationScopeId,
        remotePath: source,
        operation: () {
          _requireLocation(revision);
          return backend.renameEntry(target, source, destination);
        },
      );
      if (_locationIsCurrent(revision)) _refresh();
    } on Object catch (error) {
      if (_locationIsCurrent(revision)) {
        _showMessage(error.toString(), failed: true);
      }
    }
  }

  Future<void> _createDirectory() async {
    final revision = _locationRevision;
    final target = widget.target;
    final directory = _path;
    final dataSource = _fileDataSource;
    if (dataSource == null) {
      return;
    }
    final l10n = context.l10n;
    await _promptForDirectoryName(
      create: (name) async {
        if (!_locationIsCurrent(revision)) {
          return l10n.sftpLocationChanged;
        }
        final remotePath = _childSftpPath(directory, name);
        try {
          await widget.fileActions.runRemoteOperation(
            sessionId: target.operationScopeId,
            remotePath: remotePath,
            operation: () {
              _requireLocation(revision);
              return dataSource.createDirectory(
                SftpEntryMutationRequest(
                  target: target,
                  remotePath: remotePath,
                  isDirectory: true,
                ),
              );
            },
          );
          if (_locationIsCurrent(revision)) {
            _showMessage(l10n.createdNamedItem(name));
            _refresh();
          }
          return null;
        } on Object {
          return mounted ? l10n.sftpCreateFailed(name) : '';
        }
      },
    );
  }

  Future<void> _promptForDirectoryName({
    required Future<String?> Function(String) create,
  }) async {
    var name = '';
    var submitting = false;
    String? validationMessage;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          Future<void> submit() async {
            if (submitting) return;
            if (_directoryNameError(name) != null) {
              setDialogState(
                () => validationMessage = context.l10n.sftpValidDirectoryName,
              );
              return;
            }
            setDialogState(() {
              submitting = true;
              validationMessage = null;
            });
            final error = await create(name.trim());
            if (!dialogContext.mounted) return;
            if (error == null) {
              Navigator.of(dialogContext).pop();
            } else {
              setDialogState(() {
                submitting = false;
                validationMessage = error;
              });
            }
          }

          return AppDialogScaffold(
            width: 440,
            title: context.l10n.createDirectory,
            body: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  key: const Key('sftp-create-directory-name'),
                  autofocus: true,
                  enabled: !submitting,
                  decoration: InputDecoration(labelText: context.l10n.name),
                  onSubmitted: (_) => submit(),
                  onChanged: (value) => setDialogState(() {
                    name = value;
                    validationMessage = null;
                  }),
                ),
                if (validationMessage != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      validationMessage!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
            footer: OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: 8,
              children: [
                AppActionButton(
                  tone: AppActionTone.secondary,
                  onPressed: submitting
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  label: context.l10n.cancel,
                ),
                FilledButton(
                  key: const Key('sftp-create-directory-confirm'),
                  onPressed: submitting || name.trim().isEmpty ? null : submit,
                  child: Text(context.l10n.create),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _deleteEntry(SftpDirectoryEntry entry) async {
    final revision = _locationRevision;
    final target = widget.target;
    final directory = _path;
    final dataSource = _fileDataSource;
    if (dataSource == null) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AppDialogScaffold(
        width: 440,
        title: dialogContext.l10n.deleteNamedItemQuestion(entry.name),
        body: Text(
          entry.isDirectory
              ? dialogContext.l10n.directoryMustBeEmpty
              : dialogContext.l10n.remoteFileDeletedPermanently,
        ),
        footer: OverflowBar(
          alignment: MainAxisAlignment.end,
          spacing: 8,
          children: [
            AppActionButton(
              tone: AppActionTone.secondary,
              onPressed: () => Navigator.of(dialogContext).pop(false),
              label: dialogContext.l10n.cancel,
            ),
            AppActionButton(
              tone: AppActionTone.danger,
              key: const Key('sftp-delete-confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              label: dialogContext.l10n.delete,
            ),
          ],
        ),
      ),
    );
    if (!_locationIsCurrent(revision) || confirmed != true) {
      return;
    }
    final remotePath = _childSftpPath(directory, entry.name);
    try {
      await widget.fileActions.runRemoteOperation(
        sessionId: target.operationScopeId,
        remotePath: remotePath,
        operation: () {
          _requireLocation(revision);
          return dataSource.deleteEntry(
            SftpEntryMutationRequest(
              target: target,
              remotePath: remotePath,
              isDirectory: entry.isDirectory,
            ),
          );
        },
      );
      if (mounted && _locationIsCurrent(revision)) {
        _showMessage(context.l10n.deletedNamedItem(entry.name));
        _refresh();
      }
    } on Object {
      if (mounted && _locationIsCurrent(revision)) {
        _showMessage(
          context.l10n.couldNotDeleteNamedItem(entry.name),
          failed: true,
        );
      }
    }
  }

  void _showMessage(String message, {bool failed = false}) {
    AppNotifications.message(
      context,
      message,
      kind: failed ? AppNoticeKind.failure : AppNoticeKind.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.appTheme;
    final panel = FocusTraversalGroup(
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
        },
        child: Focus(
          autofocus: true,
          child: Semantics(
            key: const Key('sftp-right-panel'),
            identifier: 'sftp-right-panel',
            container: true,
            label: context.l10n.sftpPanelFor(widget.target.displayAddress),
            explicitChildNodes: true,
            child: Material(
              color: context.groupedBackground,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SftpPanelHeader(
                    target: widget.target,
                    onClose: widget.onClose,
                    onUpload: _fileDataSource == null || _uploading
                        ? null
                        : _uploadFile,
                    onCreateDirectory: _fileDataSource == null
                        ? null
                        : _createDirectory,
                  ),
                  Divider(height: 1, thickness: 1, color: palette.border),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final showFilter = !context.usesMobileNavigation;
                      final inline = showFilter && constraints.maxWidth >= 560;
                      final filter = showFilter
                          ? TextField(
                              key: ValueKey(('sftp-filter', _path)),
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.filter_list),
                                hintText:
                                    Localizations.localeOf(
                                          context,
                                        ).languageCode ==
                                        'zh'
                                    ? '筛选当前目录'
                                    : 'Filter this directory',
                              ),
                              onChanged: (value) =>
                                  setState(() => _filter = value),
                            )
                          : null;
                      final toolbar = _SftpPathToolbar(
                        path: _path,
                        onPath: _openPath,
                        onGoHome: _path == '/' ? null : () => _openPath('/'),
                        onGoUp: _path == '/'
                            ? null
                            : () => _openPath(_parentSftpPath(_path)),
                        onRefresh: _refresh,
                        trailing: inline
                            ? SizedBox(width: 220, child: filter)
                            : null,
                      );
                      return Column(
                        children: [
                          toolbar,
                          if (filter != null && !inline)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: filter,
                            ),
                        ],
                      );
                    },
                  ),
                  Divider(height: 1, thickness: 1, color: palette.border),
                  Expanded(
                    child: FutureBuilder<SftpDirectorySnapshot>(
                      future: _snapshot,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const _SftpLoadingState();
                        }
                        if (snapshot.hasError) {
                          return _SftpErrorState(
                            error: snapshot.error!,
                            path: _path,
                            onRetry: _refresh,
                          );
                        }
                        return _SftpDirectoryList(
                          snapshot: snapshot.requireData,
                          onCreateDirectory: _fileDataSource == null
                              ? null
                              : _createDirectory,
                          onOpenDirectory: _openPath,
                          filter: _filter,
                          onDownloadFile: _openFile,
                          onShowContextMenu: _showEntryMenu,
                          busyPaths: _busyPaths,
                          isRemotePathBusy: (remotePath) =>
                              widget.fileActions.isRemotePathBusy(
                                widget.target.operationScopeId,
                                remotePath,
                              ),
                          parentPath: _path,
                          highlightedName:
                              _path == _normalizeSftpPath(widget.initialPath)
                              ? widget.highlightedName
                              : null,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (context.usesMobileNavigation) {
      return ColoredBox(
        color: context.groupedBackground,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: panel,
          ),
        ),
      );
    }
    if (_fileDataSource == null) return panel;
    return DropTarget(
      onDragDone: (details) async {
        final revision = _locationRevision;
        for (final file in details.files) {
          if (!_locationIsCurrent(revision)) return;
          if (file is! DropItemFile) continue;
          final bookmark = file.extraAppleBookmark;
          var scoped = false;
          try {
            if (bookmark != null && bookmark.isNotEmpty) {
              scoped = await DesktopDrop.instance
                  .startAccessingSecurityScopedResource(bookmark: bookmark);
            }
            if (_locationIsCurrent(revision)) await _uploadFile(file);
          } on Object catch (error) {
            if (_locationIsCurrent(revision)) {
              _showMessage(error.toString(), failed: true);
            }
          } finally {
            if (scoped && bookmark != null) {
              await DesktopDrop.instance.stopAccessingSecurityScopedResource(
                bookmark: bookmark,
              );
            }
          }
        }
      },
      child: panel,
    );
  }
}

class _SftpPanelHeader extends StatelessWidget {
  const _SftpPanelHeader({
    required this.target,
    required this.onClose,
    this.onCreateDirectory,
    this.onUpload,
  });

  final SftpSessionTarget target;
  final VoidCallback onClose;
  final VoidCallback? onCreateDirectory;
  final VoidCallback? onUpload;

  @override
  Widget build(BuildContext context) {
    final palette = context.appTheme;
    final mobile = context.usesMobileNavigation;
    final close = IconButton(
      key: const Key('sftp-right-panel-close'),
      tooltip: mobile ? context.l10n.mobileBack : context.l10n.closeSftpPanel,
      onPressed: onClose,
      icon: Icon(
        mobile ? Icons.chevron_left : Icons.close_rounded,
        semanticLabel: mobile
            ? context.l10n.mobileBack
            : context.l10n.closeSftpPanel,
      ),
    );
    if (mobile) {
      return AppMobileHeader(
        key: const Key('sftp-panel-header'),
        title: context.l10n.mobileFiles,
        subtitle: target.displayAddress,
        leading: close,
        actions: [
          IconButton(
            key: const Key('sftp-upload-file'),
            onPressed: onUpload,
            tooltip: Localizations.localeOf(context).languageCode == 'zh'
                ? '上传文件'
                : 'Upload file',
            icon: const Icon(Icons.upload_file_outlined),
          ),
          if (onCreateDirectory != null)
            IconButton(
              key: const Key('sftp-create-folder'),
              tooltip: context.l10n.createDirectory,
              onPressed: onCreateDirectory,
              icon: const Icon(Icons.create_new_folder_outlined),
            ),
        ],
      );
    }
    return ConstrainedBox(
      key: const Key('sftp-panel-header'),
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          palette.spacing.lg,
          palette.spacing.xs,
          4,
          palette.spacing.xs,
        ),
        child: Row(
          children: [
            if (mobile)
              close
            else
              Icon(Icons.folder_open_rounded, size: 19, color: palette.accent),
            SizedBox(width: palette.spacing.md),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.usesMobileNavigation
                        ? context.l10n.mobileFiles
                        : 'SFTP',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    target.displayAddress,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(
                      context,
                    ).textTheme.labelSmall?.copyWith(color: palette.textSubtle),
                  ),
                ],
              ),
            ),
            IconButton(
              key: const Key('sftp-upload-file'),
              onPressed: onUpload,
              tooltip: Localizations.localeOf(context).languageCode == 'zh'
                  ? '上传文件'
                  : 'Upload file',
              icon: const Icon(Icons.upload_file_outlined),
            ),
            if (onCreateDirectory != null)
              IconButton(
                key: const Key('sftp-create-folder'),
                tooltip: context.l10n.createDirectory,
                onPressed: onCreateDirectory,
                icon: const Icon(Icons.create_new_folder_outlined),
              ),
            if (!mobile) close,
          ],
        ),
      ),
    );
  }
}

class _SftpPathToolbar extends StatelessWidget {
  const _SftpPathToolbar({
    required this.path,
    required this.onPath,
    required this.onGoHome,
    required this.onGoUp,
    required this.onRefresh,
    this.trailing,
  });

  final Widget? trailing;
  final String path;
  final ValueChanged<String> onPath;
  final VoidCallback? onGoHome;
  final VoidCallback? onGoUp;
  final VoidCallback onRefresh;

  Future<void> _showFullPath(BuildContext context) => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(context.l10n.sftpCurrentDirectory),
      content: SingleChildScrollView(
        child: SelectableText(path, key: const Key('sftp-full-path')),
      ),
      actions: [
        TextButton(
          key: const Key('sftp-copy-current-path'),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: path));
            if (!context.mounted) return;
            AppNotifications.message(
              context,
              context.l10n.copiedPath(path),
              kind: AppNoticeKind.success,
            );
          },
          child: Text(context.l10n.copyFullPath),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(context.l10n.close),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final palette = context.appTheme;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: context.adaptiveControlHeight(42)),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: palette.spacing.sm),
        child: Row(
          children: [
            IconButton(
              key: const Key('sftp-go-root'),
              tooltip: context.l10n.remoteRoot,
              onPressed: onGoHome,
              icon: Icon(
                Icons.home_outlined,
                semanticLabel: context.l10n.remoteRoot,
              ),
            ),
            IconButton(
              key: const Key('sftp-go-up'),
              tooltip: context.l10n.parentDirectory,
              onPressed: onGoUp,
              icon: Icon(
                Icons.arrow_upward_rounded,
                semanticLabel: context.l10n.parentDirectory,
              ),
            ),
            SizedBox(width: palette.spacing.xs),
            Expanded(
              child: context.usesMobileNavigation
                  ? Tooltip(
                      message: context.l10n.sftpViewFullPath,
                      child: TextButton(
                        key: const Key('sftp-current-path'),
                        onPressed: () => _showFullPath(context),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                path
                                        .split('/')
                                        .where((part) => part.isNotEmpty)
                                        .lastOrNull ??
                                    '/',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.unfold_more_rounded,
                              size: 18,
                              color: palette.textMuted,
                            ),
                          ],
                        ),
                      ),
                    )
                  : _DesktopPathField(path: path, onPath: onPath),
            ),
            ?trailing,
            IconButton(
              key: const Key('sftp-refresh'),
              tooltip: context.l10n.refreshRemoteDirectory,
              onPressed: onRefresh,
              icon: Icon(
                Icons.refresh_rounded,
                semanticLabel: context.l10n.refreshRemoteDirectory,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DesktopPathField extends StatefulWidget {
  const _DesktopPathField({required this.path, required this.onPath});
  final String path;
  final ValueChanged<String> onPath;
  @override
  State<_DesktopPathField> createState() => _DesktopPathFieldState();
}

class _DesktopPathFieldState extends State<_DesktopPathField> {
  bool _editing = false;
  @override
  Widget build(BuildContext context) {
    if (_editing) {
      return TextFormField(
        initialValue: widget.path,
        autofocus: true,
        decoration: InputDecoration(
          labelText: context.l10n.sftpCurrentDirectory,
          suffixIcon: IconButton(
            tooltip: context.l10n.cancel,
            icon: const Icon(Icons.close),
            onPressed: () => setState(() => _editing = false),
          ),
        ),
        onFieldSubmitted: (path) {
          if (!path.startsWith('/')) return;
          widget.onPath(path);
          setState(() => _editing = false);
        },
      );
    }
    final segments = widget.path
        .split('/')
        .where((part) => part.isNotEmpty)
        .toList();
    return Row(
      children: [
        Flexible(
          fit: FlexFit.loose,
          child: GestureDetector(
            onDoubleTap: () => setState(() => _editing = true),
            child: SingleChildScrollView(
              key: const Key('sftp-current-path'),
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (segments.isEmpty) const Text('/'),
                  for (var i = 0; i < segments.length; i++)
                    TextButton(
                      onPressed: () =>
                          widget.onPath('/${segments.take(i + 1).join('/')}'),
                      child: Text('/${segments[i]}'),
                    ),
                ],
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: context.l10n.sftpCurrentDirectory,
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => setState(() => _editing = true),
        ),
      ],
    );
  }
}

class _SftpLoadingState extends StatelessWidget {
  const _SftpLoadingState();

  @override
  Widget build(BuildContext context) {
    final palette = context.appTheme;
    return Center(
      child: Semantics(
        label: context.l10n.loadingRemoteDirectory,
        child: SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: palette.accent,
          ),
        ),
      ),
    );
  }
}

class _SftpErrorState extends StatelessWidget {
  const _SftpErrorState({
    required this.error,
    required this.path,
    required this.onRetry,
  });

  final String path;

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = context.appTheme;
    final message = context.l10n.sftpDirectoryReadFailed(path);
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: palette.spacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: 30, color: palette.textSubtle),
            SizedBox(height: palette.spacing.lg),
            Text(
              context.l10n.remoteFilesUnavailable,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: palette.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: palette.spacing.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: palette.textMuted),
            ),
            const SizedBox(height: 12),
            SelectableText(
              error.toString(),
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: palette.danger),
            ),
            SizedBox(height: palette.spacing.lg),
            TextButton.icon(
              key: const Key('sftp-retry'),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(context.l10n.retry),
            ),
          ],
        ),
      ),
    );
  }
}

class _SftpDirectoryList extends StatelessWidget {
  const _SftpDirectoryList({
    required this.snapshot,
    required this.onOpenDirectory,
    required this.filter,
    required this.onDownloadFile,
    required this.onShowContextMenu,
    required this.busyPaths,
    required this.isRemotePathBusy,
    required this.parentPath,
    this.highlightedName,
    this.onCreateDirectory,
  });

  final VoidCallback? onCreateDirectory;
  final SftpDirectorySnapshot snapshot;
  final ValueChanged<String> onOpenDirectory;
  final String filter;
  final ValueChanged<SftpDirectoryEntry> onDownloadFile;
  final Future<void> Function(SftpDirectoryEntry entry, Offset position)
  onShowContextMenu;
  final Set<String> busyPaths;
  final bool Function(String remotePath) isRemotePathBusy;
  final String parentPath;
  final String? highlightedName;

  @override
  Widget build(BuildContext context) {
    final entries =
        snapshot.entries
            .where(
              (entry) => entry.name.toLowerCase().contains(
                filter.trim().toLowerCase(),
              ),
            )
            .toList()
          ..sort((left, right) {
            if (left.isDirectory != right.isDirectory) {
              return left.isDirectory ? -1 : 1;
            }
            return left.name.toLowerCase().compareTo(right.name.toLowerCase());
          });
    if (entries.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(context.appTheme.spacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                filter.isEmpty
                    ? context.l10n.remoteDirectoryEmpty
                    : '${MaterialLocalizations.of(context).searchFieldLabel} · 0',
                textAlign: TextAlign.center,
              ),
              if (onCreateDirectory != null) ...[
                SizedBox(height: context.appTheme.spacing.md),
                TextButton.icon(
                  key: const Key('sftp-empty-create-directory'),
                  onPressed: onCreateDirectory,
                  icon: const Icon(Icons.create_new_folder_outlined),
                  label: Text(context.l10n.createDirectory),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Scrollbar(
      child: ListView.separated(
        key: const Key('sftp-directory-list'),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        itemCount: entries.length,
        separatorBuilder: (context, _) => ColoredBox(
          color: context.groupedSurface,
          child: const Divider(
            height: .5,
            thickness: .5,
            indent: 16,
            endIndent: 16,
          ),
        ),
        itemBuilder: (context, index) {
          final entry = entries[index];
          final remotePath = _childSftpPath(parentPath, entry.name);
          return Material(
            color: context.groupedSurface,
            borderRadius: BorderRadius.vertical(
              top: index == 0 ? const Radius.circular(13) : Radius.zero,
              bottom: index == entries.length - 1
                  ? const Radius.circular(13)
                  : Radius.zero,
            ),
            clipBehavior: Clip.antiAlias,
            child: _SftpDirectoryRow(
              entry: entry,
              highlighted: entry.name == highlightedName,
              busy:
                  busyPaths.contains(remotePath) ||
                  isRemotePathBusy(remotePath),
              onOpen: () {
                if (entry.isDirectory) {
                  onOpenDirectory(_childSftpPath(parentPath, entry.name));
                } else if (entry.isFile) {
                  onDownloadFile(entry);
                }
              },
              onShowContextMenu: (position) =>
                  onShowContextMenu(entry, position),
            ),
          );
        },
      ),
    );
  }
}

class _SftpDirectoryRow extends StatelessWidget {
  const _SftpDirectoryRow({
    required this.entry,
    required this.highlighted,
    required this.busy,
    required this.onOpen,
    required this.onShowContextMenu,
  });

  final SftpDirectoryEntry entry;
  final bool highlighted;
  final bool busy;
  final VoidCallback onOpen;
  final ValueChanged<Offset> onShowContextMenu;

  @override
  Widget build(BuildContext context) {
    final palette = context.appTheme;
    final mobile = context.usesMobileNavigation;
    void showMenu() {
      final box = context.findRenderObject();
      if (box is RenderBox) {
        onShowContextMenu(
          box.localToGlobal(Offset(box.size.width - 24, box.size.height / 2)),
        );
      }
    }

    final icon = switch (entry.kind) {
      SftpDirectoryEntryKind.directory => Icons.folder_outlined,
      SftpDirectoryEntryKind.file => Icons.insert_drive_file_outlined,
      SftpDirectoryEntryKind.symbolicLink => Icons.link_rounded,
      SftpDirectoryEntryKind.other => Icons.description_outlined,
    };
    final metadata = <String>[
      if (entry.sizeBytes case final size?) _formatByteSize(size),
      if (entry.modifiedAt case final modified?)
        MaterialLocalizations.of(context).formatShortDate(modified.toLocal()),
      ?entry.permissions,
    ].join('  ');
    final row = Semantics(
      label: context.l10n.remoteEntrySemantics(
        entry.isDirectory ? context.l10n.folder : context.l10n.file,
        entry.name,
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: busy
            ? null
            : mobile && entry.isFile && !isSftpPreviewImage(entry.name)
            ? showMenu
            : onOpen,
        onSecondaryTapDown: (details) =>
            onShowContextMenu(details.globalPosition),
        child: ListTile(
          key: ValueKey('sftp-entry-${entry.name}'),
          dense: !mobile,
          tileColor: context.groupedSurface,
          selected: highlighted,
          selectedTileColor: palette.selected,
          enabled: !busy,
          minTileHeight: mobile ? 56 : 44,
          contentPadding: EdgeInsets.symmetric(horizontal: palette.spacing.lg),
          leading: Icon(
            icon,
            size: 19,
            color: entry.isDirectory ? palette.accent : palette.textMuted,
          ),
          title: Text(
            entry.name,
            semanticsLabel: '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: palette.textPrimary,
              fontSize: mobile ? 17 : 13,
            ),
          ),
          subtitle: metadata.isEmpty
              ? null
              : Text(
                  metadata,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.labelSmall?.copyWith(color: palette.textSubtle),
                ),
          trailing: busy
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : mobile
              ? IconButton(
                  key: Key('sftp-entry-actions-${entry.name}'),
                  tooltip: context.l10n.mobileMore,
                  onPressed: showMenu,
                  icon: const Icon(Icons.more_horiz_rounded),
                )
              : entry.isDirectory
              ? Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: palette.textSubtle,
                )
              : IconButton(
                  key: Key('sftp-entry-actions-${entry.name}'),
                  tooltip: context.l10n.mobileMore,
                  onPressed: showMenu,
                  icon: const Icon(Icons.more_horiz_rounded),
                ),
          hoverColor: palette.selected.withValues(alpha: 0.56),
          focusColor: palette.selected.withValues(alpha: 0.72),
          onTap: busy
              ? null
              : mobile && entry.isFile && !isSftpPreviewImage(entry.name)
              ? showMenu
              : onOpen,
        ),
      ),
    );
    return mobile ? row : MergeSemantics(child: row);
  }
}

enum _SftpEntryMenuAction {
  rename,
  copyFullPath,
  download,
  editLocally,
  createDirectory,
  delete,
}

String _normalizeSftpPath(String path) {
  final segments = <String>[];
  for (final segment in path.split('/')) {
    if (segment.isEmpty || segment == '.') {
      continue;
    }
    if (segment == '..') {
      if (segments.isNotEmpty) {
        segments.removeLast();
      }
      continue;
    }
    segments.add(segment);
  }
  return segments.isEmpty ? '/' : '/${segments.join('/')}';
}

String _childSftpPath(String parent, String name) {
  return _normalizeSftpPath(parent == '/' ? '/$name' : '$parent/$name');
}

String _parentSftpPath(String path) {
  final normalized = _normalizeSftpPath(path);
  if (normalized == '/') {
    return '/';
  }
  final segments = normalized.split('/')..removeLast();
  return _normalizeSftpPath(segments.join('/'));
}

String _formatByteSize(int bytes) {
  if (bytes < 1024) {
    return '$bytes B';
  }
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
}

String? _directoryNameError(String rawName) {
  final name = rawName.trim();
  if (name.isEmpty) {
    return 'Enter a directory name.';
  }
  if (name == '.' || name == '..' || name.contains('/')) {
    return 'Use a single directory name.';
  }
  if (name.length > 255 || name.runes.any(_isControlRune)) {
    return 'The directory name is not valid.';
  }
  return null;
}

bool _isControlRune(int rune) => rune <= 0x1f || (rune >= 0x7f && rune <= 0x9f);
