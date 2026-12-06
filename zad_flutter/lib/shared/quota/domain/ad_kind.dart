/// What ran out, and so what one rewarded ad is asked to pay for.
library;

/// The server's four balances (`zad_ad_reward_grant`, `p_kind`). A deep
/// analysis is paid from [chat].
enum AdKind {
  /// Messages: one ad gives five.
  chat,

  /// Voice questions: one ad gives one.
  voice,

  /// Pictures and statement files: one ad gives one.
  scan,

  /// The text AI answers (recipes, reports, shopping ideas, deals): the free
  /// day's allowance ran out, one ad gives ten (`zad_text_ai_take`).
  text,
}
