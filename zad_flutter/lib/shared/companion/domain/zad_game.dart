/// The five games of «ألعاب زادو» and what they share: the id the server
/// knows them by (`zad_game_reward.p_game`) and today's challenge target.
library;

/// A game in the companion's corner.
enum ZadGame {
  /// «اصطاد الكورة» (`pet_ball_game.dart`).
  ball('ball', 12),

  /// «نطّة زادو».
  zadoRun('zado_run', 300),

  /// «زادو بيرتّب».
  zadoSort('zado_sort', 400),

  /// «اصطاد النجوم».
  starCatch('star_catch', 150),

  /// «مغامرة زادو» (`quest_game.dart`). The server has no key of its own for
  /// it yet (`zad_game_reward` raises `unknown_game`), so its rounds are
  /// reported as `zado_run` until a migration adds `zado_quest`.
  zadoQuest('zado_quest', 300, 'zado_run');

  new(this.id, this._base, [String? reward]) : rewardId = reward ?? id;

  /// The id for stats and the hub; never rename.
  final String id;

  /// The id `zad_game_reward.p_game` is called with; the server's key.
  final String rewardId;

  final int _base;

  /// Today's challenge: a score to reach in one round. It moves a little
  /// from day to day (same for everyone on the same market day) so it is not
  /// the same number forever.
  int dailyTarget(String day) {
    final sum = day.codeUnits.fold<int>(0, (a, c) => a + c);
    final step = (_base / 6).round();
    return _base + (sum % 4) * step;
  }
}

/// Days in a row that fill the weekly box.
const int weeklyBoxDays = 5;
