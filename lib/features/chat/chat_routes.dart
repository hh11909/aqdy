import 'package:aqdy/core/di/injection.dart';
import 'package:aqdy/core/router/app_routes.dart';
import 'package:aqdy/features/chat/domain/repositories/attachment_picker.dart';
import 'package:aqdy/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:aqdy/features/chat/presentation/cubit/chat_state.dart';
import 'package:aqdy/features/chat/presentation/pages/chat_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The chat screen inside the app shell. app.dart passes this to
/// `AppRouter(shellRoutes: ...)`.
final List<RouteBase> chatRoutes = [
  GoRoute(
    path: AppRoutes.chat,
    builder: (context, state) => _ChatRoute(
      // New chat passes a new `extra`, which replaces the current chat.
      key: ValueKey(state.extra),
    ),
  ),
  GoRoute(
    path: AppRoutes.chatWithId,
    builder: (context, state) {
      final chatId = state.pathParameters['id']!;
      final handedOff = state.extra;
      return _ChatRoute(
        key: ValueKey(handedOff is _ChatSession ? handedOff : chatId),
        chatId: chatId,
        existing: handedOff is _ChatSession ? handedOff : null,
      );
    },
  ),
];

/// Owns one running chat across the `/` to `/chat/:id` route replacement, so
/// the conversation (streaming job, messages, pending files) is not rebuilt.
class _ChatSession {
  _ChatSession(this.cubit);

  final ChatCubit cubit;
}

class _ChatRoute extends StatefulWidget {
  const _ChatRoute({super.key, this.chatId, this.existing});

  final String? chatId;
  final _ChatSession? existing;

  @override
  State<_ChatRoute> createState() => _ChatRouteState();
}

class _ChatRouteState extends State<_ChatRoute> {
  late final _ChatSession _session;
  bool _handedOff = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _session = existing;
    } else {
      _session = _ChatSession(getIt<ChatCubit>());
      final chatId = widget.chatId;
      if (chatId != null) _session.cubit.openChat(chatId);
    }
  }

  @override
  void dispose() {
    if (!_handedOff) _session.cubit.close();
    super.dispose();
  }

  void _replaceWithChatId(String chatId) {
    if (_handedOff) return;
    _handedOff = true;
    context.replace(AppRoutes.chatFor(chatId), extra: _session);
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ChatCubit, ChatState>(
      bloc: _session.cubit,
      listenWhen: (previous, current) =>
          widget.chatId == null && current.chatId != previous.chatId,
      listener: (context, state) {
        final chatId = state.chatId;
        if (chatId == null || chatId.isEmpty) return;
        _replaceWithChatId(chatId);
      },
      child: BlocProvider.value(
        value: _session.cubit,
        child: ChatPage(attachmentPicker: getIt<AttachmentPicker>()),
      ),
    );
  }
}
