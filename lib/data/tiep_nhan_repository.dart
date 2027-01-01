import '../features/tiep_nhan/tiep_nhan_models.dart';
import '../features/tiep_nhan_chat/chat_models.dart';
import 'api/tiep_nhan_api.dart';

/// Student "Tiếp nhận" calls; screens receive this through their constructor.
class TiepNhanRepository {
  const TiepNhanRepository();

  Future<TiepNhanTicket> claim(String code) => TiepNhanApi.claim(code);
  Future<TiepNhanMyCode> myCode() => TiepNhanApi.myCode();
  Future<List<TiepNhanTicket>> list() => TiepNhanApi.list();
  Future<void> confirm(String id, {required bool yes}) =>
      TiepNhanApi.confirm(id, yes: yes);
  Future<void> verdict(
    String id, {
    required bool done,
    required int rating,
    required List<String> tags,
    String? comment,
  }) => TiepNhanApi.verdict(
    id,
    done: done,
    rating: rating,
    tags: tags,
    comment: comment,
  );
  Future<(TiepNhanTicket, List<ChatMessage>)> detail(String id) =>
      TiepNhanApi.detail(id);
  Future<(TiepNhanTicket, ChatMessage)> send(
    String id,
    String text,
    String clientId,
  ) => TiepNhanApi.send(id, text, clientId);
  Future<void> topic(String id, String category) =>
      TiepNhanApi.topic(id, category);
  Future<String> move(String id, String text) => TiepNhanApi.move(id, text);
  Future<void> notDone(String id, String reason) =>
      TiepNhanApi.notDone(id, reason);
}
