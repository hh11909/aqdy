import 'package:aqdy/core/router/app_routes.dart';
import 'package:aqdy/features/chat/domain/chat_failure.dart';
import 'package:aqdy/features/chat/domain/entities/chat_attachment.dart';
import 'package:aqdy/features/chat/domain/entities/chat_message.dart';
import 'package:aqdy/features/chat/domain/repositories/attachment_picker.dart';
import 'package:aqdy/features/chat/l10n/generated/chat_l10n_extension.dart';
import 'package:aqdy/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:aqdy/features/chat/presentation/cubit/chat_state.dart';
import 'package:aqdy/features/chat/presentation/widgets/analysis_message_view.dart';
import 'package:aqdy/features/chat/presentation/widgets/attachment_source_sheet.dart';
import 'package:aqdy/features/chat/presentation/widgets/chat_composer.dart';
import 'package:aqdy/features/chat/presentation/widgets/chat_empty_state.dart';
import 'package:aqdy/features/chat/presentation/widgets/chat_error_card.dart';
import 'package:aqdy/features/chat/presentation/widgets/chat_skeleton.dart';
import 'package:aqdy/features/chat/presentation/widgets/follow_up_message_view.dart';
import 'package:aqdy/features/chat/presentation/widgets/user_message_view.dart';
import 'package:aqdy/shared/widgets/app_header.dart';
import 'package:aqdy/shared/widgets/app_shell.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Chat screen (F1-F4): empty state, streaming analysis card with Export PDF,
/// and follow-up answers. Rendered inside the app shell; needs a [ChatCubit]
/// above it.
class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.attachmentPicker});

  /// Opens the camera, device file browser or Drive for the attach menu.
  final AttachmentPicker attachmentPicker;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _headerOwner = Object();
  AppHeaderController? _headerController;
  (String?, String?, bool, String)? _headerSnapshot;
  String? _lastFailedText;
  int _seenMessageCount = 0;
  ChatErrorCode? _seenErrorCode;
  String? _pendingAnswerId;
  final _pendingAnswerKey = GlobalKey();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _headerController = AppHeaderScope.maybeOf(context);
  }

  @override
  void dispose() {
    final header = _headerController;
    final owner = _headerOwner;
    if (header != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => header.clear(owner));
    }
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _fillComposer(String text) {
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _send() {
    final cubit = context.read<ChatCubit>();
    final text = _controller.text;
    final needsContract = cubit.state.needsContract;
    if (!needsContract) _controller.clear();
    cubit.send(text: text);
  }

  Future<void> _pickAttachment({AttachmentSource? source}) async {
    final chosen = source ?? await showAttachmentSourceSheet(context);
    if (chosen == null || !mounted) return;

    final List<ChatAttachment> files;
    try {
      files = await widget.attachmentPicker.pickAttachments(source: chosen);
    } on Exception {
      if (!mounted) return;
      final message = context.chatL10n.attachmentPickerFailed;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(message)));
      return;
    }
    if (files.isEmpty || !mounted) return;
    context.read<ChatCubit>().attach(files);

    if (chosen == AttachmentSource.camera) {
      final l10n = context.chatL10n;
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.cameraPhotoAttached),
            action: SnackBarAction(
              label: l10n.takeAnotherPage,
              onPressed: () => _pickAttachment(source: AttachmentSource.camera),
            ),
          ),
        );
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    });
  }

  void _scrollToNewAnswer({int attempt = 0}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final answerContext = _pendingAnswerKey.currentContext;
      if (answerContext != null) {
        Scrollable.ensureVisible(
          answerContext,
          alignment: 0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
        _pendingAnswerId = null;
        return;
      }
      if (attempt < 3 && _scrollController.hasClients) {
        // The list is lazy, so the new answer is not built yet: bring the end
        // into view, then align its start on the next frame.
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
        _scrollToNewAnswer(attempt: attempt + 1);
        return;
      }
      _pendingAnswerId = null;
    });
  }

  void _handleMessagesChanged(ChatState state) {
    final count = state.messages.length;
    final errorAppeared = state.errorCode != null && _seenErrorCode == null;
    if (count > _seenMessageCount && _seenMessageCount > 0) {
      final last = state.messages.last;
      if (last is UserMessage) {
        _scrollToBottom();
      } else {
        _pendingAnswerId = last.id;
        _scrollToNewAnswer();
      }
    } else if (errorAppeared) {
      _scrollToBottom();
    }
    _seenMessageCount = count;
    _seenErrorCode = state.errorCode;
  }

  Future<void> _exportPdf(String analysisId) async {
    final saved = await context.read<ChatCubit>().exportPdf(analysisId);
    if (!mounted || !saved) return;
    final confirmation = context.chatL10n.exportPdfSaved;
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(confirmation)));
  }

  String? _latestAnalysisId(ChatState state) {
    for (final message in state.messages.reversed) {
      if (message is AnalysisMessage && message.analysisId != null) {
        return message.analysisId;
      }
    }
    return null;
  }

  void _syncHeader(ChatState state) {
    final header = _headerController;
    if (!mounted || header == null) return;
    final rawTitle = state.title?.trim();
    final title = rawTitle == null || rawTitle.isEmpty ? null : rawTitle;
    final analysisId = _latestAnalysisId(state);
    final label = context.chatL10n.exportPdf;
    final snapshot = (title, analysisId, state.isExportingPdf, label);
    if (snapshot == _headerSnapshot) return;
    _headerSnapshot = snapshot;

    if (title == null && analysisId == null) {
      header.clear(_headerOwner);
      return;
    }
    header.update(
      _headerOwner,
      title: title,
      actions: [
        if (analysisId != null)
          AppHeaderAction(
            icon: Icons.download_outlined,
            tooltip: label,
            loading: state.isExportingPdf,
            onPressed: () => _exportPdf(analysisId),
          ),
      ],
    );
  }

  void _restoreFailedText(ChatState state) {
    final failedText = state.failedSendText;
    if (failedText == null) {
      if (_lastFailedText != null) {
        _lastFailedText = null;
        _controller.clear();
      }
    } else if (failedText != _lastFailedText) {
      _lastFailedText = failedText;
      _fillComposer(failedText);
    }
  }

  Widget _messageView(ChatMessage message) {
    final view = switch (message) {
      UserMessage() => UserMessageView(message),
      AnalysisMessage() => AnalysisMessageView(message),
      FollowUpMessage() => FollowUpMessageView(message),
    };
    if (message.id != _pendingAnswerId) return view;
    return KeyedSubtree(key: _pendingAnswerKey, child: view);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ChatCubit, ChatState>(
      listenWhen: (previous, current) =>
          previous.messages.length != current.messages.length ||
          previous.errorCode != current.errorCode ||
          previous.failedSendText != current.failedSendText,
      listener: (context, state) {
        _restoreFailedText(state);
        _handleMessagesChanged(state);
      },
      builder: (context, state) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _syncHeader(context.read<ChatCubit>().state);
        });
        return SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: state.isLoadingChat
                    ? const _ChatLoadingSkeleton()
                    : state.messages.isEmpty && state.errorCode == null
                    ? ChatEmptyState(onSuggestionTap: _fillComposer)
                    : ListView(
                        controller: _scrollController,
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          16,
                          16,
                          16,
                          12,
                        ),
                        children: [
                          for (var i = 0; i < state.messages.length; i++) ...[
                            if (i > 0) const SizedBox(height: 16),
                            _messageView(state.messages[i]),
                          ],
                          if (state.errorCode != null) ...[
                            if (state.messages.isNotEmpty)
                              const SizedBox(height: 16),
                            ChatErrorCard(
                              code: state.errorCode!,
                              quotaResetAt: state.quotaResetAt,
                              onRetry: () => context.read<ChatCubit>().retry(),
                              onUpgrade: () =>
                                  context.go(AppRoutes.subscription),
                            ),
                          ],
                        ],
                      ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 12),
                child: ChatComposer(
                  controller: _controller,
                  state: state,
                  onSend: _send,
                  onAttach: () => _pickAttachment(),
                  onRemoveAttachment: context
                      .read<ChatCubit>()
                      .removeAttachment,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Skeleton shown while a saved chat is loading from the server.
class _ChatLoadingSkeleton extends StatelessWidget {
  const _ChatLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 12),
      children: const [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: ChatSkeletonBox(width: 180, height: 44, radius: 16),
        ),
        SizedBox(height: 16),
        ChatSkeletonBox(height: 120, radius: 16),
        SizedBox(height: 16),
        ChatSkeletonLines(lines: 4),
      ],
    );
  }
}
