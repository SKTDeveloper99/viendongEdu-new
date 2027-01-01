import '../models/chat_board.dart';
import 'api/chat_board_api.dart';

/// Chat dashboard calls; view models receive this through the constructor.
class ChatBoardRepository {
  const ChatBoardRepository();

  Future<ChatBoardPage> list({
    String q = '',
    String target = '',
    int page = 1,
  }) => ChatBoardApi.list(q: q, target: target, page: page);
  Future<ChatBoardDetail> detail(String id, {bool poll = false}) =>
      ChatBoardApi.detail(id, poll: poll);
  Future<List<ChatBoardPerson>> people(String q) => ChatBoardApi.people(q);
  Future<ChatBoardDetail> share(String id, String userId, String reason) =>
      ChatBoardApi.share(id, userId, reason);
  Future<ChatBoardDetail> unshare(String id, String userId) =>
      ChatBoardApi.unshare(id, userId);
}
