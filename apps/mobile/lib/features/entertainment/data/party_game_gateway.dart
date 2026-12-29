import 'dart:io';
import 'dart:typed_data';
import 'package:starry/features/entertainment/domain/game_setup.dart';

abstract interface class PartyGameGateway {
  Future<Map<String, dynamic>> createPartyGame(GameSetup setup);
  Future<List<Map<String, dynamic>>> listPartyGames();
  Future<Map<String, dynamic>> getPartyGame(String id);
  Future<Map<String, dynamic>> partyGameAction(
      String id, String type, String value, int revision, String commandId,
      {String stage = ''});
  Future<WebSocket> connectPartyVoice(String id);
}

abstract interface class PartySpeechGateway {
  Stream<Uint8List> partyMessageSpeech(String gameId, String messageId);
  void stopPartySpeech();
}

abstract interface class CardDecisionGateway {
  Future<int?> decideCards(Map<String, dynamic> state);
}

abstract interface class GomokuCommentGateway {
  Future<String?> gomokuComment(Map<String, dynamic> position);
}

abstract interface class DoudizhuSpeechGateway {
  Stream<Uint8List> doudizhuSpeech(String roleId, String text);
  void stopDoudizhuSpeech();
}
