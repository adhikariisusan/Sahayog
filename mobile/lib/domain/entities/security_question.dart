/// One entry from the fixed security-question catalog (`GET
/// /security-questions`) — either offered for the user to pick and answer
/// (Profile → account recovery), or one of the two an account already
/// answered, prompted back during a reset.
class SecurityQuestion {
  const SecurityQuestion({required this.id, required this.text});

  final String id;
  final String text;
}
