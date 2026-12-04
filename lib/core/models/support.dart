import 'tone.dart';

enum SupportStatus {
  open('Sent', Tone.pending),
  inReview('In review', Tone.pending),
  resolved('Resolved', Tone.success),
  closed('Closed', Tone.neutral),
  rejected('Not accepted', Tone.danger);

  const SupportStatus(this.label, this.tone);

  final String label;
  final Tone tone;
}

class SupportReply {
  const SupportReply({required this.message, required this.sentAt});

  final String message;
  final DateTime sentAt;
}

/// A request sent to MGO, with MGO's answers, oldest first.
class SupportRequest {
  const SupportRequest({
    required this.id,
    required this.reference,
    required this.subject,
    required this.message,
    required this.status,
    required this.createdAt,
    this.replies = const [],
  });

  final String id;

  /// The number MGO knows it by.
  final String reference;
  final String subject;
  final String message;
  final SupportStatus status;
  final DateTime createdAt;
  final List<SupportReply> replies;

  String get replySummary => switch (replies.length) {
    0 => 'No reply yet',
    1 => '1 reply',
    final count => '$count replies',
  };
}
